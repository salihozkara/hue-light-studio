use crate::routine::Routine;
use crate::routine::{LightAction, Listing};
use anyhow::{Context, Result, bail, ensure};
use std::{io::Write, os::windows::process::CommandExt, process::Command};

fn invoke(script: &str, args: &[String]) -> Result<Vec<u8>> {
    let mut file = tempfile::Builder::new().suffix(".ps1").tempfile()?;
    file.write_all(&[0xef, 0xbb, 0xbf])?;
    file.write_all(script.trim_start_matches('\u{feff}').as_bytes())?;
    file.flush()?;
    let script_path = file.into_temp_path();
    let ps = std::path::PathBuf::from(
        std::env::var_os("SystemRoot").context("Windows system directory unavailable")?,
    )
    .join("System32/WindowsPowerShell/v1.0/powershell.exe");
    let output = Command::new(ps)
        .args([
            "-NoProfile",
            "-NonInteractive",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
        ])
        .arg(&script_path)
        .args(args)
        .env("HUE_GO_DATA_DIR", crate::data_dir()?)
        .creation_flags(0x08000000)
        .output()?;
    if !output.status.success() {
        let text = String::from_utf8_lossy(&output.stderr);
        let msg = text.lines().next().unwrap_or("Windows task update failed");
        if msg.contains("Routine occurrence changed") {
            bail!("Routine occurrence changed. Refresh routines")
        }
        bail!("{msg}")
    }
    Ok(output.stdout)
}
pub fn list() -> Result<Vec<Listing>> {
    Ok(serde_json::from_slice(&invoke(
        include_str!("../../../platform/windows/list.ps1"),
        &[
            "-Executable".into(),
            std::env::current_exe()?.to_string_lossy().into_owned(),
        ],
    )?)?)
}
fn change(operation: &str, id: &str, mut options: Vec<String>, create: bool) -> Result<()> {
    ensure!(
        matches!(id, "morning" | "evening")
            || (id.len() == 32 && id.bytes().all(|b| b.is_ascii_hexdigit())),
        "Invalid routine"
    );
    let mut args = vec![
        "-Operation".into(),
        operation.into(),
        "-RoutineId".into(),
        id.into(),
        if create {
            "-CreateRoutine".into()
        } else {
            "-RequireExisting".into()
        },
        "-Executable".into(),
        std::env::current_exe()?.to_string_lossy().into_owned(),
    ];
    args.append(&mut options);
    invoke(include_str!("../../../platform/windows/tasks.ps1"), &args)?;
    Ok(())
}
pub fn action(op: &str, id: &str, expected: Option<&str>) -> Result<()> {
    ensure!(
        matches!(
            op,
            "Skip" | "UndoSkip" | "Disable" | "Enable" | "Delete" | "RefreshPrayer"
        ),
        "Invalid operation"
    );
    let mut args = vec![];
    if let Some(v) = expected {
        crate::plan::stamp(v)?;
        args.extend(["-Expected".into(), v.into()])
    }
    change(op, id, args, false)
}
pub fn save(r: &Routine) -> Result<()> {
    let light = r.validate()?;
    let title = r.name.trim();
    let mut args: Vec<String> = vec![];
    let mut set = |k: &str, v: &str| {
        args.extend([k.to_string(), v.to_string()]);
    };
    set("-Title", title);
    set("-Days", &r.days.to_string());
    set("-Close", &r.close);
    let op = if r.mode == "fixed" {
        set("-At", &r.time);
        "Set"
    } else {
        let place = crate::locations::schedule_place(r)?;
        if !r.district.is_empty() {
            set("-District", &r.district);
        }
        ensure!(!place.is_empty(), "Choose a district");
        set("-Place", &place);
        match r.mode.as_str() {
            "sunrise" => "SetSunrise",
            "sunset" => "SetSunset",
            s => {
                set("-Prayer", s);
                "SetPrayer"
            }
        }
    };
    match light {
        LightAction::Last => set("-FadeMinutes", "0"),
        LightAction::Brightness(v) => set("-Brightness", &v.to_string()),
        LightAction::Fade(v) => set("-FadeMinutes", &v.to_string()),
        LightAction::Effect(v) => set("-Effect", &v.to_string()),
    }
    let create = r.id.is_empty();
    let id = if create {
        uuid::Uuid::new_v4().simple().to_string()
    } else {
        r.id.clone()
    };
    change(op, &id, args, create)
}
