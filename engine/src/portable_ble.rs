use super::*;
use anyhow::{Context, ensure};
use btleplug::api::{Central, Manager as _, Peripheral as _, ScanFilter, WriteType};
use btleplug::platform::{Adapter, Manager, Peripheral};
use tokio::time::{Duration, sleep, timeout};
use uuid::{Uuid, uuid};

const SERVICE: Uuid = uuid!("932c32bd-0000-47a2-835a-a8d455b859dd");
const CONTROL: Uuid = uuid!("932c32bd-0007-47a2-835a-a8d455b859dd");
async fn adapter() -> Result<Adapter> {
    Manager::new()
        .await?
        .adapters()
        .await?
        .into_iter()
        .next()
        .context("No Bluetooth adapter available")
}
async fn discover(a: &Adapter) -> Result<Vec<Peripheral>> {
    a.start_scan(ScanFilter::default()).await?;
    sleep(Duration::from_secs(3)).await;
    let result = a.peripherals().await;
    a.stop_scan().await?;
    Ok(result?)
}
pub async fn scan() -> Result<Vec<Device>> {
    timeout(Duration::from_secs(9), async {
        let a = adapter().await?;
        let mut found = Vec::new();
        for p in discover(&a).await? {
            if let Some(info) = p.properties().await? {
                let name = info.local_name.unwrap_or_default();
                if info.services.contains(&SERVICE) || name.to_lowercase().contains("hue") {
                    found.push(Device {
                        id: p.id().to_string(),
                        name: if name.is_empty() {
                            "Hue light".into()
                        } else {
                            name
                        },
                    });
                }
            }
        }
        Ok(found)
    })
    .await?
}
async fn locate(d: &Device) -> Result<Peripheral> {
    let a = adapter().await?;
    let cached = a.peripherals().await?;
    if let Some(p) = cached.into_iter().find(|p| p.id().to_string() == d.id) {
        return Ok(p);
    }
    discover(&a)
        .await?
        .into_iter()
        .find(|p| p.id().to_string() == d.id)
        .context("Light is out of range")
}
pub async fn pair(d: &Device) -> Result<()> {
    // CoreBluetooth and BlueZ negotiate authorization when protected GATT attributes are accessed.
    apply(d, Command::Read).await.map(|_| ())
}
pub async fn apply(d: &Device, cmd: Command) -> Result<State> {
    let lock = std::fs::OpenOptions::new()
        .create(true)
        .truncate(false)
        .read(true)
        .write(true)
        .open(crate::data_dir()?.join("radio.lock"))?;
    fs2::FileExt::try_lock_exclusive(&lock).context("Another light command is running")?;
    let p = timeout(Duration::from_secs(9), locate(d)).await??;
    let result = timeout(Duration::from_secs(18), async {
        p.connect().await?;
        p.discover_services().await?;
        let c = p
            .characteristics()
            .into_iter()
            .find(|c| c.service_uuid == SERVICE && c.uuid == CONTROL)
            .context("Hue control service unavailable")?;
        let read = || async { State::parse(&p.read(&c).await?) };
        if matches!(cmd, Command::Read) {
            return read().await;
        }
        let payload = cmd.packet()?;
        if matches!(cmd, Command::Wake(_)) {
            p.write(&c, &crate::protocol::wake_start(), WriteType::WithResponse)
                .await?;
            let s = read().await?;
            ensure!(
                s.on && s.raw.abs_diff(3) <= 1,
                "Wake start was not confirmed"
            );
        } else if matches!(cmd, Command::Fade(_, _) | Command::Sleep(_)) {
            ensure!(read().await?.on, "Turn on the light before a transition");
        }
        p.write(&c, &payload, WriteType::WithResponse).await?;
        let mut prev = None;
        for _ in 0..5 {
            let s = read().await?;
            if cmd.matches(&s, prev.as_ref()) {
                return Ok(s);
            }
            prev = Some(s);
            sleep(Duration::from_millis(160)).await;
        }
        anyhow::bail!("The light did not confirm the command")
    })
    .await;
    let released = timeout(Duration::from_secs(3), p.disconnect()).await;
    let state = result??;
    released??;
    Ok(state)
}
