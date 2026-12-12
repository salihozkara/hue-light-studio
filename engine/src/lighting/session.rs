use crate::protocol::{self, Command, State};
use anyhow::{Context, Result, ensure};
use std::time::{Duration, Instant};

pub(crate) trait Transport {
    async fn read(&self) -> Result<State>;
    async fn write(&self, data: &[u8]) -> Result<()>;
}

#[derive(Debug)]
pub struct Unconfirmed;
impl std::fmt::Display for Unconfirmed {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Write not confirmed. Read the current light state")
    }
}

pub async fn execute(session: &impl Transport, commands: &[Command]) -> Result<State> {
    let mut last = None;
    for command in commands {
        let started = Instant::now();
        let result = exchange(session, command).await;
        crate::log(&format!(
            "GATT {} elapsed_ms={} ok={}",
            if matches!(command, Command::Read) {
                "read"
            } else {
                "write_verify"
            },
            started.elapsed().as_millis(),
            result.is_ok()
        ));
        // A later step can fail after an earlier command changed the lamp.
        last = Some(if last.is_some() {
            result.context(Unconfirmed)?
        } else {
            result?
        });
    }
    last.context("No light command")
}

async fn exchange(session: &impl Transport, command: &Command) -> Result<State> {
    if matches!(command, Command::Read) {
        return session.read().await;
    }
    let packet = command.packet()?;
    if matches!(command, Command::Wake(_)) {
        session
            .write(&protocol::wake_start())
            .await
            .context(Unconfirmed)?;
        let s = session.read().await.context(Unconfirmed)?;
        ensure!(s.on && s.raw.abs_diff(3) <= 1, Unconfirmed);
    } else if matches!(command, Command::Fade(_, _) | Command::Sleep(_)) {
        ensure!(
            session.read().await?.on,
            "Turn on the light before the transition"
        );
    }
    let wrote = Instant::now();
    let response = session.write(&packet).await;
    crate::log(&format!(
        "GATT write elapsed_ms={} ok={}",
        wrote.elapsed().as_millis(),
        response.is_ok()
    ));
    if let Err(error) = response {
        // A lost acknowledgement must never restart a time-based transition.
        if !matches!(
            command,
            Command::Wake(_) | Command::Fade(_, _) | Command::Sleep(_)
        ) && let Ok(current) = session.read().await
            && command.matches(&current, None)
        {
            return Ok(current);
        }
        return Err(error).context(Unconfirmed);
    }
    let mut previous = None;
    for attempt in 0..5 {
        let state = session.read().await.context(Unconfirmed)?;
        if command.matches(&state, previous.as_ref()) {
            return Ok(state);
        }
        previous = Some(state);
        if attempt < 4 {
            tokio::time::sleep(Duration::from_millis(160)).await
        }
    }
    anyhow::bail!(Unconfirmed)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::RefCell;
    #[derive(Default)]
    struct Fake {
        writes: RefCell<Vec<Vec<u8>>>,
        unavailable: bool,
    }
    impl Transport for Fake {
        async fn read(&self) -> Result<State> {
            ensure!(!self.unavailable, "Lost connection");
            State::parse(&[1, 1, 1, 2, 1, 3, 6, 1, 1])
        }
        async fn write(&self, bytes: &[u8]) -> Result<()> {
            self.writes.borrow_mut().push(bytes.to_vec());
            Ok(())
        }
    }
    #[tokio::test]
    async fn ambiguous_write_is_never_repeated() {
        let f = Fake {
            unavailable: true,
            ..Default::default()
        };
        let error = exchange(&f, &Command::Power(true)).await.unwrap_err();
        assert!(error.is::<Unconfirmed>());
        assert_eq!(f.writes.borrow().len(), 1);
    }
    #[tokio::test]
    async fn wake_starts_dim_and_sends_one_transition() {
        let f = Fake::default();
        exchange(&f, &Command::Wake(1200)).await.unwrap();
        assert_eq!(
            *f.writes.borrow(),
            [
                protocol::wake_start(),
                Command::Wake(1200).packet().unwrap()
            ]
        );
    }
}
