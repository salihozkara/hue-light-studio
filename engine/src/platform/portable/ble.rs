use crate::lighting::session;
use crate::{
    protocol::{Command, State},
    radio::Device,
};
use anyhow::Context;
use anyhow::Result;
use btleplug::api::Characteristic;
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
pub async fn pair(d: &Device) -> Result<State> {
    // CoreBluetooth and BlueZ negotiate authorization when protected GATT attributes are accessed.
    batch(d, &[Command::Read]).await
}
struct Connection<'a>(&'a Peripheral, &'a Characteristic);
impl session::Transport for Connection<'_> {
    async fn read(&self) -> Result<State> {
        State::parse(&self.0.read(self.1).await?)
    }
    async fn write(&self, data: &[u8]) -> Result<()> {
        self.0.write(self.1, data, WriteType::WithResponse).await?;
        Ok(())
    }
}
pub async fn batch(d: &Device, commands: &[Command]) -> Result<State> {
    let lock = std::fs::OpenOptions::new()
        .create(true)
        .truncate(false)
        .read(true)
        .write(true)
        .open(crate::data_dir()?.join("radio.lock"))?;
    fs2::FileExt::try_lock_exclusive(&lock).context("Another light command is running")?;
    let p = timeout(Duration::from_secs(9), locate(d)).await??;
    let result = timeout(Duration::from_secs(18), async {
        if let Err(error) = p.connect().await {
            crate::log(&format!(
                "BLE connect failed, retrying before write: {error}"
            ));
            sleep(Duration::from_millis(250)).await;
            p.connect().await?;
        }
        p.discover_services().await?;
        let c = p
            .characteristics()
            .into_iter()
            .find(|c| c.service_uuid == SERVICE && c.uuid == CONTROL)
            .context("Hue control service unavailable")?;
        session::execute(&Connection(&p, &c), commands).await
    })
    .await;
    let released = timeout(Duration::from_secs(3), p.disconnect()).await;
    let state = result.context(session::Unconfirmed)??;
    released
        .context(session::Unconfirmed)?
        .context(session::Unconfirmed)?;
    Ok(state)
}
