pub(crate) mod locations;
pub(crate) mod world_prayer;
use anyhow::{Context, Result, bail, ensure};
use chrono::{
    DateTime, Datelike, Duration, FixedOffset, Local, NaiveDate, NaiveDateTime, NaiveTime,
    TimeZone, Utc,
};
use regex::Regex;
use serde::Deserialize;
use std::{collections::BTreeMap, fs, process::Command, sync::LazyLock};
#[derive(Deserialize, serde::Serialize, Debug)]
pub struct District {
    pub id: String,
    pub name: String,
    pub province: String,
    pub coords: String,
    pub calendar: String,
    #[serde(default)]
    pub central: bool,
}
pub static DISTRICTS: LazyLock<Vec<District>> = LazyLock::new(|| {
    serde_json::from_str(include_str!("../../../data/districts.json")).expect("bundled districts")
});
pub const MODES: &[&str] = &[
    "fixed", "sunrise", "sunset", "adhan", "imsak", "sun", "dhuhr", "asr", "maghrib", "isha",
];
pub fn solar(mode: &str) -> bool {
    matches!(mode, "sunrise" | "sunset")
}
pub fn normalize(name: &str) -> String {
    name.to_lowercase()
        .replace('ı', "i")
        .replace('ç', "c")
        .replace('ğ', "g")
        .replace('ş', "s")
        .replace('ö', "o")
        .replace('ü', "u")
        .replace('\u{307}', "")
}
pub fn coordinates(raw: &str) -> Result<(f64, f64)> {
    let (a, b) = raw
        .split_once(',')
        .context("Missing district coordinates")?;
    let a: f64 = a.parse()?;
    let b: f64 = b.parse()?;
    ensure!(a.abs() < 90. && b.abs() <= 180., "Invalid coordinates");
    Ok((a, b))
}
fn solar_at(date: NaiveDate, latitude: f64, longitude: f64, rise: bool) -> Option<NaiveDateTime> {
    let g = std::f64::consts::TAU * f64::from(date.ordinal0())
        / f64::from(if date.leap_year() { 366 } else { 365 });
    let eq = 229.18
        * (0.000075 + 0.001868 * g.cos()
            - 0.032077 * g.sin()
            - 0.014615 * (2. * g).cos()
            - 0.040849 * (2. * g).sin());
    let decl = 0.006918 - 0.399912 * g.cos() + 0.070257 * g.sin() - 0.006758 * (2. * g).cos()
        + 0.000907 * (2. * g).sin()
        - 0.002697 * (3. * g).cos()
        + 0.00148 * (3. * g).sin();
    let lat = latitude.to_radians();
    let c = (90.833_f64.to_radians().cos() - lat.sin() * decl.sin()) / (lat.cos() * decl.cos());
    if c.abs() > 1. {
        return None;
    }
    let minutes =
        720. - 4. * longitude - eq + (if rise { -4. } else { 4. }) * c.acos().to_degrees();
    let utc = Utc.from_utc_datetime(&date.and_time(NaiveTime::MIN))
        + Duration::minutes(minutes.round() as i64);
    Some(utc.with_timezone(&Local).naive_local())
}
pub(crate) fn download(url: &str) -> Result<String> {
    #[cfg(windows)]
    let curl = std::path::PathBuf::from(
        std::env::var_os("SystemRoot").context("Windows system directory unavailable")?,
    )
    .join("System32/curl.exe");
    #[cfg(not(windows))]
    let curl = "/usr/bin/curl";
    let mut command = Command::new(curl);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        command.creation_flags(0x08000000);
    }
    let r = command
        .args([
            "--disable",
            "--fail",
            "--silent",
            "--show-error",
            "--proto",
            "=https",
            "--max-time",
            "8",
            "--max-filesize",
            "2000000",
            url,
        ])
        .output()?;
    ensure!(
        r.status.success() && r.stdout.len() <= 2_000_000,
        "Calendar service unavailable"
    );
    Ok(String::from_utf8(r.stdout)?)
}
pub(crate) fn district_id(url: &str) -> Result<&str> {
    static URL: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(
            r"^https://namazvakitleri\.diyanet\.gov\.tr/tr-TR/([0-9]{1,6})/[a-z0-9-]{1,100}/?$",
        )
        .unwrap()
    });
    Ok(URL
        .captures(url)
        .and_then(|c| c.get(1))
        .context("Invalid Diyanet district calendar")?
        .as_str())
}
fn prayer_rows(page: &str, url: &str, mode: &str, today: NaiveDate) -> Result<Vec<NaiveDateTime>> {
    let canon = Regex::new(r#"<link\s+rel="canonical"\s+href="([^"]+)""#)?;
    let canonical = canon
        .captures(page)
        .and_then(|c| c.get(1))
        .context("Calendar district does not match")?;
    ensure!(
        district_id(canonical.as_str())? == district_id(url)?,
        "Calendar district does not match"
    );
    let table = Regex::new("(?s)<table\\b[^>]*>(.*?)</table>")?;
    let head = Regex::new("(?s)<th\\b[^>]*>(.*?)</th>")?;
    let row = Regex::new("(?s)<tr\\b[^>]*>(.*?)</tr>")?;
    let cell = Regex::new("(?s)<td\\b[^>]*>(.*?)</td>")?;
    let column = match mode {
        "adhan" | "sun" => "Güneş",
        "imsak" => "İmsak",
        "dhuhr" => "Öğle",
        "asr" => "İkindi",
        "maghrib" => "Akşam",
        "isha" => "Yatsı",
        _ => bail!("Unknown prayer time"),
    };
    let months = [
        "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim",
        "Kasım", "Aralık",
    ];
    let mut times = BTreeMap::new();
    for t in table.captures_iter(page) {
        let body = t.get(1).unwrap().as_str();
        let headers: Vec<_> = head
            .captures_iter(body)
            .map(|m| html_escape::decode_html_entities(m.get(1).unwrap().as_str().trim()))
            .collect();
        if !headers.iter().map(|s| s.as_ref()).take(4).eq([
            "Miladi Tarih",
            "Hicri Tarih",
            "İmsak",
            "Güneş",
        ]) {
            continue;
        }
        let idx = headers
            .iter()
            .position(|v| *v == column)
            .context("Missing calendar column")?;
        for r in row.captures_iter(body) {
            let cells: Vec<_> = cell
                .captures_iter(r.get(1).unwrap().as_str())
                .map(|m| html_escape::decode_html_entities(m.get(1).unwrap().as_str().trim()))
                .collect();
            if cells.is_empty() {
                continue;
            }
            ensure!(cells.len() > idx.max(3), "Incomplete calendar row");
            let date: Vec<_> = cells[0].split_whitespace().collect();
            ensure!(date.len() >= 3, "Malformed date");
            let month = months
                .iter()
                .position(|m| *m == date[1])
                .context("Unknown month")? as u32
                + 1;
            let d = NaiveDate::from_ymd_opt(date[2].parse()?, month, date[0].parse()?)
                .context("Invalid calendar date")?;
            if d < today || d >= today + Duration::days(32) {
                continue;
            }
            let at =
                |n: usize| NaiveTime::parse_from_str(&cells[n], "%H:%M").map(|v| d.and_time(v));
            let stamp = if mode == "adhan" {
                if cells[1].split_whitespace().nth(1) == Some("Ramazan") {
                    at(2)?
                } else {
                    at(3)? - Duration::hours(1)
                }
            } else {
                at(idx)?
            };
            ensure!(
                times.insert(d, stamp).is_none_or(|v| v == stamp),
                "Conflicting calendar entries"
            );
        }
    }
    ensure!(
        times.contains_key(&(today + Duration::days(1))),
        "Tomorrow is missing from the district calendar"
    );
    let zone = FixedOffset::east_opt(10800).unwrap();
    Ok(times
        .values()
        .map(|v| {
            zone.from_local_datetime(v)
                .unwrap()
                .with_timezone(&Local)
                .naive_local()
        })
        .collect())
}
pub fn starts(mode: &str, place: &str) -> Result<Vec<NaiveDateTime>> {
    let today = Local::now().date_naive();
    if solar(mode) {
        let (lat, lon) = coordinates(place)?;
        let mut dates: BTreeMap<_, _> = (-2..34)
            .filter_map(|i| {
                let d = today + Duration::days(i);
                solar_at(d, lat, lon, mode == "sunrise")
                    .filter(|v| v.date() >= today && v.date() < today + Duration::days(32))
                    .map(|v| (v.date(), v))
            })
            .collect();
        if mode == "sunset" {
            let url = format!(
                "https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&daily=sunset&timezone=GMT&forecast_days=7"
            );
            if let Ok(body) = download(&url)
                && let Ok(data) = serde_json::from_str::<serde_json::Value>(&body)
                && let Some(values) = data["daily"]["sunset"].as_array()
            {
                for text in values.iter().filter_map(|v| v.as_str()) {
                    if let Ok(v) = NaiveDateTime::parse_from_str(text, "%Y-%m-%dT%H:%M") {
                        let local = DateTime::<Utc>::from_naive_utc_and_offset(v, Utc)
                            .with_timezone(&Local)
                            .naive_local();
                        if let Some(slot) = dates.get_mut(&local.date()) {
                            *slot = local
                        }
                    }
                }
            }
        }
        return Ok(dates.into_values().collect());
    }
    if place.starts_with("aladhan:") {
        return crate::world_prayer::starts(mode, place);
    }
    let id = district_id(place)?;
    let today = Utc::now()
        .with_timezone(&FixedOffset::east_opt(10800).unwrap())
        .date_naive();
    let cache = crate::data_dir()?.join(format!("calendar-{id}.html"));
    if let Ok(page) = download(place)
        && let Ok(times) = prayer_rows(&page, place, mode, today)
    {
        crate::atomic_write(&cache, page.as_bytes())?;
        return Ok(times);
    }
    prayer_rows(
        &fs::read_to_string(cache)
            .context("A first calendar download requires an internet connection")?,
        place,
        mode,
        today,
    )
}

#[cfg(test)]
mod tests;
