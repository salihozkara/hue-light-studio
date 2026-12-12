#[cfg(windows)]
use crate::platform::windows::ble as windows_ble;
use crate::radio::Device;
use anyhow::{Context, Result, ensure};
use std::{
    fs,
    io::Write,
    path::{Path, PathBuf},
};

pub(crate) fn data_dir() -> Result<PathBuf> {
    #[cfg(windows)]
    let standard = std::env::var_os("LOCALAPPDATA").map(|p| PathBuf::from(p).join("HueGo"));
    #[cfg(not(windows))]
    let standard = directories::ProjectDirs::from("io", "Light Studio", "Hue Light Studio")
        .map(|d| d.data_local_dir().to_owned());
    let dir = std::env::var_os("HUE_GO_DATA_DIR")
        .map(PathBuf::from)
        .or(standard)
        .context("User data directory unavailable")?;
    fs::create_dir_all(&dir)?;
    Ok(dir)
}
pub(crate) fn atomic_write(path: &Path, bytes: &[u8]) -> Result<()> {
    let mut f = tempfile::NamedTempFile::new_in(path.parent().context("Invalid file path")?)?;
    f.write_all(bytes)?;
    f.as_file().sync_all()?;
    f.persist(path)?;
    Ok(())
}
pub(crate) fn log(message: &str) {
    if let Ok(dir) = data_dir()
        && let Ok(mut out) = fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(dir.join("studio.log"))
    {
        let _ = writeln!(out, "{} {message}", chrono::Local::now().format("%F %T"));
    }
}
pub(crate) fn device() -> Result<Device> {
    selected()?.context("Choose a light in Devices")
}

fn record(path: &Path) -> Result<Option<String>> {
    match fs::read_to_string(path) {
        Ok(text) => Ok(Some(text)),
        Err(err) if err.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(err) => Err(err).context("Could not read the saved light"),
    }
}

pub(crate) fn selected() -> Result<Option<Device>> {
    let dir = data_dir()?;
    #[cfg(windows)]
    {
        let Some(text) = record(&dir.join("device.txt"))? else {
            return Ok(None);
        };
        let id = windows_ble::address_text(windows_ble::address(&text)?);
        let name = fs::read(dir.join("desktop-device.json"))
            .ok()
            .and_then(|v| serde_json::from_slice::<(u64, String)>(&v).ok())
            .filter(|(a, _)| windows_ble::address_text(*a) == id)
            .map_or_else(|| "Hue Go".into(), |v| v.1);
        Ok(Some(Device { id, name }))
    }
    #[cfg(not(windows))]
    {
        let Some(text) = record(&dir.join("device.json"))? else {
            return Ok(None);
        };
        let d: Device = serde_json::from_str(&text)?;
        ensure!(
            !d.id.trim().is_empty() && !d.name.trim().is_empty(),
            "Invalid saved light"
        );
        Ok(Some(d))
    }
}
pub(crate) fn select(d: &Device) -> Result<()> {
    ensure!(
        !d.name.trim().is_empty() && d.name.len() <= 256,
        "Invalid device name"
    );
    let dir = data_dir()?;
    #[cfg(windows)]
    {
        let a = windows_ble::address(&d.id)?;
        atomic_write(
            &dir.join("desktop-device.json"),
            &serde_json::to_vec(&(a, &d.name))?,
        )?;
        atomic_write(
            &dir.join("device.txt"),
            windows_ble::address_text(a).as_bytes(),
        )
    }
    #[cfg(not(windows))]
    {
        atomic_write(&dir.join("device.json"), &serde_json::to_vec(d)?)
    }
}
