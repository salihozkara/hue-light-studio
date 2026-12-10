use serde::{Deserialize, Serialize};
#[derive(Serialize, Deserialize, Clone, Debug)]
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
