use super::{model::Routine, plan};
use anyhow::Result;
use chrono::{Duration, NaiveDate, NaiveDateTime};
use serde::{Deserialize, Serialize};
#[derive(Serialize, Deserialize, Clone, PartialEq)]
pub struct Entry {
    pub rule: Routine,
    pub starts: Vec<NaiveDateTime>,
    pub pending_off: Option<NaiveDateTime>,
    pub refreshed: NaiveDate,
}
#[derive(Clone)]
pub struct Due {
    pub rule: Routine,
    pub at: NaiveDateTime,
    pub opening: bool,
}
impl Entry {
    pub fn edited(
        &self,
        rule: Routine,
        starts: Vec<NaiveDateTime>,
        now: NaiveDateTime,
    ) -> Result<Self> {
        let pending_off = if !rule.enabled || rule.close == "manual" {
            None
        } else if rule.close == self.rule.close {
            self.pending_off
        } else if let Some((off, mins)) =
            self.pending_off.zip(self.rule.close.strip_prefix("after:"))
        {
            plan::closing(off - Duration::minutes(mins.parse()?), &rule.close)?.filter(|t| *t > now)
        } else {
            None
        };
        Ok(Self {
            rule,
            starts,
            pending_off,
            refreshed: now.date(),
        })
    }
    pub fn claim(&mut self, now: NaiveDateTime, events: &mut Vec<Due>) -> bool {
        if !self.rule.enabled {
            return false;
        }
        let cutoff = now - Duration::minutes(3);
        let before = (self.pending_off, self.starts.len());
        if self.rule.close == "manual" {
            self.pending_off = None
        }
        if let Some(at) = self.pending_off.filter(|t| *t <= now) {
            self.pending_off = None;
            if at >= cutoff {
                events.push(Due {
                    rule: self.rule.clone(),
                    at,
                    opening: false,
                });
            }
        }
        for &at in self.starts.iter().filter(|&&t| t >= cutoff && t <= now) {
            events.push(Due {
                rule: self.rule.clone(),
                at,
                opening: true,
            });
            self.pending_off = None;
        }
        self.starts.retain(|t| *t > now);
        before != (self.pending_off, self.starts.len())
    }
    pub fn acknowledge(&mut self, due: &Due, success: bool) -> Result<()> {
        if success && due.opening && self.rule == due.rule && self.rule.enabled {
            self.pending_off = plan::closing(due.at, &self.rule.close)?;
        }
        Ok(())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn failed_open_is_consumed_without_arming_a_close() {
        let now = plan::stamp("2026-01-02T11:00").unwrap();
        let mut entry = Entry {
            rule: Routine::default(),
            starts: vec![now],
            pending_off: None,
            refreshed: now.date(),
        };
        let mut due = Vec::new();
        assert!(entry.claim(now, &mut due));
        assert_eq!(due[0].rule.close, "after:60");
        entry.acknowledge(&due[0], false).unwrap();
        assert!(entry.pending_off.is_none());
        assert!(!entry.claim(now, &mut due));
        assert_eq!(due.len(), 1);
        entry.acknowledge(&due[0], true).unwrap();
        assert_eq!(entry.pending_off, Some(now + Duration::hours(1)));
        let mut edit = entry.rule.clone();
        edit.close = "manual".into();
        let mut changed = entry.edited(edit, vec![], now).unwrap();
        changed.acknowledge(&due[0], true).unwrap();
        assert!(changed.pending_off.is_none());
        assert!(!changed.claim(now + Duration::hours(1), &mut due));
        assert_eq!(due.len(), 1);
    }
}
