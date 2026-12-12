use super::portable::tasks::checked;
use anyhow::{Context, Result, ensure};
use std::fs;
pub(crate) fn register() -> Result<()> {
    let dir = directories::BaseDirs::new()
        .context("No home directory")?
        .config_dir()
        .join("systemd/user");
    fs::create_dir_all(&dir)?;
    let exe = std::env::current_exe()?
        .to_string_lossy()
        .replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace('%', "%%")
        .replace('$', "$$");
    ensure!(!exe.contains(['\r', '\n']), "Invalid executable path");
    let service = format!(
        "[Unit]\nDescription=Hue Light Studio routine runner\n[Service]\nType=oneshot\nExecStart=\"{exe}\" --tick\n"
    );
    crate::atomic_write(&dir.join("hue-light-studio.service"), service.as_bytes())?;
    crate::atomic_write(&dir.join("hue-light-studio.timer"),b"[Unit]\nDescription=Check scheduled lighting routines\n[Timer]\nOnCalendar=*-*-* *:*:00\nAccuracySec=1s\n[Install]\nWantedBy=timers.target\n")?;
    checked("systemctl", &["--user", "daemon-reload"])?;
    checked(
        "systemctl",
        &["--user", "enable", "--now", "hue-light-studio.timer"],
    )
}
