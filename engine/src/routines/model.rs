use serde::{Deserialize, Serialize};
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
pub struct Routine {
    pub id: String,
    pub name: String,
    pub enabled: bool,
    pub mode: String,
    pub place: String,
    pub district: String,
    pub hint: String,
    pub time: String,
    pub days: u8,
    pub close: String,
    pub light: String,
    pub value: u8,
    pub next: Option<String>,
    pub skip: Option<String>,
}
impl Default for Routine {
    fn default() -> Self {
        Self {
            id: String::new(),
            name: String::new(),
            enabled: true,
            mode: "fixed".into(),
            time: "07:00".into(),
            place: String::new(),
            district: String::new(),
            hint: String::new(),
            days: 127,
            close: "after:60".into(),
            light: "last".into(),
            value: 0,
            next: None,
            skip: None,
        }
    }
}

use super::plan;
use anyhow::{Result, ensure};
use chrono::{Datelike, NaiveDateTime};
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum LightAction {
    Last,
    Brightness(u8),
    Fade(u8),
    Effect(u8),
}
impl LightAction {
    pub fn parse(kind: &str, value: u8) -> Result<Self> {
        Ok(match kind {
            "last" => Self::Last,
            "brightness" if (1..=100).contains(&value) => Self::Brightness(value),
            "fade-minutes" if (1..=60).contains(&value) => Self::Fade(value),
            "effect" if value > 0 && usize::from(value) < crate::protocol::EFFECTS.len() => {
                Self::Effect(value)
            }
            _ => anyhow::bail!("Invalid light action"),
        })
    }
}
impl Routine {
    pub fn validate(&self) -> Result<LightAction> {
        let name = self.name.trim();
        ensure!(
            !name.is_empty() && name.chars().count() <= 60 && !name.chars().any(char::is_control),
            "Use a name between 1 and 60 characters"
        );
        self.validate_schedule()?;
        LightAction::parse(&self.light, self.value)
    }
    pub fn validate_schedule(&self) -> Result<()> {
        ensure!(
            crate::calendar::MODES.contains(&self.mode.as_str()),
            "Unknown trigger"
        );
        ensure!((1..=127).contains(&self.days), "Select at least one day");
        if self.mode == "fixed" {
            chrono::NaiveTime::parse_from_str(&self.time, "%H:%M")?;
        }
        plan::closing(chrono::Local::now().naive_local(), &self.close)?;
        Ok(())
    }
    pub fn keep_skip(&self, previous: &Routine, now: NaiveDateTime) -> Option<String> {
        let s = previous.skip.as_ref()?;
        let at = plan::stamp(s).ok()?;
        if at <= now
            || self.mode != previous.mode
            || self.days & (1 << at.weekday().num_days_from_sunday()) == 0
        {
            return None;
        }
        let same = if self.mode == "fixed" {
            at.format("%H:%M").to_string() == self.time
        } else {
            crate::locations::schedule_place(self)
                .ok()
                .is_some_and(|p| {
                    crate::locations::schedule_place(previous).as_ref().ok() == Some(&p)
                })
        };
        same.then(|| s.clone())
    }
}
#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Listing {
    #[serde(flatten)]
    pub rule: Routine,
    pub health: Option<String>,
    pub next_off: Option<NaiveDateTime>,
    pub upcoming: Vec<NaiveDateTime>,
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn skip_follows_only_the_same_occurrence() {
        let now = plan::stamp("2026-03-01T12:00").unwrap();
        let old = Routine {
            skip: Some("2026-03-02T07:00".into()),
            ..Routine::default()
        };
        let mut edit = old.clone();
        edit.name = "Office".into();
        assert_eq!(edit.keep_skip(&old, now), old.skip);
        edit.time = "08:30".into();
        assert!(edit.keep_skip(&old, now).is_none());
        edit.time = "07:00".into();
        edit.days = 1;
        assert!(edit.keep_skip(&old, now).is_none());
        edit.days = 127;
        edit.mode = "sunrise".into();
        assert!(edit.keep_skip(&old, now).is_none());
    }
    #[test]
    fn validates_per_action_limits() {
        for (what, limit) in [("brightness", 100), ("fade-minutes", 60), ("effect", 17)] {
            assert!(LightAction::parse(what, limit).is_ok());
            assert!(LightAction::parse(what, 0).is_err());
            assert!(LightAction::parse(what, limit + 1).is_err());
        }
    }
}
