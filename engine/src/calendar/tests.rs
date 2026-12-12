use super::*;
#[test]
fn district_search_handles_turkish_characters() {
    assert_eq!(normalize("İÇEL"), "icel");
    assert!(
        DISTRICTS
            .iter()
            .any(|d| d.id == "ankara/cankaya" && d.central)
    );
    assert!(coordinates("NaN,0").is_err());
}
#[test]
fn ramadan_and_other_prayers_follow_calendar_columns() {
    let url = "https://namazvakitleri.diyanet.gov.tr/tr-TR/1234/ornek";
    let page = format!(
        r#"<link rel="canonical" href="{url}"><table><tr><th>Miladi Tarih</th><th>Hicri Tarih</th><th>İmsak</th><th>G&#252;neş</th><th>Yatsı</th></tr>
    <tr><td>18 Şubat 2026 Çarşamba</td><td>30 Şaban 1447</td><td>05:55</td><td>07:19</td><td>19:20</td></tr>
    <tr><td>19 &#x15E;ubat 2026 Perşembe</td><td>1 Ramazan 1447</td><td>05:54</td><td>07:18</td><td>19:21</td></tr></table>"#
    );
    let day = NaiveDate::from_ymd_opt(2026, 2, 18).unwrap();
    let to_utc = |dt: NaiveDateTime| {
        Local
            .from_local_datetime(&dt)
            .unwrap()
            .with_timezone(&Utc)
            .time()
    };
    let adhan = prayer_rows(&page, url, "adhan", day).unwrap();
    assert_eq!(to_utc(adhan[0]), NaiveTime::from_hms_opt(3, 19, 0).unwrap());
    assert_eq!(to_utc(adhan[1]), NaiveTime::from_hms_opt(2, 54, 0).unwrap());
    assert_eq!(
        to_utc(prayer_rows(&page, url, "isha", day).unwrap()[1]),
        NaiveTime::from_hms_opt(16, 21, 0).unwrap()
    );
    assert!(prayer_rows(&page, "https://example.invalid", "adhan", day).is_err());
    assert!(prayer_rows(&page, &url.replace("/ornek", "/yeni-takvim"), "adhan", day).is_ok());
    assert!(prayer_rows(&page, &url.replace("1234", "1235"), "adhan", day).is_err());
}
