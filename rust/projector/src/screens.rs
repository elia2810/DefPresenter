//! Gli schermi collegati.

use std::collections::HashMap;
use std::mem::size_of;

use windows::Win32::Devices::Display::{
    DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME, DISPLAYCONFIG_DEVICE_INFO_HEADER,
    DISPLAYCONFIG_MODE_INFO, DISPLAYCONFIG_PATH_INFO, DISPLAYCONFIG_TARGET_DEVICE_NAME,
    DisplayConfigGetDeviceInfo, GetDisplayConfigBufferSizes, QDC_ONLY_ACTIVE_PATHS,
    QueryDisplayConfig,
};
use windows::Win32::Foundation::{ERROR_SUCCESS, HWND, LPARAM, RECT};
use windows::Win32::Graphics::Gdi::{
    DISPLAY_DEVICEW, EnumDisplayDevicesW, EnumDisplayMonitors, GetMonitorInfoW, HDC, HMONITOR,
    MONITOR_DEFAULTTONULL, MONITORINFO, MONITORINFOEXW, MonitorFromRect,
};
use windows::Win32::System::Threading::GetCurrentProcessId;
use windows::Win32::UI::WindowsAndMessaging::{
    EDD_GET_DEVICE_INTERFACE_NAME, EnumWindows, GetClassNameW, GetWindowPlacement,
    GetWindowThreadProcessId, SetWindowTextW, WINDOWPLACEMENT,
};
use windows::core::{BOOL, HSTRING, PCWSTR};

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Screen {
    /// Il nome dell'interfaccia: resta lo stesso dopo un riavvio, al contrario
    /// di `\\.\DISPLAY2`.
    pub id: String,
    /// Quello del produttore, per esempio "EPSON PJ". Può mancare.
    pub name: String,
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
    /// Qui c'è la finestra della regia.
    pub control: bool,
}

/// Gli schermi collegati, da sinistra a destra.
pub fn list() -> Vec<Screen> {
    let mut found: Vec<(HMONITOR, Screen)> = Vec::new();
    // SAFETY: `add` riceve l'indirizzo di `found`, che vive fino alla fine
    // della chiamata.
    unsafe {
        let _ = EnumDisplayMonitors(None, None, Some(add), LPARAM(&raw mut found as isize));
    }
    let names = names();
    let control = control_monitor();
    let mut screens: Vec<Screen> = found
        .into_iter()
        .map(|(monitor, screen)| Screen {
            name: names.get(&screen.id.to_lowercase()).cloned().unwrap_or_default(),
            control: control == Some(monitor),
            ..screen
        })
        .collect();
    screens.sort_by_key(|s| (s.x, s.y));
    screens
}

unsafe extern "system" fn add(monitor: HMONITOR, _: HDC, _: *mut RECT, out: LPARAM) -> BOOL {
    // SAFETY: è l'indirizzo passato da `list`.
    let found = unsafe { &mut *(out.0 as *mut Vec<(HMONITOR, Screen)>) };
    let mut info = MONITORINFOEXW::default();
    info.monitorInfo.cbSize = size_of::<MONITORINFOEXW>() as u32;
    let mut device =
        DISPLAY_DEVICEW { cb: size_of::<DISPLAY_DEVICEW>() as u32, ..Default::default() };
    // SAFETY: le due strutture dichiarano la propria misura.
    let known = unsafe {
        GetMonitorInfoW(monitor, (&raw mut info).cast::<MONITORINFO>()).as_bool()
            && EnumDisplayDevicesW(
                PCWSTR(info.szDevice.as_ptr()),
                0,
                &raw mut device,
                EDD_GET_DEVICE_INTERFACE_NAME,
            )
            .as_bool()
    };
    if known {
        let area = info.monitorInfo.rcMonitor;
        let screen = Screen {
            id: text(&device.DeviceID),
            x: area.left,
            y: area.top,
            width: area.right - area.left,
            height: area.bottom - area.top,
            ..Default::default()
        };
        found.push((monitor, screen));
    }
    true.into()
}

/// I nomi dei produttori, dato l'id in minuscolo.
fn names() -> HashMap<String, String> {
    let mut names = HashMap::new();
    // SAFETY: le misure dei due elenchi vengono da Windows, che le aggiorna con
    // quanti elementi ha scritto davvero.
    unsafe {
        let (mut path_count, mut mode_count) = (0, 0);
        if GetDisplayConfigBufferSizes(
            QDC_ONLY_ACTIVE_PATHS,
            &raw mut path_count,
            &raw mut mode_count,
        ) != ERROR_SUCCESS
        {
            return names;
        }
        let mut paths = vec![DISPLAYCONFIG_PATH_INFO::default(); path_count as usize];
        let mut modes = vec![DISPLAYCONFIG_MODE_INFO::default(); mode_count as usize];
        if QueryDisplayConfig(
            QDC_ONLY_ACTIVE_PATHS,
            &raw mut path_count,
            paths.as_mut_ptr(),
            &raw mut mode_count,
            modes.as_mut_ptr(),
            None,
        ) != ERROR_SUCCESS
        {
            return names;
        }
        for path in paths.iter().take(path_count as usize) {
            let mut target = DISPLAYCONFIG_TARGET_DEVICE_NAME {
                header: DISPLAYCONFIG_DEVICE_INFO_HEADER {
                    r#type: DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME,
                    size: size_of::<DISPLAYCONFIG_TARGET_DEVICE_NAME>() as u32,
                    adapterId: path.targetInfo.adapterId,
                    id: path.targetInfo.id,
                },
                ..Default::default()
            };
            if DisplayConfigGetDeviceInfo(&raw mut target.header) == 0 {
                let id = text(&target.monitorDevicePath).to_lowercase();
                names.insert(id, text(&target.monitorFriendlyDeviceName));
            }
        }
    }
    names
}

/// Lo schermo con la finestra principale di questo processo. Vale anche mentre
/// l'app si sta aprendo e la finestra non si vede ancora: altrimenti il
/// proiettore le finirebbe sopra.
fn control_monitor() -> Option<HMONITOR> {
    let window = control_window()?;
    let mut place =
        WINDOWPLACEMENT { length: size_of::<WINDOWPLACEMENT>() as u32, ..Default::default() };
    // La posizione normale vale anche quando la finestra è ridotta a icona.
    // SAFETY: la struttura dichiara la propria misura.
    unsafe {
        GetWindowPlacement(window, &raw mut place).ok()?;
        let monitor = MonitorFromRect(&raw const place.rcNormalPosition, MONITOR_DEFAULTTONULL);
        (!monitor.is_invalid()).then_some(monitor)
    }
}

fn control_window() -> Option<HWND> {
    let mut window: Option<HWND> = None;
    // SAFETY: `find` riceve l'indirizzo di `window`, che vive fino alla fine
    // della chiamata.
    unsafe {
        let _ = EnumWindows(Some(find), LPARAM(&raw mut window as isize));
    }
    window
}

/// Cambia il titolo della finestra della regia.
pub fn set_window_title(title: &str) {
    if let Some(window) = control_window() {
        // SAFETY: la finestra è di questo processo e il testo vive fino alla
        // fine della chiamata.
        unsafe {
            let _ = SetWindowTextW(window, &HSTRING::from(title));
        }
    }
}

unsafe extern "system" fn find(window: HWND, out: LPARAM) -> BOOL {
    let mut process = 0;
    let mut class = [0; 64];
    // SAFETY: la finestra viene da Windows e il nome ha un limite.
    let main = unsafe {
        GetWindowThreadProcessId(window, Some(&raw mut process));
        let length = GetClassNameW(window, &mut class) as usize;
        process == GetCurrentProcessId()
            && String::from_utf16_lossy(&class[..length]) == "FLUTTER_RUNNER_WIN32_WINDOW"
    };
    if main {
        // SAFETY: è l'indirizzo passato da `control_monitor`.
        unsafe { *(out.0 as *mut Option<HWND>) = Some(window) };
    }
    (!main).into()
}

fn text(wide: &[u16]) -> String {
    let end = wide.iter().position(|c| *c == 0).unwrap_or(wide.len());
    String::from_utf16_lossy(&wide[..end])
}
