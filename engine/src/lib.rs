mod calendar;
mod ipc;
mod lighting;
mod platform;
mod routines;
mod storage;

use anyhow::{Context, Result, bail, ensure};
use calendar::{locations, world_prayer};
use lighting::{protocol, radio};
use platform::tasks;
use protocol::{Command, State};
use radio::Device;
use routines::{model as routine, plan};
use serde_json::{Value, json};
use std::io::Read;
use storage::{atomic_write, data_dir, device, log};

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
    start_on(&device()?, light, value)
}
fn start_on(d: &Device, light: &str, value: u8) -> Result<State> {
    use routine::LightAction::*;
    let commands = match routine::LightAction::parse(light, value)? {
        Last => vec![Command::Power(true)],
        Brightness(n) => vec![Command::Level(n)],
        Fade(n) => vec![Command::Wake(u16::from(n) * 60)],
        Effect(n) => vec![Command::Power(true), Command::Effect(n, None)],
    };
    runtime()?.block_on(radio::batch(d, &commands))
}
fn input() -> Result<Value> {
    let mut s = String::new();
    std::io::stdin().take(100_001).read_to_string(&mut s)?;
    ensure!(s.len() <= 100_000, "Request too large");
    Ok(serde_json::from_str(s.trim_start_matches('\u{feff}'))?)
}
pub fn run() -> Result<()> {
    let a: Vec<_> = std::env::args().skip(1).collect();
    let v = match a.iter().map(String::as_str).collect::<Vec<_>>().as_slice() {
        ["--rpc"] => ipc::request(input()?)?,
        ["--plan"] => serde_json::to_value(plan::run(&serde_json::from_value(input()?)?)?)?,
        ["--routines"] => serde_json::to_value(tasks::list()?)?,
        ["--status"] => snapshot(&apply(Command::Read)?),
        ["--off"] => snapshot(&apply(Command::Power(false))?),
        ["--wake"] => snapshot(&start_light("last", 0)?),
        ["--wake", opt, n] => snapshot(&start_light(
            opt.strip_prefix("--").context("Invalid light action")?,
            n.parse()?,
        )?),
        ["--routine-id", id, "--wake"] => snapshot(&routines::execution::open(
            id,
            chrono::Local::now().naive_local(),
            "last",
            0,
        )?),
        ["--routine-id", id, "--wake", opt, n] => snapshot(&routines::execution::open(
            id,
            chrono::Local::now().naive_local(),
            opt.strip_prefix("--").context("Invalid light action")?,
            n.parse()?,
        )?),
        ["--routine-id", id, "--off", policy] => {
            routines::execution::close(id, policy)?;
            Value::Null
        }
        ["--refresh"] => {
            tasks::action("RefreshPrayer", "morning", None)?;
            Value::Null
        }
        ["--refresh", "--routine-id", id] => {
            tasks::action("RefreshPrayer", id, None)?;
            Value::Null
        }
        #[cfg(not(windows))]
        ["--tick"] => {
            tasks::tick()?;
            Value::Null
        }
        _ => bail!("Unknown engine command"),
    };
    println!("{v}");
    Ok(())
}

pub fn report_failure(error: &anyhow::Error) {
    log(&format!("{error:#}"));
    eprintln!("{error:#}");
}
