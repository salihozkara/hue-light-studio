#[cfg(windows)]
pub(crate) mod windows;
#[cfg(windows)]
pub(crate) use windows::tasks;
#[cfg(not(windows))]
pub(crate) mod portable;
#[cfg(not(windows))]
pub(crate) use portable::tasks;

#[cfg(target_os = "macos")]
mod macos;
#[cfg(target_os = "macos")]
use macos::register;
#[cfg(target_os = "linux")]
mod linux;
#[cfg(target_os = "linux")]
use linux::register;
