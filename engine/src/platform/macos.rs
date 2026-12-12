use super::portable::tasks::checked;
use anyhow::{Context, Result, ensure};
use std::fs;
use std::process::Command;
pub(crate) fn register() -> Result<()> {
    let home = directories::BaseDirs::new().context("No home directory")?;
    let dir = home.home_dir().join("Library/LaunchAgents");
    fs::create_dir_all(&dir)?;
    let path = dir.join("io.huelightstudio.scheduler.plist");
    let exe = std::env::current_exe()?;
    let escaped = html_escape::encode_text(exe.to_str().context("Invalid executable path")?);
    let xml = format!(
        r#"<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Label</key><string>io.huelightstudio.scheduler</string><key>ProgramArguments</key><array><string>{escaped}</string><string>--tick</string></array><key>StartInterval</key><integer>30</integer><key>RunAtLoad</key><true/></dict></plist>"#
    );
    let uid = Command::new("id").arg("-u").output()?;
    ensure!(uid.status.success(), "Cannot determine user ID");
    let gui = format!("gui/{}", String::from_utf8(uid.stdout)?.trim());
    let name = format!("{gui}/io.huelightstudio.scheduler");
    let running = Command::new("launchctl")
        .args(["print", &name])
        .output()?
        .status
        .success();
    if running && fs::read(&path).ok().as_deref() == Some(xml.as_bytes()) {
        return Ok(());
    }
    crate::atomic_write(&path, xml.as_bytes())?;
    if running {
        checked("launchctl", &["bootout", &name])?;
    }
    checked(
        "launchctl",
        &["bootstrap", &gui, path.to_str().context("Invalid path")?],
    )
}
