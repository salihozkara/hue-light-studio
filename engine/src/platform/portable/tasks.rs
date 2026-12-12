use crate::platform::register;
use crate::{
    plan,
    routine::{Listing, Routine},
    routines::{execution, queue::Entry},
};
use anyhow::{Context, Result, bail, ensure};
use chrono::Local;
use serde::{Deserialize, Serialize};
use std::{fs, path::PathBuf, process::Command};
use uuid::Uuid;

#[derive(Default, Serialize, Deserialize)]
struct Store {
    entries: Vec<Entry>,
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
pub fn list() -> Result<Vec<Listing>> {
    let _lock = locked()?;
    let mut rows = Vec::new();
    let now = Local::now().naive_local();
    for e in load()?.entries {
        let rule = local_rule(&e);
        let upcoming = if rule.enabled {
            plan::upcoming(&e.starts, now)
        } else {
            vec![]
        };
        let next_off = if !rule.enabled || rule.close == "manual" {
            None
        } else if let Some(off) = e.pending_off.filter(|t| *t > now) {
            Some(off)
        } else if let Some(start) = e.starts.iter().find(|t| **t > now) {
            plan::closing(*start, &rule.close)?
        } else {
            None
        };
        rows.push(Listing {
            rule,
            upcoming,
            next_off,
            health: None,
        });
    }
    rows.sort_by_key(|e| (!e.rule.enabled, e.rule.next.clone(), e.rule.name.clone()));
    Ok(rows)
}
pub(crate) fn checked(program: &str, args: &[&str]) -> Result<()> {
    let output = Command::new(program).args(args).output()?;
    ensure!(
        output.status.success(),
        "Scheduler setup failed: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    Ok(())
}
fn snapshot(id: &str) -> Result<Entry> {
    let _lock = locked()?;
    load()?
        .entries
        .into_iter()
        .find(|e| e.rule.id == id)
        .context("Routine not found")
}
fn commit(old: Option<&Entry>, updated: Option<Entry>, install: bool) -> Result<()> {
    let _lock = locked()?;
    let mut s = load()?;
    if let Some(before) = old {
        let i = s
            .entries
            .iter()
            .position(|e| e == before)
            .context("Routine occurrence changed")?;
        if let Some(after) = updated {
            s.entries[i] = after;
        } else {
            s.entries.remove(i);
        }
    } else if let Some(new) = updated {
        s.entries.push(new);
    }
    if install {
        register()?;
    }
    persist(&s)
}
pub fn save(rule: &Routine) -> Result<()> {
    rule.validate()?;
    let mut r = rule.clone();
    let now = Local::now().naive_local();
    if r.id.is_empty() {
        r.id = Uuid::new_v4().simple().to_string();
        r.skip = None;
        let starts = plan::schedule(&r)?;
        let entry = Entry {
            rule: r,
            starts,
            pending_off: None,
            refreshed: now.date(),
        };
        commit(None, Some(entry), true)
    } else {
        let old = snapshot(&r.id)?;
        r.skip = r.keep_skip(&old.rule, now);
        let starts = plan::schedule(&r)?;
        commit(Some(&old), Some(old.edited(r, starts, now)?), true)
    }
}
pub fn action(op: &str, id: &str, expected: Option<&str>) -> Result<()> {
    let old = snapshot(id)?;
    let mut e = old.clone();
    let r = local_rule(&e);
    match op {
        "Delete" => {
            return commit(Some(&old), None, false);
        }
        "Disable" => {
            e.rule.enabled = false;
            e.pending_off = None
        }
        "Enable" => {
            e.starts = plan::schedule(&e.rule)?;
            e.rule.enabled = true
        }
        "Skip" | "UndoSkip" => {
            let current = if op == "Skip" { r.next } else { r.skip };
            ensure!(
                expected.is_some() && current.as_deref() == expected,
                "Routine occurrence changed"
            );
            e.rule.skip = if op == "Skip" { current } else { None };
            e.starts = plan::schedule(&e.rule)?;
        }
        "RefreshPrayer" => {
            e.starts = plan::schedule(&e.rule)?;
        }
        _ => bail!("Unknown routine action"),
    };
    commit(Some(&old), Some(e), false)
}
pub fn tick() -> Result<()> {
    let now = Local::now().naive_local();
    let mut due = Vec::new();
    let refresh = {
        let _lock = locked()?;
        let mut s = load()?;
        let mut changed = false;
        for e in &mut s.entries {
            changed |= e.claim(now, &mut due);
        }
        if changed {
            persist(&s)?;
        }
        s.entries
            .into_iter()
            .filter(|e| e.rule.enabled && (e.refreshed != now.date() || e.starts.is_empty()))
            .map(|e| e.rule.id)
            .collect::<Vec<_>>()
    };
    due.sort_by_key(|e| (e.at, e.opening));
    let mut failed = false;
    for event in due {
        let rule = &event.rule;
        let result = if event.opening {
            execution::open(&rule.id, event.at, &rule.light, rule.value).map(|_| ())
        } else {
            execution::close(&rule.id, &rule.close)
        };
        if let Err(error) = result {
            failed = true;
            crate::log(&format!("Scheduled light action failed: {error:#}"));
        } else if event.opening {
            let _lock = locked()?;
            let mut s = load()?;
            if let Some(e) = s.entries.iter_mut().find(|e| e.rule.id == rule.id) {
                e.acknowledge(&event, true)?;
                persist(&s)?;
            }
        }
    }
    // Calendar retrieval can be slow. Do it after dispatch, outside the store lock.
    for id in refresh {
        if let Err(e) = refresh_dates(&id) {
            crate::log(&format!("Calendar refresh failed: {e:#}"));
        }
    }
    ensure!(!failed, "A scheduled light action failed");
    Ok(())
}
fn refresh_dates(id: &str) -> Result<()> {
    let old = snapshot(id)?;
    if !old.rule.enabled {
        return Ok(());
    }
    let mut e = old.clone();
    e.starts = plan::schedule(&old.rule)?;
    e.refreshed = Local::now().date_naive();
    commit(Some(&old), Some(e), false)
}
