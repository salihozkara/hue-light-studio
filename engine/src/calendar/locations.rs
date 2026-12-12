use crate::{
    calendar::{self, DISTRICTS},
    routine::Routine,
};
use anyhow::{Context, Result, ensure};
use serde::Serialize;
use std::sync::LazyLock;
use unicode_normalization::{UnicodeNormalization, char::is_combining_mark};

struct City {
    id: &'static str,
    name: &'static str,
    label: &'static str,
    coords: &'static str,
    country: &'static str,
    aliases: &'static str,
}
static CITIES: LazyLock<Vec<City>> = LazyLock::new(|| {
    include_str!("../../../data/world-cities.tsv")
        .lines()
        .map(|line| {
            let cols: Vec<_> = line.split('\t').collect();
            let [id, name, label, coords, country, aliases] = cols.as_slice() else {
                panic!("Malformed city record")
            };
            City {
                id,
                name,
                label,
                coords,
                country,
                aliases,
            }
        })
        .collect()
});

#[derive(Serialize)]
pub struct Location {
    pub id: String,
    pub label: String,
}
fn normalized(s: &str) -> String {
    s.to_lowercase()
        .replace('ı', "i")
        .nfkd()
        .filter(|c| !is_combining_mark(*c))
        .collect()
}
pub fn search(query: &str) -> Vec<Location> {
    let q = normalized(query.trim());
    if !(2..=100).contains(&q.chars().count()) {
        return vec![];
    }
    let words: Vec<_> = q.split_whitespace().collect();
    let mut matches = Vec::new();
    for d in DISTRICTS.iter() {
        let name = normalized(&d.name);
        let label = format!("{}, {}, Türkiye", d.name, d.province);
        let searchable = format!("{name} {} turkiye turkey tr", normalized(&d.province));
        if words.iter().all(|w| searchable.contains(w)) {
            let score = if name == q {
                0
            } else if name.starts_with(&q) {
                2
            } else {
                4
            };
            matches.push((
                score,
                Location {
                    id: d.id.clone(),
                    label,
                },
            ));
        }
    }
    for c in CITIES.iter() {
        let aliases = c.aliases;
        // The index is population-ordered; stable sorting preserves that order within a rank.
        let score = if aliases.split('|').any(|s| s == q) {
            if normalized(c.name) == q { 0 } else { 1 }
        } else if aliases.starts_with(&q) {
            2
        } else if aliases.split('|').any(|s| s.starts_with(&q)) {
            3
        } else if words.len() > 1 {
            let region = normalized(c.label);
            if !words.iter().all(|w| {
                region.contains(w) || aliases.contains(w) || c.country.eq_ignore_ascii_case(w)
            }) {
                continue;
            }
            4
        } else {
            continue;
        };
        matches.push((
            score,
            Location {
                id: format!("geo:{}", c.id),
                label: c.label.into(),
            },
        ));
    }
    matches.sort_by_key(|(rank, _)| *rank);
    matches.into_iter().take(24).map(|(_, loc)| loc).collect()
}
fn city(id: &str) -> Result<&'static City> {
    CITIES
        .iter()
        .find(|city| city.id == id)
        .context("City not found")
}
pub fn world_coords(id: &str) -> Result<&'static str> {
    Ok(city(id)?.coords)
}
pub fn schedule_place(r: &Routine) -> Result<String> {
    if r.mode == "fixed" {
        return Ok(String::new());
    }
    if r.district.is_empty() {
        return Ok(r.place.clone());
    }
    if let Some(id) = r.district.strip_prefix("geo:") {
        let c = city(id)?;
        return if calendar::solar(&r.mode) {
            Ok(c.coords.into())
        } else {
            let reference = crate::world_prayer::Reference::parse(&r.place)?;
            ensure!(reference.id == id, "Prayer calendar and city do not match");
            Ok(r.place.clone())
        };
    }
    let d = DISTRICTS
        .iter()
        .find(|d| d.id == r.district)
        .context("District not found")?;
    Ok(if calendar::solar(&r.mode) {
        d.coords.clone()
    } else {
        format!("https://namazvakitleri.diyanet.gov.tr/tr-TR/{}", d.calendar)
    })
}
// Resolve display names without changing saved tasks or records.
pub fn identify(r: &mut Routine) {
    if r.mode == "fixed" {
        return;
    }
    if let Some(id) = r.district.strip_prefix("geo:") {
        if let Ok(c) = city(id) {
            r.hint = c.label.into()
        }
        return;
    }
    let calendar_id = calendar::district_id(&r.place).ok();
    let district = if r.district.is_empty() {
        DISTRICTS.iter().find(|d| {
            r.place == d.coords
                || calendar_id.is_some_and(|id| d.calendar.split('/').next() == Some(id))
        })
    } else {
        DISTRICTS.iter().find(|d| d.id == r.district)
    };
    if let Some(d) = district {
        r.district = d.id.clone();
        r.hint = format!("{}, {}, Türkiye", d.name, d.province);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn each_city_uses_its_own_calendar_and_settings() {
        let mut r = Routine {
            mode: "sunset".into(),
            district: "geo:2643743".into(),
            ..Default::default()
        };
        assert_eq!(
            schedule_place(&r).unwrap(),
            world_coords("2643743").unwrap()
        );
        r.mode = "asr".into();
        r.place = "aladhan:1850147:3:0".into();
        assert!(schedule_place(&r).is_err());
        r.place = "aladhan:2643743:3:0".into();
        assert_eq!(schedule_place(&r).unwrap(), r.place);
        r.district = "ankara/cankaya".into();
        assert!(
            schedule_place(&r)
                .unwrap()
                .starts_with("https://namazvakitleri.diyanet.gov.tr/")
        );
    }
}
