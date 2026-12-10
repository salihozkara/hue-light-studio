use anyhow::{Context, Result, ensure};
use chrono::{Datelike, Duration, Local, NaiveDateTime as Stamp, NaiveTime};
use serde::{Deserialize, Serialize};
use std::collections::BTreeSet;
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Input {
    mode: String,
    at: Option<String>,
    place: Option<String>,
    days: u8,
    close: String,
    skip: Option<String>,
    known: Option<Vec<String>>,
    pending: Option<String>,
    active_start: Option<String>,
}
#[derive(Serialize, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct Trigger {
    pub at: Stamp,
    days: u8,
}
#[derive(Serialize)]
pub struct Plan {
    pub wake: Vec<Trigger>,
    pub off: Vec<Trigger>,
}
pub fn closing(start: Stamp, rule: &str) -> Result<Option<Stamp>> {
    if rule == "manual" {
        return Ok(None);
    }
    if let Some(v) = rule.strip_prefix("after:") {
        let n: i64 = v.parse()?;
        ensure!(
            (1..1440).contains(&n),
            "Turn-off delay must be 1–1439 minutes"
        );
        return Ok(Some(start + Duration::minutes(n)));
    }
    let t = NaiveTime::parse_from_str(
        rule.strip_prefix("at:").context("Invalid closing rule")?,
        "%H:%M",
    )?;
    let end = start.date().and_time(t);
    Ok(Some(if end <= start {
        end + Duration::days(1)
    } else {
        end
    }))
}
pub fn stamp(s: &str) -> Result<Stamp> {
    Ok(Stamp::parse_from_str(s, "%Y-%m-%dT%H:%M:%S")
        .or_else(|_| Stamp::parse_from_str(s, "%Y-%m-%dT%H:%M"))?)
}
fn mask(t: Stamp) -> u8 {
    1 << t.weekday().num_days_from_sunday()
}
fn build(c: &Input, now: Stamp, dates: Vec<Stamp>) -> Result<Plan> {
    ensure!((1..=127).contains(&c.days), "Select at least one day");
    let fixed = c.mode == "fixed";
    let skipped = c.skip.as_deref().map(stamp).transpose()?.map(|s| s.date());
    let dates: BTreeSet<_> = if fixed {
        let time = NaiveTime::parse_from_str(
            c.at.as_deref().context("A start time is required")?,
            "%H:%M",
        )?;
        (0..15)
            .map(|d| (now.date() + Duration::days(d)).and_time(time))
            .collect()
    } else {
        dates.into_iter().collect()
    };
    let mut seen = 0;
    let mut wake = Vec::new();
    let mut off = BTreeSet::new();
    for start in dates {
        let day = mask(start);
        if start <= now
            || c.days & day == 0
            || Some(start.date()) == skipped
            || (fixed && seen & day != 0)
        {
            continue;
        }
        seen |= day;
        wake.push(Trigger {
            at: start,
            days: if fixed { day } else { 0 },
        });
        if let Some(end) = closing(start, &c.close)? {
            off.insert(Trigger {
                at: end,
                days: if fixed { mask(end) } else { 0 },
            });
        }
    }
    ensure!(
        !wake.is_empty(),
        "No upcoming occurrence for the selected days"
    );
    let pending = if let Some(active) = &c.active_start {
        closing(stamp(active)?, &c.close)?
    } else {
        c.pending.as_deref().map(stamp).transpose()?
    };
    if let Some(at) = pending.filter(|v| *v > now && c.close != "manual") {
        off.insert(Trigger { at, days: 0 });
    }
    let off = off
        .into_iter()
        .filter_map(|mut end| {
            if wake.iter().any(|w| w.at == end.at) {
                return None;
            }
            if fixed
                && let Some(w) = wake
                    .iter()
                    .find(|w| mask(end.at) == w.days && end.at.time() == w.at.time())
            {
                if end.at >= w.at {
                    return None;
                }
                end.days = 0
            }
            Some(end)
        })
        .collect();
    Ok(Plan { wake, off })
}
pub fn run(c: &Input) -> Result<Plan> {
    let now = Local::now().naive_local();
    if c.mode == "fixed" {
        return build(c, now, vec![]);
    }
    if let Some(known) = &c.known
        && let Ok(plan) = build(
            c,
            now,
            known.iter().map(|s| stamp(s)).collect::<Result<_>>()?,
        )
    {
        return Ok(plan);
    }
    build(
        c,
        now,
        crate::calendar::starts(
            &c.mode,
            c.place.as_deref().context("A location is required")?,
        )?,
    )
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn friday_skip_after_midnight() {
        let c=serde_json::from_str(r#"{"mode":"fixed","at":"23:30","days":32,"close":"after:45","skip":"2025-01-03T23:30"}"#).unwrap();
        let p = build(&c, stamp("2025-01-03T12:00").unwrap(), vec![]).unwrap();
        assert_eq!(p.wake[0].at, stamp("2025-01-10T23:30").unwrap());
        assert_eq!(p.off[0].at, stamp("2025-01-11T00:15").unwrap());
        assert_eq!(p.off[0].days, 64)
    }
    #[test]
    fn manual() {
        assert_eq!(
            closing(stamp("2025-01-01T08:00").unwrap(), "manual").unwrap(),
            None
        )
    }
}
