use std::process::{Command, Stdio};
use std::path::Path;
use std::fs::File;
use chrono::Utc;
use anyhow::{Result, anyhow};

use crate::models::{ServiceConfig, ServiceInfo, HealthStatus};

pub struct ProcessManager;

impl ProcessManager {
    /// Spawn a new process for a service
    pub fn spawn(
        name: &str,
        config: &ServiceConfig,
        project_dir: &str,
    ) -> Result<ServiceInfo> {
        // Resolve working directory
        let cwd = match &config.cwd {
            Some(c) if c.starts_with('/') => c.clone(),
            Some(c) => format!("{}/{}", project_dir, c.trim_start_matches("./")),
            None => project_dir.to_string(),
        };

        // Ensure directory exists
        if !Path::new(&cwd).exists() {
            return Err(anyhow!("Working directory does not exist: {}", cwd));
        }

        // Setup log file
        let log_file = config.log.clone()
            .unwrap_or_else(|| format!("/tmp/pt-{}.log", name));

        let log_handle = File::create(&log_file)
            .map_err(|e| anyhow!("Failed to create log file: {}", e))?;

        // Parse command
        let parts: Vec<&str> = config.cmd.split_whitespace().collect();
        if parts.is_empty() {
            return Err(anyhow!("Empty command"));
        }

        // Spawn the process
        let child = Command::new("sh")
            .args(["-c", &config.cmd])
            .current_dir(&cwd)
            .stdout(Stdio::from(log_handle.try_clone()?))
            .stderr(Stdio::from(log_handle))
            .spawn()
            .map_err(|e| anyhow!("Failed to spawn process: {}", e))?;

        let pid = child.id();

        Ok(ServiceInfo {
            name: name.to_string(),
            pid,
            command: config.cmd.clone(),
            cwd,
            port: config.port,
            log_file,
            started_at: Utc::now(),
            started_by: "manual".to_string(),
            health_status: HealthStatus::Unknown,
            health_check: config.health_check.clone(),
        })
    }

    /// Check if a process is running
    pub fn is_running(pid: u32) -> bool {
        // On Unix, sending signal 0 checks if process exists
        #[cfg(unix)]
        {
            unsafe {
                libc::kill(pid as i32, 0) == 0
            }
        }

        #[cfg(not(unix))]
        {
            // Fallback: check /proc on Linux
            Path::new(&format!("/proc/{}", pid)).exists()
        }
    }

    /// Kill a process
    pub fn kill(pid: u32, force: bool) -> Result<()> {
        #[cfg(unix)]
        {
            let signal = if force { libc::SIGKILL } else { libc::SIGTERM };
            let result = unsafe { libc::kill(pid as i32, signal) };
            if result != 0 {
                return Err(anyhow!("Failed to kill process {}", pid));
            }
        }

        #[cfg(not(unix))]
        {
            return Err(anyhow!("Kill not supported on this platform"));
        }

        Ok(())
    }

    /// Check if a port is in use
    pub fn is_port_in_use(port: u16) -> bool {
        use std::net::TcpListener;
        TcpListener::bind(format!("127.0.0.1:{}", port)).is_err()
    }

    /// Get PID using a port (using lsof)
    pub fn get_pid_on_port(port: u16) -> Option<u32> {
        let output = Command::new("lsof")
            .args(["-ti", &format!(":{}", port)])
            .output()
            .ok()?;

        let stdout = String::from_utf8_lossy(&output.stdout);
        stdout.trim().lines().next()?.parse().ok()
    }
}

// Add libc for Unix signals
#[cfg(unix)]
extern crate libc;
