//! A scheduled close can consume only the opening that armed it.
use super::plan;
use crate::{Command, Device, State, atomic_write, data_dir, device, radio, runtime, start_on};
use anyhow::{Context, Result, ensure};
use chrono::{Duration, Local, NaiveDateTime};
use serde::{Deserialize, Serialize};
use std::{fs, path::PathBuf};

#[derive(Debug, Serialize, Deserialize, Clone, Copy, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum Outcome {
    Started,
    Confirmed,
    Failed,
    Unconfirmed,
    Closed,
}

#[derive(Serialize, Deserialize)]
pub struct Attempt {
    pub at: NaiveDateTime,
    pub outcome: Outcome,
}
#[derive(Serialize, Deserialize)]
struct Record {
    attempt: Attempt,
    light_id: String,
}
impl Record {
    fn permits(&self, light_id: &str, close: &str, now: NaiveDateTime) -> Result<bool> {
        if self.light_id != light_id
            || !matches!(self.attempt.outcome, Outcome::Started | Outcome::Confirmed)
        {
            return Ok(false);
        }
        Ok(plan::closing(self.attempt.at, close)?.is_some_and(|end| {
            end >= now - Duration::minutes(3)
                && end <= now + Duration::minutes(3)
                && now >= self.attempt.at
        }))
    }
}
fn path(id: &str) -> Result<PathBuf> {
    ensure!(
        !id.is_empty()
            && id.len() <= 64
            && id.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-'),
        "Invalid routine ID"
    );
    Ok(data_dir()?.join(format!("attempt-{id}.json")))
}
fn read(id: &str) -> Result<Option<Record>> {
    match fs::read(path(id)?) {
        Ok(v) => Ok(Some(serde_json::from_slice(&v)?)),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(e) => Err(e.into()),
    }
}
pub fn latest(id: &str) -> Option<Attempt> {
    read(id).ok().flatten().map(|r| r.attempt)
}
fn record(id: &str, at: NaiveDateTime, light_id: &str, outcome: Outcome) -> Result<()> {
    let row = Record {
        attempt: Attempt { at, outcome },
        light_id: light_id.into(),
    };
    atomic_write(&path(id)?, &serde_json::to_vec(&row)?)
}
// Task Scheduler can launch overlapping jobs in separate processes.
fn dispatch_lock() -> Result<fs::File> {
    let lock = fs::OpenOptions::new()
        .create(true)
        .truncate(false)
        .read(true)
        .write(true)
        .open(data_dir()?.join("dispatch.lock"))?;
    let deadline = std::time::Instant::now() + std::time::Duration::from_secs(12);
    loop {
        match lock.try_lock() {
            Ok(()) => return Ok(lock),
            Err(std::fs::TryLockError::WouldBlock) if std::time::Instant::now() < deadline => {
                std::thread::sleep(std::time::Duration::from_millis(60))
            }
            Err(error) => return Err(error).context("Routine dispatcher is busy"),
        }
    }
}
fn is_owner(id: &str) -> Result<bool> {
    match fs::read_to_string(data_dir()?.join("active-routine")) {
        Ok(owner) => Ok(owner == id),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(false),
        Err(e) => Err(e.into()),
    }
}
pub fn open(id: &str, at: NaiveDateTime, kind: &str, value: u8) -> Result<State> {
    let _guard = dispatch_lock()?;
    // Invalidate any old opening before making a fallible external call.
    record(id, at, "", Outcome::Failed)?;
    let d = device()?;
    let result = start_on(&d, kind, value);
    let outcome = match &result {
        Ok(_) if kind == "fade-minutes" => Outcome::Started,
        Ok(_) => Outcome::Confirmed,
        Err(e) if e.is::<crate::lighting::session::Unconfirmed>() => Outcome::Unconfirmed,
        Err(_) => Outcome::Failed,
    };
    if outcome != Outcome::Failed {
        atomic_write(&data_dir()?.join("active-routine"), id.as_bytes())?;
    }
    record(id, at, &d.id, outcome)?;
    result
}
pub fn close(id: &str, policy: &str) -> Result<()> {
    let _guard = dispatch_lock()?;
    if !is_owner(id)? {
        return Ok(());
    }
    let now = Local::now().naive_local();
    let Some(row) = read(id)? else { return Ok(()) };
    let d: Device = device()?;
    if !row.permits(&d.id, policy, now)? {
        return Ok(());
    }
    record(id, now, &d.id, Outcome::Unconfirmed)?;
    let result = runtime()?.block_on(radio::apply(&d, Command::Power(false)));
    if result.is_ok() {
        record(id, now, &d.id, Outcome::Closed)?;
    }
    result.map(|_| ())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn closing_needs_a_successful_matching_opening() {
        let at = plan::stamp("2026-03-04T06:40").unwrap();
        let due = at + Duration::hours(1);
        let mut record = Record {
            attempt: Attempt {
                at,
                outcome: Outcome::Started,
            },
            light_id: "test".into(),
        };
        assert!(record.permits("test", "after:60", due).unwrap());
        assert!(!record.permits("other", "after:60", due).unwrap());
        assert!(!record.permits("test", "manual", due).unwrap());
        assert!(
            !record
                .permits("test", "after:60", due + Duration::days(1))
                .unwrap()
        );
        for state in [Outcome::Failed, Outcome::Unconfirmed, Outcome::Closed] {
            record.attempt.outcome = state;
            assert!(!record.permits("test", "after:60", due).unwrap());
        }
    }
}
