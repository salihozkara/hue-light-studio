#![cfg_attr(windows, windows_subsystem = "windows")]
mod calendar;
mod locations;
mod plan;
mod protocol;
mod radio;
mod routine;
#[cfg(windows)]
#[path = "windows_tasks.rs"]
mod routines;
#[cfg(not(windows))]
#[path = "portable_tasks.rs"]
mod routines;
#[cfg(windows)]
mod windows_ble;
mod world_prayer;
use anyhow::{Context, Result, bail, ensure};
use protocol::{Command, State};
use radio::Device;
use serde_json::{Value, json};
use std::{
    fs,
    io::{Read, Write},
    path::{Path, PathBuf},
};

fn data_dir() -> Result<PathBuf> {
    #[cfg(windows)]
    let standard = std::env::var_os("LOCALAPPDATA").map(|p| PathBuf::from(p).join("HueGo"));
    #[cfg(not(windows))]
    let standard = directories::ProjectDirs::from("io", "Light Studio", "Hue Light Studio")
        .map(|d| d.data_local_dir().to_owned());
    let dir = std::env::var_os("HUE_GO_DATA_DIR")
        .map(PathBuf::from)
        .or(standard)
        .context("User data directory unavailable")?;
    fs::create_dir_all(&dir)?;
    Ok(dir)
}
fn atomic_write(path: &Path, bytes: &[u8]) -> Result<()> {
    let mut f = tempfile::NamedTempFile::new_in(path.parent().context("Invalid file path")?)?;
    f.write_all(bytes)?;
    f.as_file().sync_all()?;
    f.persist(path)?;
    Ok(())
}
fn log(message: &str) {
    if let Ok(dir) = data_dir()
        && let Ok(mut out) = fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(dir.join("studio.log"))
    {
        let _ = writeln!(out, "{} {message}", chrono::Local::now().format("%F %T"));
    }
}
fn device() -> Result<Device> {
    let dir = data_dir()?;
    #[cfg(windows)]
    {
        let id = windows_ble::address_text(windows_ble::address(
            &fs::read_to_string(dir.join("device.txt")).context("Choose a light in Devices")?,
        )?);
        let name = fs::read(dir.join("desktop-device.json"))
            .ok()
            .and_then(|v| serde_json::from_slice::<(u64, String)>(&v).ok())
            .filter(|(a, _)| windows_ble::address_text(*a) == id)
            .map_or_else(|| "Hue Go".into(), |v| v.1);
        Ok(Device { id, name })
    }
    #[cfg(not(windows))]
    {
        Ok(serde_json::from_slice(
            &fs::read(dir.join("device.json")).context("Choose a light in Devices")?,
        )?)
    }
}
fn select(d: &Device) -> Result<()> {
    ensure!(
        !d.name.trim().is_empty() && d.name.len() <= 256,
        "Invalid device name"
    );
    let dir = data_dir()?;
    #[cfg(windows)]
    {
        let a = windows_ble::address(&d.id)?;
        atomic_write(
            &dir.join("desktop-device.json"),
            &serde_json::to_vec(&(a, &d.name))?,
        )?;
        atomic_write(
            &dir.join("device.txt"),
            windows_ble::address_text(a).as_bytes(),
        )
    }
    #[cfg(not(windows))]
    {
        atomic_write(&dir.join("device.json"), &serde_json::to_vec(d)?)
    }
}
fn runtime() -> Result<tokio::runtime::Runtime> {
    Ok(tokio::runtime::Builder::new_multi_thread()
        .worker_threads(2)
        .enable_all()
        .build()?)
}
fn apply(c: Command) -> Result<State> {
    runtime()?.block_on(radio::apply(&device()?, c))
}
fn snapshot(s: &State) -> Value {
    json!({"on":s.on,"brightness":s.percent(),"kelvin":s.mired.map(|m|1_000_000/u32::from(m)),"tint":s.tint(),"effect":s.effect,"speed":s.speed.map(|v|(u16::from(v)*100+127)/254)})
}
fn start_light(light: &str, value: u8) -> Result<State> {
    match light {
        "last" => apply(Command::Power(true)),
        "brightness" => apply(Command::Level(value)),
        "fade-minutes" => apply(Command::Wake(u16::from(value) * 60)),
        "effect" => {
            apply(Command::Power(true))?;
            apply(Command::Effect(value, None))
        }
        _ => bail!("Unknown light action"),
    }
}
fn rpc(v: Value) -> Result<Value> {
    let text = |key: &str| v[key].as_str().context("Missing text argument");
    let result = match text("op")? {
        "device" => serde_json::to_value(device().ok())?,
        "scan" => serde_json::to_value(runtime()?.block_on(radio::scan())?)?,
        "select" | "pair" => {
            let d: Device = serde_json::from_value(v["device"].clone())?;
            let rt = runtime()?;
            if v["op"] == "pair" {
                rt.block_on(radio::pair(&d))?;
            }
            let s = rt.block_on(radio::apply(&d, Command::Read))?;
            select(&d)?;
            snapshot(&s)
        }
        "status" => snapshot(&apply(Command::Read)?),
        "control" => {
            let d = device()?;
            ensure!(text("deviceId")? == d.id, "Selected light changed");
            snapshot(&runtime()?.block_on(radio::apply(
                &d,
                serde_json::from_value(v["command"].clone())?,
            ))?)
        }
        "routines" => {
            let mut rows = routines::list()?;
            for row in &mut rows {
                locations::identify(row);
            }
            serde_json::to_value(rows)?
        }
        "locations" => serde_json::to_value(locations::search(text("query")?))?,
        "save" => {
            routines::save(&serde_json::from_value(v["routine"].clone())?)?;
            Value::Null
        }
        "routineAction" => {
            routines::action(text("action")?, text("id")?, v["expected"].as_str())?;
            Value::Null
        }
        "districts" => {
            let q = calendar::normalize(text("query")?);
            let rows: Vec<_> = calendar::DISTRICTS
                .iter()
                .filter(|d| calendar::normalize(&format!("{} {}", d.name, d.province)).contains(&q))
                .take(24)
                .map(|d| json!({"id":d.id,"label":format!("{} / {}",d.province,d.name)}))
                .collect();
            json!(rows)
        }
        _ => bail!("Unknown operation"),
    };
    Ok(result)
}
fn input() -> Result<Value> {
    let mut s = String::new();
    std::io::stdin().take(100_001).read_to_string(&mut s)?;
    ensure!(s.len() <= 100_000, "Request too large");
    Ok(serde_json::from_str(s.trim_start_matches('\u{feff}'))?)
}
fn run() -> Result<()> {
    let a: Vec<_> = std::env::args().skip(1).collect();
    let v = match a.iter().map(String::as_str).collect::<Vec<_>>().as_slice() {
        ["--rpc"] => rpc(input()?)?,
        ["--plan"] => serde_json::to_value(plan::run(&serde_json::from_value(input()?)?)?)?,
        ["--routines"] => serde_json::to_value(routines::list()?)?,
        ["--status"] => snapshot(&apply(Command::Read)?),
        ["--off"] => snapshot(&apply(Command::Power(false))?),
        ["--wake"] => snapshot(&start_light("last", 0)?),
        ["--wake", opt, n] => snapshot(&start_light(
            opt.strip_prefix("--").context("Invalid light action")?,
            n.parse()?,
        )?),
        ["--refresh"] => {
            routines::action("RefreshPrayer", "morning", None)?;
            Value::Null
        }
        ["--refresh", "--routine-id", id] => {
            routines::action("RefreshPrayer", id, None)?;
            Value::Null
        }
        #[cfg(not(windows))]
        ["--tick"] => {
            routines::tick()?;
            Value::Null
        }
        _ => bail!("Unknown engine command"),
    };
    println!("{v}");
    Ok(())
}
fn main() {
    if let Err(e) = run() {
        log(&format!("{e:#}"));
        eprintln!("{e:#}");
        std::process::exit(1)
    }
}
