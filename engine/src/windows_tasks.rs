use crate::calendar::{DISTRICTS, MODES, solar};
use crate::routine::Routine;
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
pub fn list() -> Result<Vec<Routine>> {
    Ok(serde_json::from_slice(&invoke(
        include_str!("../platform/list.ps1"),
        &[],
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
    invoke(include_str!("../platform/tasks.ps1"), &args)?;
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
    let title = r.name.trim();
    ensure!(
        !title.is_empty() && title.chars().count() <= 60 && !title.chars().any(char::is_control),
        "Use a name between 1 and 60 characters"
    );
    ensure!(r.days > 0 && r.days <= 127, "Select at least one day");
    crate::plan::closing(chrono::Local::now().naive_local(), &r.close)?;
    ensure!(MODES.contains(&r.mode.as_str()), "Unknown trigger");
    let mut args: Vec<String> = vec![];
    let mut set = |k: &str, v: &str| {
        args.extend([k.to_string(), v.to_string()]);
    };
    set("-Title", title);
    set("-Days", &r.days.to_string());
    set("-Close", &r.close);
    let op = if r.mode == "fixed" {
        chrono::NaiveTime::parse_from_str(&r.time, "%H:%M")?;
        set("-At", &r.time);
        "Set"
    } else {
        let place = if !r.district.is_empty() {
            let d = DISTRICTS
                .iter()
                .find(|d| d.id == r.district)
                .context("District not found")?;
            set("-District", &d.id);
            if solar(&r.mode) {
                d.coords.clone()
            } else {
                format!("https://namazvakitleri.diyanet.gov.tr/tr-TR/{}", d.calendar)
            }
        } else {
            r.place.clone()
        };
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
    match r.light.as_str() {
        "last" => set("-FadeMinutes", "0"),
        "brightness" if (1..=100).contains(&r.value) => set("-Brightness", &r.value.to_string()),
        "fade-minutes" if (1..=60).contains(&r.value) => set("-FadeMinutes", &r.value.to_string()),
        "effect" if r.value > 0 && (r.value as usize) < crate::protocol::EFFECTS.len() => {
            set("-Effect", &r.value.to_string())
        }
        _ => bail!("Invalid light action"),
    }
    let create = r.id.is_empty();
    let id = if create {
        uuid::Uuid::new_v4().simple().to_string()
    } else {
        r.id.clone()
    };
    change(op, &id, args, create)
}
