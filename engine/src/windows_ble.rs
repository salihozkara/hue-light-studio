use crate::protocol::{self, Command, State};
use anyhow::{Context, Result, anyhow, bail, ensure};
use std::{
    collections::BTreeMap,
    sync::{Arc, Mutex},
    time::{Duration, Instant},
};
use windows::{
    Devices::{
        Bluetooth::{
            Advertisement::*, BluetoothCacheMode, BluetoothLEDevice, GenericAttributeProfile::*,
        },
        Enumeration::DevicePairingResultStatus,
    },
    Foundation::TypedEventHandler,
    Storage::Streams::{DataReader, DataWriter},
    Win32::System::WinRT::{RO_INIT_MULTITHREADED, RoInitialize, RoUninitialize},
    core::GUID,
};

const SERVICE: GUID = GUID::from_u128(0x932c32bd_0000_47a2_835a_a8d455b859dd);
const SCENE: GUID = GUID::from_u128(0x932c32bd_0007_47a2_835a_a8d455b859dd);
#[derive(Clone, Debug)]
pub struct Device {
    pub address: u64,
    pub name: String,
}
pub fn address(text: &str) -> Result<u64> {
    let clean = text.trim().replace([':', '-'], "");
    ensure!(
        clean.len() == 12 && clean.bytes().all(|c| c.is_ascii_hexdigit()),
        "Invalid device address"
    );
    Ok(u64::from_str_radix(&clean, 16)?)
}
pub fn address_text(address: u64) -> String {
    format!("{address:012X}")
        .as_bytes()
        .as_chunks::<2>()
        .0
        .iter()
        .map(|p| std::str::from_utf8(p).unwrap())
        .collect::<Vec<_>>()
        .join(":")
}
pub struct RadioLock(windows::Win32::Foundation::HANDLE);
impl RadioLock {
    pub fn acquire() -> Result<Self> {
        use windows::{
            Win32::{
                Foundation::{CloseHandle, WAIT_ABANDONED, WAIT_OBJECT_0},
                System::Threading::{CreateMutexW, WaitForSingleObject},
            },
            core::w,
        };
        let handle = unsafe { CreateMutexW(None, false, w!("Local\\HueGoDesktop.Radio"))? };
        let wait = unsafe { WaitForSingleObject(handle, 12_000) };
        if wait != WAIT_OBJECT_0 && wait != WAIT_ABANDONED {
            unsafe {
                let _ = CloseHandle(handle);
            }
            bail!("Another light command is running");
        }
        Ok(Self(handle))
    }
}
impl Drop for RadioLock {
    fn drop(&mut self) {
        unsafe {
            let _ = windows::Win32::System::Threading::ReleaseMutex(self.0);
            let _ = windows::Win32::Foundation::CloseHandle(self.0);
        }
    }
}
pub struct Apartment;
impl Apartment {
    pub fn enter() -> Result<Self> {
        unsafe { RoInitialize(RO_INIT_MULTITHREADED)? };
        Ok(Self)
    }
}
impl Drop for Apartment {
    fn drop(&mut self) {
        unsafe { RoUninitialize() }
    }
}
macro_rules! operation {
    ($op:expr,$sec:expr) => {{
        let op = $op?;
        match tokio::time::timeout(Duration::from_secs($sec), async { op.clone().await }).await {
            Ok(result) => result?,
            Err(_) => {
                let _ = op.Cancel();
                bail!("Windows Bluetooth operation timed out")
            }
        }
    }};
}
async fn paired_devices() -> Result<BTreeMap<u64, String>> {
    use windows::{
        Devices::Enumeration::DeviceInformation,
        Foundation::IPropertyValue,
        core::{HSTRING, Interface},
    };
    let property = HSTRING::from("System.Devices.Aep.DeviceAddress");
    let props: windows_collections::IIterable<HSTRING> = vec![property.clone()].into();
    let selector = BluetoothLEDevice::GetDeviceSelectorFromPairingState(true)?;
    let collection = operation!(
        DeviceInformation::FindAllAsyncAqsFilterAndAdditionalProperties(&selector, &props),
        3
    );
    let mut names = BTreeMap::new();
    for i in 0..collection.Size()? {
        let info = collection.GetAt(i)?;
        let name = info.Name()?.to_string();
        let value = info
            .Properties()?
            .Lookup(&property)
            .and_then(|p| p.cast::<IPropertyValue>())
            .and_then(|s| s.GetString());
        if !name.trim().is_empty()
            && let Ok(value) = value
            && let Ok(addr) = address(&value.to_string())
        {
            names.insert(addr, name);
        }
    }
    Ok(names)
}
pub async fn scan() -> Result<Vec<Device>> {
    let watcher = BluetoothLEAdvertisementWatcher::new()?;
    watcher.SetScanningMode(BluetoothLEScanningMode::Active)?;
    let names = Arc::new(Mutex::new(BTreeMap::new()));
    let captured = names.clone();
    let handler = watcher.Received(&TypedEventHandler::<
        BluetoothLEAdvertisementWatcher,
        BluetoothLEAdvertisementReceivedEventArgs,
    >::new(move |_, args| {
        if let Some(event) = args.as_ref() {
            let name = event.Advertisement()?.LocalName()?.to_string();
            let address = event.BluetoothAddress()?;
            if !name.trim().is_empty() {
                captured.lock().unwrap().insert(address, name);
            }
        }
        Ok(())
    }))?;
    watcher.Start()?;
    tokio::time::sleep(Duration::from_secs(5)).await;
    let stopped = watcher.Status()?;
    watcher.Stop()?;
    watcher.RemoveReceived(handler)?;
    ensure!(
        stopped != BluetoothLEAdvertisementWatcherStatus::Aborted,
        "Bluetooth discovery stopped. Check system Bluetooth settings"
    );
    if let Ok(paired) = paired_devices().await {
        names.lock().unwrap().extend(paired);
    }
    let mut devices: Vec<_> = names
        .lock()
        .unwrap()
        .iter()
        .map(|(a, n)| Device {
            address: *a,
            name: n.clone(),
        })
        .collect();
    devices.sort_by_key(|d| {
        (
            !d.name.to_lowercase().contains("hue"),
            d.name.to_lowercase(),
        )
    });
    Ok(devices)
}
struct DeviceHandle(BluetoothLEDevice);
impl Drop for DeviceHandle {
    fn drop(&mut self) {
        let _ = self.0.Close();
    }
}
struct ServiceHandle(GattDeviceService);
impl Drop for ServiceHandle {
    fn drop(&mut self) {
        let _ = self.0.Close();
    }
}
pub async fn pair(address: u64) -> Result<()> {
    let dev = DeviceHandle(operation!(
        BluetoothLEDevice::FromBluetoothAddressAsync(address),
        12
    ));
    let pairing = dev.0.DeviceInformation()?.Pairing()?;
    if !pairing.IsPaired()? {
        let status = operation!(pairing.PairAsync(), 60).Status()?;
        ensure!(
            status == DevicePairingResultStatus::Paired
                || status == DevicePairingResultStatus::AlreadyPaired,
            "Pairing failed ({status:?}). Enable discovery in the Hue app"
        );
    }
    Ok(())
}
fn status(s: GattCommunicationStatus, code: Option<u8>) -> Result<()> {
    if s == GattCommunicationStatus::Success {
        return Ok(());
    }
    if code.is_some_and(|c| matches!(c, 5 | 8 | 15)) || s == GattCommunicationStatus::AccessDenied {
        bail!("Bluetooth access denied. Pair the light with Windows ({s:?}, {code:?})")
    }
    bail!("GATT connection error ({s:?}, {code:?})")
}
struct Session {
    scene: GattCharacteristic,
    _service: ServiceHandle,
    _device: DeviceHandle,
}
impl Session {
    async fn open(address: u64, mode: BluetoothCacheMode) -> Result<Self> {
        let device = DeviceHandle(operation!(
            BluetoothLEDevice::FromBluetoothAddressAsync(address),
            8
        ));
        let list = operation!(
            device
                .0
                .GetGattServicesForUuidWithCacheModeAsync(SERVICE, mode),
            8
        );
        status(
            list.Status()?,
            list.ProtocolError().and_then(|x| x.Value()).ok(),
        )?;
        let service = ServiceHandle(
            list.Services()?
                .GetAt(0)
                .context("Hue light service unavailable")?,
        );
        let chars = operation!(service.0.GetCharacteristicsForUuidAsync(SCENE), 6);
        status(
            chars.Status()?,
            chars.ProtocolError().and_then(|x| x.Value()).ok(),
        )?;
        let scene = chars
            .Characteristics()?
            .GetAt(0)
            .context("Hue control characteristic unavailable")?;
        Ok(Self {
            scene,
            _service: service,
            _device: device,
        })
    }
    async fn read(&self) -> Result<State> {
        let res = operation!(
            self.scene
                .ReadValueWithCacheModeAsync(BluetoothCacheMode::Uncached),
            6
        );
        status(
            res.Status()?,
            res.ProtocolError().and_then(|x| x.Value()).ok(),
        )?;
        let reader = DataReader::FromBuffer(&res.Value()?)?;
        let len = reader.UnconsumedBufferLength()?;
        ensure!(len <= 512, "Invalid GATT packet length");
        let mut bytes = vec![0; len as usize];
        reader.ReadBytes(&mut bytes)?;
        State::parse(&bytes)
    }
    async fn write(&self, data: &[u8]) -> Result<()> {
        let writer = DataWriter::new()?;
        writer.WriteBytes(data)?;
        let res = operation!(
            self.scene.WriteValueWithResultAndOptionAsync(
                &writer.DetachBuffer()?,
                GattWriteOption::WriteWithResponse
            ),
            6
        );
        status(
            res.Status()?,
            res.ProtocolError().and_then(|x| x.Value()).ok(),
        )
    }
}
pub async fn execute(address: u64, command: Command) -> Result<State> {
    let now = Instant::now();
    let session = match Session::open(address, BluetoothCacheMode::Cached).await {
        Ok(s) => s,
        Err(first) => {
            crate::log(&format!("BLE connection {:.2?}: {first:#}", now.elapsed()));
            Session::open(address, BluetoothCacheMode::Uncached).await?
        }
    };
    if matches!(command, Command::Read) {
        return session.read().await;
    }
    let packet = command.packet()?;
    if matches!(command, Command::Wake(_)) {
        session.write(&protocol::wake_start()).await?;
        let start = session.read().await?;
        ensure!(
            start.on && start.raw.abs_diff(3) <= 1,
            "Wake start was not confirmed"
        );
    } else if matches!(command, Command::Fade(_, _) | Command::Sleep(_)) {
        ensure!(
            session.read().await?.on,
            "Turn on the light before the transition"
        );
    }
    session
        .write(&packet)
        .await
        .context("Unconfirmed write. Read the current state")?;
    let mut previous = None;
    for attempt in 0..5 {
        let state = session.read().await?;
        if command.matches(&state, previous.as_ref()) {
            return Ok(state);
        }
        previous = Some(state);
        if attempt < 4 {
            tokio::time::sleep(Duration::from_millis(160)).await
        }
    }
    Err(anyhow!("The light did not confirm the requested value"))
}
