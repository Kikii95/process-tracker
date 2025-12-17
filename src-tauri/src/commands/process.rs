use tauri::State;
use std::sync::Mutex;
use crate::models::{ServiceInfo, ServiceDisplay, ServiceStatus, HealthStatus};
use crate::services::{ProcessManager, HealthChecker, ConfigLoader, RegistryManager};
use crate::AppState;

#[tauri::command]
pub async fn start_service(
    state: State<'_, Mutex<AppState>>,
    name: String,
) -> Result<ServiceInfo, String> {
    let project_dir = {
        let state = state.lock().map_err(|e| e.to_string())?;
        state.current_project.clone().ok_or("No project open")?
    };

    // Load config to get service definition
    let config = ConfigLoader::load(&project_dir)
        .map_err(|e| e.to_string())?;

    let service_config = config.services.get(&name)
        .ok_or(format!("Service '{}' not found in .ptrc", name))?;

    // Check if already running
    if let Ok(Some(existing)) = RegistryManager::get_active(&project_dir, &name) {
        if ProcessManager::is_running(existing.pid) {
            return Err(format!("Service '{}' is already running (PID: {})", name, existing.pid));
        }
        // If not running, remove stale entry
        let _ = RegistryManager::remove_active(&project_dir, &name, "crash", "Stale entry cleaned");
    }

    // Check port if specified
    if let Some(port) = service_config.port {
        if ProcessManager::is_port_in_use(port) {
            let pid = ProcessManager::get_pid_on_port(port);
            return Err(format!(
                "Port {} is already in use{}",
                port,
                pid.map(|p| format!(" (PID: {})", p)).unwrap_or_default()
            ));
        }
    }

    // Spawn the process
    let service_info = ProcessManager::spawn(&name, service_config, &project_dir)
        .map_err(|e| e.to_string())?;

    // Register in registry
    RegistryManager::add_active(&project_dir, service_info.clone())
        .map_err(|e| e.to_string())?;

    // Start health check in background if configured
    if let Some(health_url) = &service_config.health_check {
        let health_url = health_url.clone();
        let project_dir_clone = project_dir.clone();
        let name_clone = name.clone();
        let timeout = service_config.health_timeout.unwrap_or(30);

        tokio::spawn(async move {
            let status = HealthChecker::wait_for_healthy(&health_url, timeout, 1000).await;
            let _ = RegistryManager::update_active(&project_dir_clone, &name_clone, |s| {
                s.health_status = status;
            });
        });
    }

    Ok(service_info)
}

#[tauri::command]
pub async fn stop_service(
    state: State<'_, Mutex<AppState>>,
    name: String,
    force: bool,
) -> Result<(), String> {
    let project_dir = {
        let state = state.lock().map_err(|e| e.to_string())?;
        state.current_project.clone().ok_or("No project open")?
    };

    // Get active service
    let service = RegistryManager::get_active(&project_dir, &name)
        .map_err(|e| e.to_string())?
        .ok_or(format!("Service '{}' not found", name))?;

    // Kill the process
    if ProcessManager::is_running(service.pid) {
        ProcessManager::kill(service.pid, force)
            .map_err(|e| e.to_string())?;
    }

    // Remove from registry
    let stop_type = if force { "force" } else { "manual" };
    RegistryManager::remove_active(&project_dir, &name, stop_type, "User requested")
        .map_err(|e| e.to_string())?;

    Ok(())
}

#[tauri::command]
pub async fn restart_service(
    state: State<'_, Mutex<AppState>>,
    name: String,
) -> Result<ServiceInfo, String> {
    // Stop first
    let _ = stop_service(state.clone(), name.clone(), false).await;

    // Wait a bit
    tokio::time::sleep(tokio::time::Duration::from_millis(500)).await;

    // Start again
    start_service(state, name).await
}

#[tauri::command]
pub async fn get_services(
    state: State<'_, Mutex<AppState>>,
) -> Result<Vec<ServiceDisplay>, String> {
    let project_dir = {
        let state = state.lock().map_err(|e| e.to_string())?;
        match &state.current_project {
            Some(p) => p.clone(),
            None => return Ok(vec![]),
        }
    };

    // Load config and registry
    let config = ConfigLoader::load(&project_dir).unwrap_or_default();
    let registry = RegistryManager::load(&project_dir).unwrap_or_default();

    let mut services: Vec<ServiceDisplay> = vec![];

    // Add services from config
    for (name, svc_config) in &config.services {
        // Check if in our registry
        let active = registry.active.iter().find(|s| &s.name == name);

        let (status, pid, health, uptime) = if let Some(active_svc) = active {
            if ProcessManager::is_running(active_svc.pid) {
                let duration = (chrono::Utc::now() - active_svc.started_at).num_seconds();
                (
                    ServiceStatus::Running,
                    Some(active_svc.pid),
                    active_svc.health_status.clone(),
                    Some(format_duration(duration)),
                )
            } else {
                (ServiceStatus::Crashed, Some(active_svc.pid), HealthStatus::Unknown, None)
            }
        } else if let Some(port) = svc_config.port {
            // Not in registry - check if port is in use (external process)
            if ProcessManager::is_port_in_use(port) {
                let external_pid = ProcessManager::get_pid_on_port(port);
                (
                    ServiceStatus::Running,
                    external_pid,
                    HealthStatus::Unknown,
                    None, // No uptime for external processes
                )
            } else {
                (ServiceStatus::Stopped, None, HealthStatus::Unknown, None)
            }
        } else {
            (ServiceStatus::Stopped, None, HealthStatus::Unknown, None)
        };

        services.push(ServiceDisplay {
            name: name.clone(),
            status,
            pid,
            port: svc_config.port,
            health_status: health,
            uptime,
            config: svc_config.clone(),
            is_from_config: true,
        });
    }

    Ok(services)
}

#[tauri::command]
pub fn check_service_running(pid: u32) -> bool {
    ProcessManager::is_running(pid)
}

fn format_duration(seconds: i64) -> String {
    let hours = seconds / 3600;
    let minutes = (seconds % 3600) / 60;
    let secs = seconds % 60;

    if hours > 0 {
        format!("{}h{}m", hours, minutes)
    } else if minutes > 0 {
        format!("{}m{}s", minutes, secs)
    } else {
        format!("{}s", secs)
    }
}
