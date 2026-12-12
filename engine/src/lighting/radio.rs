use crate::protocol::{Command, State};
use anyhow::Result;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Device {
    pub id: String,
    pub name: String,
}

#[cfg(windows)]
mod platform {
    use super::*;
    use crate::platform::windows::ble;
    pub async fn scan() -> Result<Vec<Device>> {
        let _apt = ble::Apartment::enter()?;
        Ok(ble::scan()
            .await?
            .into_iter()
            .map(|d| Device {
                id: ble::address_text(d.address),
                name: d.name,
            })
            .collect())
    }
    pub async fn pair(d: &Device) -> Result<State> {
        let _lock = ble::RadioLock::acquire()?;
        let _apt = ble::Apartment::enter()?;
        let address = ble::address(&d.id)?;
        ble::pair(address).await?;
        ble::execute(address, &[Command::Read]).await
    }
    pub async fn batch(d: &Device, commands: &[Command]) -> Result<State> {
        let _lock = ble::RadioLock::acquire()?;
        let _apt = ble::Apartment::enter()?;
        ble::execute(ble::address(&d.id)?, commands).await
    }
}
#[cfg(not(windows))]
use crate::platform::portable::ble as platform;
pub use platform::{batch, pair, scan};
pub async fn apply(d: &Device, cmd: Command) -> Result<State> {
    batch(d, &[cmd]).await
}
