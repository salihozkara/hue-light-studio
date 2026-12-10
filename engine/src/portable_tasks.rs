use crate::{calendar, plan, routine::Routine};
use anyhow::{Context, Result, bail, ensure};
use chrono::{Duration, Local, NaiveDateTime};
use serde::{Deserialize, Serialize};
use std::{fs, path::PathBuf, process::Command};
use uuid::Uuid;

#[derive(Default, Serialize, Deserialize)]
struct Store {
    entries: Vec<Entry>,
}
#[derive(Serialize, Deserialize)]
struct Entry {
    rule: Routine,
    starts: Vec<NaiveDateTime>,
    pending_off: Option<NaiveDateTime>,
    refreshed: chrono::NaiveDate,
}
fn path() -> Result<PathBuf> {
    Ok(crate::data_dir()?.join("routines.json"))
}
fn locked() -> Result<fs::File> {
    let f = fs::OpenOptions::new()
        .create(true)
        .truncate(false)
        .read(true)
        .write(true)
        .open(crate::data_dir()?.join("routines.lock"))?;
    fs2::FileExt::lock_exclusive(&f)?;
    Ok(f)
}
fn load() -> Result<Store> {
    match fs::read(path()?) {
        Ok(s) => Ok(serde_json::from_slice(&s)?),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(Store::default()),
        Err(e) => Err(e.into()),
    }
}
fn persist(s: &Store) -> Result<()> {
    crate::atomic_write(&path()?, &serde_json::to_vec_pretty(s)?)
}
fn schedule(rule: &Routine) -> Result<Vec<NaiveDateTime>> {
    let place = if rule.mode == "fixed" || rule.district.is_empty() {
        rule.place.clone()
    } else {
        let d = calendar::DISTRICTS
            .iter()
            .find(|d| d.id == rule.district)
            .context("Choose a district")?;
        if calendar::solar(&rule.mode) {
            d.coords.clone()
        } else {
            format!("https://namazvakitleri.diyanet.gov.tr/tr-TR/{}", d.calendar)
        }
    };
    let input = serde_json::from_value(
        serde_json::json!({"mode":rule.mode,"at":rule.time,"days":rule.days,"place":place,"skip":rule.skip,"close":rule.close}),
    )?;
    Ok(plan::run(&input)?.wake.into_iter().map(|t| t.at).collect())
}
fn local_rule(e: &Entry) -> Routine {
    let mut r = e.rule.clone();
    let now = Local::now().naive_local();
    r.next = if r.enabled {
        e.starts
            .iter()
            .find(|t| **t >= now)
            .map(|t| t.format("%Y-%m-%dT%H:%M").to_string())
    } else {
        None
    };
    r.skip = r.skip.filter(|s| plan::stamp(s).is_ok_and(|d| d > now));
    r
}
pub fn list() -> Result<Vec<Routine>> {
    let _lock = locked()?;
    let mut rows: Vec<_> = load()?.entries.iter().map(local_rule).collect();
    rows.sort_by_key(|r| (!r.enabled, r.next.clone(), r.name.clone()));
    Ok(rows)
}
fn checked(program: &str, args: &[&str]) -> Result<()> {
    let output = Command::new(program).args(args).output()?;
    ensure!(
        output.status.success(),
        "Scheduler setup failed: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    Ok(())
}
#[cfg(target_os = "linux")]
fn register() -> Result<()> {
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
#[cfg(target_os = "macos")]
fn register() -> Result<()> {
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
pub fn save(rule: &Routine) -> Result<()> {
    ensure!(
        !rule.name.trim().is_empty() && rule.name.chars().count() <= 60,
        "Enter a routine name"
    );
    ensure!(
        calendar::MODES.contains(&rule.mode.as_str()),
        "Invalid trigger"
    );
    ensure!(
        match rule.light.as_str() {
            "last" => true,
            "brightness" => (1..=100).contains(&rule.value),
            "fade-minutes" => (1..=60).contains(&rule.value),
            "effect" => rule.value > 0 && usize::from(rule.value) < crate::protocol::EFFECTS.len(),
            _ => false,
        },
        "Invalid light action"
    );
    let _lock = locked()?;
    let mut s = load()?;
    let mut r = rule.clone();
    let existing = if r.id.is_empty() {
        r.id = Uuid::new_v4().simple().to_string();
        None
    } else {
        Some(
            s.entries
                .iter()
                .position(|e| e.rule.id == r.id)
                .context("Routine not found")?,
        )
    };
    let starts = schedule(&r)?;
    let mut entry = Entry {
        rule: r,
        starts,
        pending_off: None,
        refreshed: Local::now().date_naive(),
    };
    if let Some(i) = existing {
        entry.pending_off = s.entries[i].pending_off;
        s.entries[i] = entry;
    } else {
        s.entries.push(entry);
    }
    register()?;
    persist(&s)
}
pub fn action(op: &str, id: &str, expected: Option<&str>) -> Result<()> {
    let _lock = locked()?;
    let mut s = load()?;
    let i = s
        .entries
        .iter()
        .position(|e| e.rule.id == id)
        .context("Routine not found")?;
    let e = &mut s.entries[i];
    let r = local_rule(e);
    match op {
        "Delete" => {
            s.entries.remove(i);
        }
        "Disable" => {
            e.rule.enabled = false;
            e.pending_off = None
        }
        "Enable" => {
            e.starts = schedule(&e.rule)?;
            e.rule.enabled = true
        }
        "Skip" | "UndoSkip" => {
            let current = if op == "Skip" { r.next } else { r.skip };
            ensure!(
                expected.is_some() && current.as_deref() == expected,
                "Routine occurrence changed"
            );
            e.rule.skip = if op == "Skip" { current } else { None };
            e.starts = schedule(&e.rule)?;
        }
        "RefreshPrayer" => {
            e.starts = schedule(&e.rule)?;
        }
        _ => bail!("Unknown routine action"),
    };
    persist(&s)
}
pub fn tick() -> Result<()> {
    let _lock = locked()?;
    let mut s = load()?;
    let now = Local::now().naive_local();
    let cutoff = now - Duration::minutes(3);
    let mut due = Vec::new();
    let mut changed = false;
    for e in &mut s.entries {
        if !e.rule.enabled {
            continue;
        }
        if let Some(t) = e.pending_off.filter(|t| *t <= now) {
            if t >= cutoff {
                due.push((t, "off".to_owned(), 0));
            }
            e.pending_off = None;
            changed = true;
        }
        for t in e
            .starts
            .iter()
            .copied()
            .filter(|t| *t >= cutoff && *t <= now)
        {
            due.push((t, e.rule.light.clone(), e.rule.value));
            e.pending_off = plan::closing(t, &e.rule.close)?;
        }
        let count = e.starts.len();
        e.starts.retain(|t| *t > now);
        changed |= count != e.starts.len();
        if e.refreshed != now.date() || e.starts.is_empty() {
            match schedule(&e.rule) {
                Ok(dates) => {
                    e.starts = dates;
                    e.refreshed = now.date();
                    changed = true;
                }
                Err(error) => crate::log(&format!("Schedule refresh failed: {error:#}")),
            }
        }
    }
    if changed {
        persist(&s)?;
    }
    drop(_lock);
    due.sort_by_key(|v| (v.0, v.1 != "off"));
    for (_, kind, value) in due {
        let result = if kind == "off" {
            crate::apply(crate::Command::Power(false))
        } else {
            crate::start_light(&kind, value)
        };
        if let Err(error) = result {
            crate::log(&format!("Scheduled light action failed: {error:#}"));
        }
    }
    Ok(())
}
