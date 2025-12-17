use std::path::Path;
use std::fs;
use chrono::Utc;
use anyhow::{Result, anyhow};
use crate::models::{Registry, ServiceInfo, HistoryEntry};

pub struct RegistryManager;

impl RegistryManager {
    /// Get registry file path for a project
    fn get_path(project_dir: &str) -> String {
        format!("{}/.pt-registry.json", project_dir)
    }

    /// Load registry from file
    pub fn load(project_dir: &str) -> Result<Registry> {
        let path = Self::get_path(project_dir);

        if !Path::new(&path).exists() {
            return Ok(Registry::default());
        }

        let content = fs::read_to_string(&path)
            .map_err(|e| anyhow!("Failed to read registry: {}", e))?;

        let registry: Registry = serde_json::from_str(&content)
            .map_err(|e| anyhow!("Invalid registry JSON: {}", e))?;

        Ok(registry)
    }

    /// Save registry to file
    pub fn save(project_dir: &str, registry: &Registry) -> Result<()> {
        let path = Self::get_path(project_dir);

        let mut registry = registry.clone();
        registry.updated_at = Utc::now();

        let content = serde_json::to_string_pretty(&registry)
            .map_err(|e| anyhow!("Failed to serialize registry: {}", e))?;

        fs::write(&path, content)
            .map_err(|e| anyhow!("Failed to write registry: {}", e))?;

        Ok(())
    }

    /// Add active service
    pub fn add_active(project_dir: &str, service: ServiceInfo) -> Result<()> {
        let mut registry = Self::load(project_dir)?;

        // Remove if already exists (update)
        registry.active.retain(|s| s.name != service.name);
        registry.active.push(service);

        Self::save(project_dir, &registry)
    }

    /// Remove active service and add to history
    pub fn remove_active(
        project_dir: &str,
        name: &str,
        stop_type: &str,
        stop_reason: &str,
    ) -> Result<()> {
        let mut registry = Self::load(project_dir)?;

        // Find and remove from active
        if let Some(idx) = registry.active.iter().position(|s| s.name == name) {
            let service = registry.active.remove(idx);
            let now = Utc::now();
            let duration_secs = (now - service.started_at).num_seconds();

            // Create history entry
            let history_entry = HistoryEntry {
                name: service.name,
                pid: service.pid,
                command: service.command,
                cwd: service.cwd,
                port: service.port,
                log_file: service.log_file,
                started_at: service.started_at,
                stopped_at: now,
                stop_type: stop_type.to_string(),
                stop_reason: stop_reason.to_string(),
                duration_seconds: duration_secs,
                duration_human: Self::format_duration(duration_secs),
            };

            registry.history.insert(0, history_entry);

            // Keep only last 100 history entries
            registry.history.truncate(100);
        }

        Self::save(project_dir, &registry)
    }

    /// Get active service by name
    pub fn get_active(project_dir: &str, name: &str) -> Result<Option<ServiceInfo>> {
        let registry = Self::load(project_dir)?;
        Ok(registry.active.iter().find(|s| s.name == name).cloned())
    }

    /// Update active service
    pub fn update_active<F>(project_dir: &str, name: &str, update_fn: F) -> Result<()>
    where
        F: FnOnce(&mut ServiceInfo),
    {
        let mut registry = Self::load(project_dir)?;

        if let Some(service) = registry.active.iter_mut().find(|s| s.name == name) {
            update_fn(service);
        }

        Self::save(project_dir, &registry)
    }

    /// Format duration to human readable
    fn format_duration(seconds: i64) -> String {
        let days = seconds / 86400;
        let hours = (seconds % 86400) / 3600;
        let minutes = (seconds % 3600) / 60;
        let secs = seconds % 60;

        if days > 0 {
            format!("{}d{}h", days, hours)
        } else if hours > 0 {
            format!("{}h{}m", hours, minutes)
        } else if minutes > 0 {
            format!("{}m{}s", minutes, secs)
        } else {
            format!("{}s", secs)
        }
    }
}
