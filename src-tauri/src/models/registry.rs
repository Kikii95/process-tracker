use serde::{Deserialize, Serialize};
use chrono::{DateTime, Utc};
use super::{ServiceInfo, HistoryEntry};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Registry {
    #[serde(default = "default_version")]
    pub version: String,
    #[serde(default)]
    pub project: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    #[serde(default)]
    pub active: Vec<ServiceInfo>,
    #[serde(default)]
    pub history: Vec<HistoryEntry>,
}

fn default_version() -> String {
    "1.0".to_string()
}

impl Default for Registry {
    fn default() -> Self {
        let now = Utc::now();
        Self {
            version: "1.0".to_string(),
            project: String::new(),
            created_at: now,
            updated_at: now,
            active: vec![],
            history: vec![],
        }
    }
}

impl Registry {
    pub fn new(project: &str) -> Self {
        let now = Utc::now();
        Self {
            version: "1.0".to_string(),
            project: project.to_string(),
            created_at: now,
            updated_at: now,
            active: vec![],
            history: vec![],
        }
    }
}
