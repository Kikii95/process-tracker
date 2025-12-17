use std::time::Duration;
use crate::models::HealthStatus;

pub struct HealthChecker;

impl HealthChecker {
    /// Perform an HTTP health check
    pub async fn check_http(url: &str, timeout_secs: u32) -> HealthStatus {
        let client = match reqwest::Client::builder()
            .timeout(Duration::from_secs(timeout_secs as u64))
            .build()
        {
            Ok(c) => c,
            Err(_) => return HealthStatus::Unknown,
        };

        match client.get(url).send().await {
            Ok(response) => {
                if response.status().is_success() {
                    HealthStatus::Healthy
                } else {
                    HealthStatus::Unhealthy
                }
            }
            Err(_) => HealthStatus::Unhealthy,
        }
    }

    /// Wait for health check to pass
    pub async fn wait_for_healthy(
        url: &str,
        timeout_secs: u32,
        interval_ms: u64,
    ) -> HealthStatus {
        let start = std::time::Instant::now();
        let timeout = Duration::from_secs(timeout_secs as u64);
        let interval = Duration::from_millis(interval_ms);

        while start.elapsed() < timeout {
            match Self::check_http(url, 5).await {
                HealthStatus::Healthy => return HealthStatus::Healthy,
                _ => tokio::time::sleep(interval).await,
            }
        }

        HealthStatus::Unhealthy
    }

    /// Check if URL is an HTTP health check
    pub fn is_http_check(check: &str) -> bool {
        check.starts_with("http://") || check.starts_with("https://")
    }
}
