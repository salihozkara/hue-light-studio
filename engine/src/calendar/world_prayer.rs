use crate::{calendar, locations};
use anyhow::{Context, Result, bail, ensure};
use chrono::{DateTime, Datelike, Days, Local, Months, NaiveDate, NaiveDateTime, Utc};
use serde::Deserialize;
use std::{collections::BTreeMap, fs};

// Store the provider, city, calculation method and Asr school together with the routine.
pub struct Reference<'a> {
    pub id: &'a str,
    method: u8,
    school: u8,
}
impl<'a> Reference<'a> {
    pub fn parse(place: &'a str) -> Result<Self> {
        let mut fields = place.split(':');
        ensure!(
            fields.next() == Some("aladhan"),
            "Invalid calendar provider"
        );
        let id = fields.next().context("Missing city")?;
        locations::world_coords(id)?;
        let method: u8 = fields
            .next()
            .context("Missing calculation method")?
            .parse()?;
        let school: u8 = fields.next().context("Missing Asr school")?.parse()?;
        ensure!(
            matches!(method, 1 | 2 | 3 | 5) && school <= 1 && fields.next().is_none(),
            "Invalid prayer calculation settings"
        );
        Ok(Self { id, method, school })
    }
}
#[derive(Deserialize)]
struct Response {
    code: u16,
    data: Vec<Day>,
}
#[derive(Deserialize)]
struct Day {
    timings: BTreeMap<String, String>,
    date: Dates,
    meta: Meta,
}
#[derive(Deserialize)]
struct Dates {
    gregorian: Date,
}
#[derive(Deserialize)]
struct Date {
    date: String,
}
#[derive(Deserialize)]
struct Meta {
    latitude: f64,
    longitude: f64,
    method: Method,
    school: String,
}
#[derive(Deserialize)]
struct Method {
    id: u8,
}

fn parse_month(
    body: &str,
    month: NaiveDate,
    reference: &Reference,
    field: &str,
    coords: (f64, f64),
) -> Result<Vec<NaiveDateTime>> {
    let response: Response = serde_json::from_str(body)?;
    let next = month
        .checked_add_months(Months::new(1))
        .context("Invalid month")?;
    ensure!(
        response.code == 200 && response.data.len() as i64 == (next - month).num_days(),
        "Incomplete prayer calendar"
    );
    response
        .data
        .into_iter()
        .enumerate()
        .map(|(i, row)| {
            let date = NaiveDate::parse_from_str(&row.date.gregorian.date, "%d-%m-%Y")?;
            ensure!(
                date == month + Days::new(i as u64)
                    && (row.meta.latitude - coords.0).abs() < 0.001
                    && (row.meta.longitude - coords.1).abs() < 0.001
                    && row.meta.method.id == reference.method
                    && row.meta.school
                        == if reference.school == 0 {
                            "STANDARD"
                        } else {
                            "HANAFI"
                        },
                "Calendar location, date or calculation settings do not match"
            );
            let stamp = DateTime::parse_from_rfc3339(
                row.timings.get(field).context("Prayer time unavailable")?,
            )?;
            ensure!(
                stamp.date_naive() == date
                    || (field == "Isha" && stamp.date_naive() == date.succ_opt().unwrap()),
                "Unexpected prayer date"
            );
            Ok(stamp.with_timezone(&Local).naive_local())
        })
        .collect()
}
pub fn starts(mode: &str, place: &str) -> Result<Vec<NaiveDateTime>> {
    let r = Reference::parse(place)?;
    let coords = calendar::coordinates(locations::world_coords(r.id)?)?;
    let field = match mode {
        "adhan" => "Fajr",
        "imsak" => "Imsak",
        "sun" => "Sunrise",
        "dhuhr" => "Dhuhr",
        "asr" => "Asr",
        "maghrib" => "Maghrib",
        "isha" => "Isha",
        _ => bail!("Unknown prayer time"),
    };
    // Include a neighbouring UTC day so cities across the date line retain today's openings.
    let today = Utc::now().date_naive();
    let first = (today - Days::new(1)).with_day(1).unwrap();
    let last = (today + Days::new(30)).with_day(1).unwrap();
    let dir = crate::data_dir()?;
    let mut dates = Vec::new();
    let mut month = first;
    while month <= last {
        let cache = dir.join(format!(
            "prayer-{}-{}-{}-{}.json",
            r.id,
            r.method,
            r.school,
            month.format("%Y-%m")
        ));
        let read = |s: &str| parse_month(s, month, &r, field, coords);
        let parsed = fs::read_to_string(&cache).ok().and_then(|s| read(&s).ok());
        match parsed {
            Some(stamps) => dates.extend(stamps),
            None => {
                let url = format!(
                    "https://api.aladhan.com/v1/calendar/{}/{}?latitude={}&longitude={}&method={}&school={}&iso8601=true",
                    month.year(),
                    month.month(),
                    coords.0,
                    coords.1,
                    r.method,
                    r.school
                );
                let result = calendar::download(&url).and_then(|body| {
                    let stamps = read(&body)?;
                    crate::atomic_write(&cache, body.as_bytes())?;
                    Ok(stamps)
                });
                match result {
                    Ok(stamps) => dates.extend(stamps),
                    Err(e) if month == today.with_day(1).unwrap() => {
                        return Err(e.context("Cannot load the monthly prayer calendar"));
                    }
                    Err(e) => crate::log(&format!("Adjacent calendar month unavailable: {e}")),
                }
            }
        }
        month = month
            .checked_add_months(Months::new(1))
            .context("Invalid month")?;
    }
    let local_today = Local::now().date_naive();
    dates.retain(|stamp| stamp.date() >= local_today && stamp.date() < local_today + Days::new(32));
    Ok(dates)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    #[test]
    fn calendar_uses_the_published_offset_and_rejects_wrong_settings() {
        let month = NaiveDate::from_ymd_opt(2025, 2, 1).unwrap();
        let reference = Reference::parse("aladhan:1850147:2:1").unwrap();
        let coords = calendar::coordinates(locations::world_coords(reference.id).unwrap()).unwrap();
        let rows:Vec<_>=(0..28).map(|i|{
            let date=month+Days::new(i);
            json!({"date":{"gregorian":{"date":date.format("%d-%m-%Y").to_string()}},
                "meta":{"latitude":coords.0,"longitude":coords.1,"method":{"id":2},"school":"HANAFI"},
                "timings":{"Fajr":format!("{date}T05:20:00+09:00")}})
        }).collect();
        let mut response = json!({"code":200,"data":rows});
        let stamps = parse_month(&response.to_string(), month, &reference, "Fajr", coords).unwrap();
        let utc = DateTime::parse_from_rfc3339("2025-01-31T20:20:00Z").unwrap();
        assert_eq!(stamps[0], utc.with_timezone(&Local).naive_local());
        response["data"][0]["meta"]["school"] = json!("STANDARD");
        assert!(parse_month(&response.to_string(), month, &reference, "Fajr", coords).is_err());
        assert!(Reference::parse("aladhan:1850147:999:1").is_err());
    }
}
