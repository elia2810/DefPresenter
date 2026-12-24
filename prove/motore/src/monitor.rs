//! Monitor collegati e processo del proiettore legato alla vita dell'app.
use std::os::windows::io::AsRawHandle;
use std::process::{Child, Command};
use std::sync::OnceLock;
use windows::Win32::Foundation::{HANDLE, LPARAM, RECT};
use windows::Win32::Graphics::Gdi::*;
use windows::Win32::System::JobObjects::*;
use windows::Win32::UI::HiDpi::{GetDpiForMonitor, MDT_EFFECTIVE_DPI};
use windows::core::{BOOL, PCWSTR};

pub struct Info {
    pub id: String,
    pub device: String,
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
    pub scale: u32,
    pub primary: bool,
}

fn text(s: &[u16]) -> String {
    String::from_utf16_lossy(&s[..s.iter().position(|c| *c == 0).unwrap_or(s.len())])
}

unsafe extern "system" fn collect(h: HMONITOR, _: HDC, _: *mut RECT, out: LPARAM) -> BOOL {
    unsafe {
        let list = &mut *(out.0 as *mut Vec<Info>);
        let mut mi = MONITORINFOEXW::default();
        mi.monitorInfo.cbSize = size_of::<MONITORINFOEXW>() as u32;
        if GetMonitorInfoW(h, &mut mi as *mut _ as *mut MONITORINFO).as_bool() {
            let mut dd = DISPLAY_DEVICEW { cb: size_of::<DISPLAY_DEVICEW>() as u32, ..Default::default() };
            // 1 = EDD_GET_DEVICE_INTERFACE_NAME: un nome stabile, legato al monitor e alla porta
            let _ = EnumDisplayDevicesW(PCWSTR(mi.szDevice.as_ptr()), 0, &mut dd, 1);
            let (mut dx, mut dy) = (96, 96);
            let _ = GetDpiForMonitor(h, MDT_EFFECTIVE_DPI, &mut dx, &mut dy);
            let r = mi.monitorInfo.rcMonitor;
            list.push(Info {
                id: text(&dd.DeviceID),
                device: text(&mi.szDevice),
                x: r.left,
                y: r.top,
                width: r.right - r.left,
                height: r.bottom - r.top,
                scale: dx * 100 / 96,
                primary: mi.monitorInfo.dwFlags & 1 == 1,
            });
        }
        BOOL(1)
    }
}

pub fn list() -> Vec<Info> {
    let mut out: Vec<Info> = Vec::new();
    unsafe {
        let _ = EnumDisplayMonitors(None, None, Some(collect), LPARAM(&mut out as *mut _ as isize));
    }
    out
}

/// Windows chiude tutto ciò che sta nel job quando il nostro processo finisce, anche se va in crash.
fn job() -> windows::core::Result<HANDLE> {
    static JOB: OnceLock<isize> = OnceLock::new();
    if let Some(h) = JOB.get() {
        return Ok(HANDLE(*h as *mut _));
    }
    unsafe {
        let h = CreateJobObjectW(None, None)?;
        let mut info = JOBOBJECT_EXTENDED_LIMIT_INFORMATION::default();
        info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        SetInformationJobObject(
            h,
            JobObjectExtendedLimitInformation,
            &info as *const _ as *const _,
            size_of_val(&info) as u32,
        )?;
        let _ = JOB.set(h.0 as isize);
        Ok(h)
    }
}

pub fn spawn_projector(exe: &str, monitor: &str, port: u16) -> Result<Child, String> {
    let job = job().map_err(|e| e.to_string())?;
    let child = Command::new(exe)
        .args(["--projector", &format!("--monitor={monitor}"), &format!("--port={port}")])
        .spawn()
        .map_err(|e| e.to_string())?;
    unsafe { AssignProcessToJobObject(job, HANDLE(child.as_raw_handle())) }.map_err(|e| e.to_string())?;
    Ok(child)
}
