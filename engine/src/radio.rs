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
    use crate::windows_ble as ble;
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
    pub async fn pair(d: &Device) -> Result<()> {
        let _apt = ble::Apartment::enter()?;
        ble::pair(ble::address(&d.id)?).await
    }
    pub async fn apply(d: &Device, cmd: Command) -> Result<State> {
        let _lock = ble::RadioLock::acquire()?;
        let _apt = ble::Apartment::enter()?;
        ble::execute(ble::address(&d.id)?, cmd).await
    }
}
#[cfg(not(windows))]
#[path = "portable_ble.rs"]
mod platform;
pub use platform::{apply, pair, scan};
