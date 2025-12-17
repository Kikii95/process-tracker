use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use super::ServiceConfig;

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct PtrcConfig {
    #[serde(default = "default_version")]
    pub version: String,
    #[serde(default)]
    pub project: String,
    #[serde(default)]
    pub services: HashMap<String, ServiceConfig>,
    #[serde(default)]
    pub groups: HashMap<String, Vec<String>>,
    #[serde(default)]
    pub defaults: ConfigDefaults,
    #[serde(default)]
    pub aliases: HashMap<String, String>,
}

fn default_version() -> String {
    "1.0".to_string()
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConfigDefaults {
    #[serde(default = "default_log_dir")]
    pub log_dir: String,
    #[serde(default = "default_health_timeout")]
    pub health_timeout: u32,
    #[serde(default = "default_stop_timeout")]
    pub stop_timeout: u32,
}

impl Default for ConfigDefaults {
    fn default() -> Self {
        Self {
            log_dir: default_log_dir(),
            health_timeout: default_health_timeout(),
            stop_timeout: default_stop_timeout(),
        }
    }
}

fn default_log_dir() -> String {
    "/tmp".to_string()
}

fn default_health_timeout() -> u32 {
    30
}

fn default_stop_timeout() -> u32 {
    10
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AppConfig {
    pub current_project: Option<String>,
    pub recent_projects: Vec<String>,
    pub poll_interval_ms: u64,
    pub theme: String,
}

impl Default for AppConfig {
    fn default() -> Self {
        Self {
            current_project: None,
            recent_projects: vec![],
            poll_interval_ms: 2000,
            theme: "dark".to_string(),
        }
    }
}
