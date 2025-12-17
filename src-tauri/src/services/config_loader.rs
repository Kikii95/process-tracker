use std::path::Path;
use std::fs;
use anyhow::{Result, anyhow};
use crate::models::PtrcConfig;

pub struct ConfigLoader;

impl ConfigLoader {
    /// Load .ptrc config from a project directory
    pub fn load(project_dir: &str) -> Result<PtrcConfig> {
        let config_path = format!("{}/.ptrc", project_dir);

        if !Path::new(&config_path).exists() {
            return Err(anyhow!(".ptrc not found in {}", project_dir));
        }

        let content = fs::read_to_string(&config_path)
            .map_err(|e| anyhow!("Failed to read .ptrc: {}", e))?;

        let config: PtrcConfig = serde_json::from_str(&content)
            .map_err(|e| anyhow!("Invalid .ptrc JSON: {}", e))?;

        Ok(config)
    }

    /// Check if .ptrc exists in directory
    pub fn exists(project_dir: &str) -> bool {
        Path::new(&format!("{}/.ptrc", project_dir)).exists()
    }

    /// Get default config
    pub fn default_config(project_name: &str) -> PtrcConfig {
        PtrcConfig {
            version: "1.0".to_string(),
            project: project_name.to_string(),
            ..Default::default()
        }
    }
}
