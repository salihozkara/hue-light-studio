#![cfg_attr(windows, windows_subsystem = "windows")]
fn main() {
    if let Err(error) = lumen_engine::run() {
        lumen_engine::report_failure(&error);
        std::process::exit(1)
    }
}
