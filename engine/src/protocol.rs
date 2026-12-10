use anyhow::{Result, bail, ensure};
use std::collections::BTreeMap;

pub const EFFECTS: &[&str] = &[
    "Steady",
    "Candle",
    "Fireplace",
    "Prism",
    "Effect 4",
    "Effect 5",
    "Effect 6",
    "Effect 7",
    "Effect 8",
    "Sunrise",
    "Sparkle",
    "Opal",
    "Glisten",
    "Sunset",
    "Underwater",
    "Cosmos",
    "Sunbeam",
    "Enchant",
];
#[derive(Clone, Debug, serde::Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Command {
    Read,
    Power(bool),
    Level(u8),
    Kelvin(u16),
    Color([u8; 3]),
    Effect(u8, Option<u8>),
    Wake(u16),
    Fade(u8, u16),
    Sleep(u16),
}
#[derive(Clone, Debug)]
pub struct State {
    pub on: bool,
    pub raw: u8,
    pub mired: Option<u16>,
    pub xy: Option<[u16; 2]>,
    pub effect: u8,
    pub speed: Option<u8>,
}
impl State {
    pub fn tint(&self) -> Option<[u8; 3]> {
        if let Some(m) = self.mired {
            return Some(if m >= 333 {
                [255, 197, 137]
            } else if m >= 220 {
                [255, 237, 200]
            } else {
                [219, 233, 255]
            });
        }
        let [x, y] = self.xy?;
        if y == 0 {
            return None;
        }
        let x1 = f64::from(x) / f64::from(y);
        let z = (65535. - f64::from(x) - f64::from(y)) / f64::from(y);
        let rgb = [
            3.24045 * x1 - 1.53714 - 0.49853 * z,
            -0.96927 * x1 + 1.87601 + 0.04156 * z,
            0.05564 * x1 - 0.20403 + 1.05723 * z,
        ];
        let max = rgb.iter().copied().fold(1., f64::max);
        Some(rgb.map(|c| {
            let v = c.max(0.) / max;
            (255.
                * if v <= 0.0031308 {
                    12.92 * v
                } else {
                    1.055 * v.powf(1. / 2.4) - 0.055
                })
            .round() as u8
        }))
    }
    pub fn percent(&self) -> u8 {
        ((u16::from(self.raw) * 100 + 127) / 254) as u8
    }
    pub fn parse(mut data: &[u8]) -> Result<Self> {
        let mut fields = BTreeMap::new();
        while !data.is_empty() {
            ensure!(
                data.len() >= 2 && data.len() >= 2 + data[1] as usize,
                "Incomplete light response"
            );
            let n = data[1] as usize;
            ensure!(
                fields.insert(data[0], &data[2..2 + n]).is_none(),
                "Duplicate light field"
            );
            data = &data[n + 2..];
        }
        let on = match fields.get(&1).copied() {
            Some([0]) => false,
            Some([1]) => true,
            _ => bail!("Invalid power field"),
        };
        let raw = match fields.get(&2).copied() {
            Some([n]) if *n <= 254 => *n,
            _ => bail!("Invalid brightness field"),
        };
        let mired = match fields.get(&3).copied() {
            Some([a, b]) => Some(u16::from_le_bytes([*a, *b])).filter(|n| *n > 0 && *n != 65535),
            None => None,
            _ => bail!("Invalid white temperature"),
        };
        let xy = match fields.get(&4).copied() {
            Some([a, b, c, d]) => {
                Some([u16::from_le_bytes([*a, *b]), u16::from_le_bytes([*c, *d])])
            }
            None => None,
            _ => bail!("Invalid colour field"),
        };
        let byte = |k| -> Result<Option<u8>> {
            match fields.get(&k).copied() {
                Some([v]) => Ok(Some(*v)),
                None => Ok(None),
                _ => bail!("Invalid light field"),
            }
        };
        Ok(Self {
            on,
            raw,
            mired,
            xy,
            effect: byte(6)?.unwrap_or(0),
            speed: byte(8)?,
        })
    }
}
pub fn level(n: u8) -> u8 {
    ((u16::from(n) * 254 + 50) / 100) as u8
}
fn xy(rgb: [u8; 3]) -> Result<[u16; 2]> {
    ensure!(rgb != [0, 0, 0], "Use power off for black");
    let [r, g, b] = rgb.map(|v| {
        let v = f64::from(v) / 255.;
        if v <= 0.04045 {
            v / 12.92
        } else {
            ((v + 0.055) / 1.055).powf(2.4)
        }
    });
    let x = 0.4124564 * r + 0.3575761 * g + 0.1804375 * b;
    let y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b;
    let z = 0.0193339 * r + 0.1191920 * g + 0.9503041 * b;
    Ok([x, y].map(|v| (v * 65535. / (x + y + z)).round() as u16))
}
pub fn wake_start() -> Vec<u8> {
    vec![1, 1, 1, 2, 1, 3, 3, 2, 244, 1, 5, 2, 0, 0]
}
impl Command {
    pub fn packet(&self) -> Result<Vec<u8>> {
        let mut data = Vec::new();
        let mut field = |tag: u8, value: &[u8]| {
            data.extend([tag, value.len() as u8]);
            data.extend(value)
        };
        match *self {
            Self::Read => bail!("Read has no write payload"),
            Self::Power(on) => field(1, &[on as u8]),
            Self::Level(n) => {
                ensure!(n <= 100, "Brightness must be 0–100 percent");
                field(1, &[(n > 0) as u8]);
                if n > 0 {
                    field(2, &[level(n)])
                }
            }
            Self::Kelvin(k) => {
                ensure!(
                    (2000..=6500).contains(&k),
                    "Temperature must be 2000–6500 K"
                );
                field(
                    3,
                    &((1_000_000f64 / f64::from(k)).round() as u16).to_le_bytes(),
                )
            }
            Self::Color(rgb) => field(4, &xy(rgb)?.map(u16::to_le_bytes).concat()),
            Self::Effect(id, speed) => {
                ensure!((id as usize) < EFFECTS.len(), "Unknown effect");
                field(6, &[id]);
                if let Some(n) = speed {
                    ensure!(id != 0 && n <= 100, "Invalid effect speed");
                    field(8, &[level(n)])
                }
                return Ok(data);
            }
            Self::Wake(s) | Self::Sleep(s) | Self::Fade(_, s) => {
                ensure!(
                    (1..=3600).contains(&s),
                    "Transition must last 1–3600 seconds"
                );
                match *self {
                    Self::Sleep(_) => field(1, &[0]),
                    Self::Fade(n, _) => {
                        ensure!((1..=100).contains(&n), "Invalid brightness");
                        field(2, &[level(n)])
                    }
                    _ => field(2, &[254]),
                }
                field(5, &(s * 10).to_le_bytes());
                return Ok(data);
            }
        }
        field(5, &[0, 0]);
        Ok(data)
    }
    pub fn matches(&self, s: &State, prev: Option<&State>) -> bool {
        match *self {
            Self::Read => true,
            Self::Power(on) => s.on == on,
            Self::Level(0) => !s.on,
            Self::Level(n) => {
                s.on && (s.raw == level(n)
                    || (s.raw.abs_diff(level(n)) <= 1 && prev.is_some_and(|p| p.raw == s.raw)))
            }
            Self::Color(rgb) => {
                s.effect == 0
                    && xy(rgb).ok().zip(s.xy).is_some_and(|(a, b)| {
                        a[0].abs_diff(b[0]) <= 265 && a[1].abs_diff(b[1]) <= 265
                    })
            }
            Self::Kelvin(k) => {
                s.effect == 0
                    && s.mired.is_some_and(|m| {
                        m.abs_diff((1_000_000f64 / f64::from(k)).round() as u16) <= 1
                    })
            }
            Self::Effect(id, speed) => {
                s.effect == id
                    && speed.is_none_or(|n| s.speed.is_some_and(|v| v.abs_diff(level(n)) <= 1))
            }
            Self::Sleep(_) | Self::Fade(_, _) | Self::Wake(_) => true, // Write acknowledgment confirms start; the lamp runs the transition.
        }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn brightness_roundtrip() {
        assert_eq!(
            Command::Level(50).packet().unwrap(),
            [1, 1, 1, 2, 1, 127, 5, 2, 0, 0]
        );
        assert!(Command::Level(0).matches(&State::parse(&[1, 1, 0, 2, 1, 127]).unwrap(), None))
    }
    #[test]
    fn invalid_frames() {
        for data in [
            &[1, 3, 1][..],
            &[1, 1, 1, 1, 1, 0, 2, 1, 0],
            &[1, 1, 3, 2, 1, 0],
        ] {
            assert!(State::parse(data).is_err())
        }
    }
    #[test]
    fn transitions() {
        assert_eq!(
            Command::Wake(1200).packet().unwrap(),
            [2, 1, 254, 5, 2, 224, 46]
        );
        assert!(Command::Fade(0, 10).packet().is_err());
        assert!(Command::Color([0; 3]).packet().is_err())
    }
}
