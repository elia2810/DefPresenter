//! I numeri grandi che compaiono sugli schermi per riconoscerli.

use std::sync::Once;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

use windows::Win32::Foundation::{COLORREF, HWND, LPARAM, LRESULT, RECT, WPARAM};
use windows::Win32::Graphics::Gdi::{
    ANTIALIASED_QUALITY, BeginPaint, CLIP_DEFAULT_PRECIS, CreateFontW, CreateRoundRectRgn,
    CreateSolidBrush, DEFAULT_CHARSET, DT_CENTER, DT_SINGLELINE, DT_VCENTER, DeleteObject,
    DrawTextW, EndPaint, FW_SEMIBOLD, FillRect, OUT_DEFAULT_PRECIS, PAINTSTRUCT, SelectObject,
    SetBkMode, SetTextColor, SetWindowRgn, TRANSPARENT,
};
use windows::Win32::System::LibraryLoader::GetModuleHandleW;
use windows::Win32::UI::WindowsAndMessaging::{
    CreateWindowExW, DefWindowProcW, DestroyWindow, DispatchMessageW, GWLP_USERDATA, GetClientRect,
    GetMessageW, GetWindowLongPtrW, MSG, PostQuitMessage, RegisterClassW, SW_SHOWNOACTIVATE,
    SetTimer, SetWindowLongPtrW, ShowWindow, WINDOW_EX_STYLE, WM_PAINT, WM_TIMER, WNDCLASSW,
    WS_EX_NOACTIVATE, WS_EX_TOOLWINDOW, WS_EX_TOPMOST, WS_POPUP,
};
use windows::core::{PCWSTR, w};

use crate::screens;

const CLASS: PCWSTR = w!("DefPresenterNumero");
/// Gli stessi colori del tema scuro, in formato 0x00BBGGRR.
const PANEL: COLORREF = COLORREF(0x002B_2510);
const INK: COLORREF = COLORREF(0x00F6_F4F0);

/// Mostra il numero di ogni schermo per `time`, sopra a tutto. Se i numeri ci
/// sono già non fa nulla.
pub fn show_numbers(time: Duration) {
    static SHOWING: AtomicBool = AtomicBool::new(false);
    if SHOWING.swap(true, Ordering::Relaxed) {
        return;
    }
    let started = std::thread::Builder::new().name("numeri".into()).spawn(move || {
        run(time);
        SHOWING.store(false, Ordering::Relaxed);
    });
    if started.is_err() {
        SHOWING.store(false, Ordering::Relaxed);
    }
}

fn run(time: Duration) {
    static REGISTERED: Once = Once::new();
    // SAFETY: finestre create, usate e distrutte in questo thread.
    unsafe {
        REGISTERED.call_once(|| {
            let class = WNDCLASSW {
                lpfnWndProc: Some(on_message),
                hInstance: GetModuleHandleW(None).unwrap_or_default().into(),
                lpszClassName: CLASS,
                ..Default::default()
            };
            RegisterClassW(&raw const class);
        });
        let mut windows = Vec::new();
        for (number, screen) in (1..).zip(screens()) {
            let side = screen.width.min(screen.height) / 3;
            let Ok(window) = CreateWindowExW(
                WINDOW_EX_STYLE(WS_EX_TOPMOST.0 | WS_EX_TOOLWINDOW.0 | WS_EX_NOACTIVATE.0),
                CLASS,
                CLASS,
                WS_POPUP,
                screen.x + (screen.width - side) / 2,
                screen.y + (screen.height - side) / 2,
                side,
                side,
                None,
                None,
                None,
                None,
            ) else {
                continue;
            };
            SetWindowLongPtrW(window, GWLP_USERDATA, number);
            let corner = side / 5;
            let shape = CreateRoundRectRgn(0, 0, side + 1, side + 1, corner, corner);
            SetWindowRgn(window, Some(shape), false);
            let _ = ShowWindow(window, SW_SHOWNOACTIVATE);
            windows.push(window);
        }
        if let Some(first) = windows.first() {
            SetTimer(Some(*first), 1, time.as_millis() as u32, None);
            let mut message = MSG::default();
            while GetMessageW(&raw mut message, None, 0, 0).as_bool() {
                DispatchMessageW(&raw const message);
            }
        }
        for window in windows {
            let _ = DestroyWindow(window);
        }
    }
}

unsafe extern "system" fn on_message(
    window: HWND,
    message: u32,
    wparam: WPARAM,
    lparam: LPARAM,
) -> LRESULT {
    // SAFETY: Windows chiama con una finestra valida; ciò che si crea per
    // disegnare si elimina qui.
    unsafe {
        match message {
            WM_TIMER => PostQuitMessage(0),
            WM_PAINT => {
                let mut paint = PAINTSTRUCT::default();
                let canvas = BeginPaint(window, &raw mut paint);
                let mut area = RECT::default();
                let _ = GetClientRect(window, &raw mut area);
                let background = CreateSolidBrush(PANEL);
                FillRect(canvas, &raw const area, background);
                let font = CreateFontW(
                    area.bottom * 7 / 10,
                    0,
                    0,
                    0,
                    FW_SEMIBOLD.0 as i32,
                    0,
                    0,
                    0,
                    DEFAULT_CHARSET,
                    OUT_DEFAULT_PRECIS,
                    CLIP_DEFAULT_PRECIS,
                    ANTIALIASED_QUALITY,
                    0,
                    w!("Segoe UI"),
                );
                let before = SelectObject(canvas, font.into());
                SetBkMode(canvas, TRANSPARENT);
                SetTextColor(canvas, INK);
                let number = GetWindowLongPtrW(window, GWLP_USERDATA).to_string();
                let mut text: Vec<u16> = number.encode_utf16().collect();
                let format = DT_CENTER | DT_VCENTER | DT_SINGLELINE;
                DrawTextW(canvas, &mut text, &raw mut area, format);
                SelectObject(canvas, before);
                let _ = DeleteObject(font.into());
                let _ = DeleteObject(background.into());
                let _ = EndPaint(window, &raw const paint);
            }
            _ => return DefWindowProcW(window, message, wparam, lparam),
        }
    }
    LRESULT(0)
}
