use crate::{
    Command, Device, apply, calendar, device, locations, plan, radio, routine, routines::execution,
    runtime, snapshot, storage, tasks,
};
use anyhow::{Result, ensure};
use chrono::Local;
use serde::Deserialize;
use serde_json::{Value, json};

#[derive(Deserialize)]
#[serde(untagged)]
enum Control {
    Command(Command),
    Scene { scene: Scene },
}
#[derive(Deserialize)]
struct Scene {
    brightness: u8,
    kelvin: u16,
    color: [u8; 3],
    effect: u8,
}
impl Scene {
    fn commands(self) -> Result<[Command; 2]> {
        ensure!(
            (1..=100).contains(&self.brightness),
            "Invalid scene brightness"
        );
        let mode = if self.effect != 0 {
            Command::Effect(self.effect, None)
        } else if self.kelvin != 0 {
            Command::Kelvin(self.kelvin)
        } else {
            Command::Color(self.color)
        };
        mode.packet()?;
        Ok([Command::Level(self.brightness), mode])
    }
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "camelCase", rename_all_fields = "camelCase")]
enum Request {
    Device,
    Scan,
    Select {
        device: Device,
    },
    Pair {
        device: Device,
    },
    Status,
    Control {
        device_id: String,
        command: Control,
    },
    Routines,
    Locations {
        query: String,
    },
    Districts {
        query: String,
    },
    Save {
        routine: routine::Routine,
    },
    Preview {
        routine: routine::Routine,
        original: Option<Box<routine::Routine>>,
        peers: Option<Vec<plan::Peer>>,
    },
    RoutineAction {
        action: String,
        id: String,
        expected: Option<String>,
    },
}
fn connect(d: Device, pair: bool) -> Result<Value> {
    let rt = runtime()?;
    let state = if pair {
        rt.block_on(radio::pair(&d))?
    } else {
        rt.block_on(radio::apply(&d, Command::Read))?
    };
    storage::select(&d)?;
    Ok(snapshot(&state))
}
pub fn request(value: Value) -> Result<Value> {
    let result = match serde_json::from_value::<Request>(value)? {
        Request::Device => serde_json::to_value(storage::selected()?)?,
        Request::Scan => serde_json::to_value(runtime()?.block_on(radio::scan())?)?,
        Request::Select { device } => connect(device, false)?,
        Request::Pair { device } => connect(device, true)?,
        Request::Status => snapshot(&apply(Command::Read)?),
        Request::Control { device_id, command } => {
            let d = device()?;
            ensure!(device_id == d.id, "Selected light changed");
            let rt = runtime()?;
            let result = match command {
                Control::Command(c) => rt.block_on(radio::apply(&d, c))?,
                Control::Scene { scene } => rt.block_on(radio::batch(&d, &scene.commands()?))?,
            };
            snapshot(&result)
        }
        Request::Routines => {
            let mut rows = tasks::list()?;
            let mut values = Vec::with_capacity(rows.len());
            for row in &mut rows {
                locations::identify(&mut row.rule);
                let mut value = serde_json::to_value(&*row)?;
                value["lastAttempt"] = json!(execution::latest(&row.rule.id));
                values.push(value);
            }
            Value::Array(values)
        }
        Request::Preview {
            mut routine,
            original,
            peers,
        } => {
            if let Some(old) = original {
                routine.skip = routine.keep_skip(&old, Local::now().naive_local());
            }
            serde_json::to_value(plan::preview(&routine, peers.as_deref().unwrap_or(&[]))?)?
        }
        Request::Locations { query } => serde_json::to_value(locations::search(&query))?,
        Request::Save { routine } => {
            tasks::save(&routine)?;
            Value::Null
        }
        Request::RoutineAction {
            action,
            id,
            expected,
        } => {
            tasks::action(&action, &id, expected.as_deref())?;
            Value::Null
        }
        Request::Districts { query } => {
            let q = calendar::normalize(&query);
            json!(
                calendar::DISTRICTS
                    .iter()
                    .filter(
                        |d| calendar::normalize(&format!("{} {}", d.name, d.province)).contains(&q)
                    )
                    .take(24)
                    .map(|d| json!({"id":d.id,"label":format!("{} / {}",d.province,d.name)}))
                    .collect::<Vec<_>>()
            )
        }
    };
    Ok(result)
}
