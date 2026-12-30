//! Il processo del proiettore e il PC tenuto sveglio.

use std::ffi::OsString;
use std::io;
use std::mem::size_of;
use std::os::windows::io::{AsRawHandle, FromRawHandle, OwnedHandle};
use std::path::PathBuf;
use std::process::{Child, Command};

use windows::Win32::Foundation::HANDLE;
use windows::Win32::System::JobObjects::{
    AssignProcessToJobObject, CreateJobObjectW, JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE,
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION, JobObjectExtendedLimitInformation,
    SetInformationJobObject,
};
use windows::Win32::System::Power::{
    ES_CONTINUOUS, ES_DISPLAY_REQUIRED, ES_SYSTEM_REQUIRED, SetThreadExecutionState,
};

use crate::{Screen, System, screens};

/// Windows vero: apre questa stessa app con `--projector`.
pub struct Windows {
    program: PathBuf,
    port: u16,
    media: PathBuf,
    /// Quando si chiude, anche per un crash della regia, Windows termina i
    /// processi che contiene.
    job: OwnedHandle,
}

impl Windows {
    /// `port` è quella del server a cui si collega la finestra, `media` la
    /// cartella con le immagini e i video degli sfondi.
    pub fn new(port: u16, media: PathBuf) -> io::Result<Self> {
        Ok(Self { program: std::env::current_exe()?, port, media, job: job()? })
    }
}

impl System for Windows {
    fn screens(&mut self) -> Vec<Screen> {
        screens()
    }

    fn open(&mut self, output: &str, screen: &str) -> io::Result<Child> {
        let mut media = OsString::from("--media=");
        media.push(&self.media);
        let mut process = Command::new(&self.program)
            .arg("--projector")
            .arg(format!("--monitor={screen}"))
            .arg(format!("--output={output}"))
            .arg(format!("--port={}", self.port))
            .arg(media)
            .spawn()?;
        // SAFETY: i due handle sono validi finché vivono `self` e `process`.
        let joined = unsafe {
            AssignProcessToJobObject(
                HANDLE(self.job.as_raw_handle()),
                HANDLE(process.as_raw_handle()),
            )
        };
        if let Err(error) = joined {
            // Fuori dal job resterebbe aperta anche senza la regia.
            let _ = process.kill();
            return Err(error.into());
        }
        Ok(process)
    }

    fn keep_awake(&mut self, awake: bool) {
        let state = if awake {
            ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED
        } else {
            ES_CONTINUOUS
        };
        // SAFETY: nessun puntatore. Vale per il thread che chiama.
        unsafe { SetThreadExecutionState(state) };
    }
}

fn job() -> io::Result<OwnedHandle> {
    let mut limits = JOBOBJECT_EXTENDED_LIMIT_INFORMATION::default();
    limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    // SAFETY: l'handle è nuovo e nessun altro lo chiude; la misura è quella
    // della struttura passata.
    unsafe {
        let job = OwnedHandle::from_raw_handle(CreateJobObjectW(None, None)?.0);
        SetInformationJobObject(
            HANDLE(job.as_raw_handle()),
            JobObjectExtendedLimitInformation,
            (&raw const limits).cast(),
            size_of::<JOBOBJECT_EXTENDED_LIMIT_INFORMATION>() as u32,
        )?;
        Ok(job)
    }
}
