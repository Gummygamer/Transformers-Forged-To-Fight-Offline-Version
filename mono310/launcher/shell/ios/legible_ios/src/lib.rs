//! Newly authored. iOS cannot start child processes, so the Legible interpreter that runs the offline game server is
//! linked into the app as a static library and started on a thread by TftfServer (C#, `[DllImport("__Internal")]`).
//! The arguments mirror what TftfProcess.java passes to the interpreter executable on Android.
use std::ffi::{c_char, CStr};
use std::fs::File;
use std::io::Write;

fn arg(p: *const c_char) -> String {
    if p.is_null() {
        return String::new();
    }
    unsafe { CStr::from_ptr(p) }.to_string_lossy().into_owned()
}

/// Runs `script` (relative to `root`) until the server stops, writing its output to `log`.
/// `env` holds `NAME=value` lines set before the script starts. Returns 0 on a clean exit, 1 on a script error,
/// 2 when the script or the log cannot be opened.
#[no_mangle]
pub extern "C" fn tftf_legible_run(root: *const c_char, script: *const c_char, log: *const c_char, env: *const c_char) -> i32 {
    let (root, script, log, env) = (arg(root), arg(script), arg(log), arg(env));
    // iOS gives secondary threads 512 KB of stack; the interpreter recurses as deeply as on a desktop main thread.
    std::thread::Builder::new()
        .name("legible".into())
        .stack_size(32 << 20)
        .spawn(move || run(root, script, log, env))
        .ok()
        .and_then(|t| t.join().ok())
        .unwrap_or(1)
}

fn run(root: String, script: String, log: String, env: String) -> i32 {
    for line in env.lines() {
        if let Some((k, v)) = line.split_once('=') {
            std::env::set_var(k, v);
        }
    }
    // The server scripts use paths relative to the app's data folder (Server/...); the player itself only uses absolute paths.
    if std::env::set_current_dir(&root).is_err() {
        return 2;
    }
    let mut out = match File::create(&log) {
        Ok(f) => f,
        Err(_) => return 2,
    };
    let source = match std::fs::read_to_string(&script) {
        Ok(s) => s,
        Err(e) => {
            let _ = writeln!(out, "Error reading file '{script}': {e}");
            return 2;
        }
    };
    legible_lang::interpreter::process_builtins::set_script_args(vec![script.clone()]);
    let run = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| legible_lang::run_source_streaming(&source, &script, &mut out)));
    match run {
        Ok(Ok(())) => 0,
        Ok(Err(e)) => {
            let _ = writeln!(out, "{e}");
            1
        }
        Err(_) => {
            let _ = writeln!(out, "interpreter panicked");
            1
        }
    }
}
