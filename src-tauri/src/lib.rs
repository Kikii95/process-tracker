pub mod models;
pub mod services;
pub mod commands;

use std::sync::Mutex;

#[derive(Default)]
pub struct AppState {
    pub current_project: Option<String>,
    pub recent_projects: Vec<String>,
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_fs::init())
        .manage(Mutex::new(AppState::default()))
        .invoke_handler(tauri::generate_handler![
            // Process commands
            commands::start_service,
            commands::stop_service,
            commands::restart_service,
            commands::get_services,
            commands::check_service_running,
            // Config commands
            commands::open_project,
            commands::get_current_project,
            commands::get_recent_projects,
            commands::close_project,
            commands::reload_config,
            // Registry commands
            commands::get_history,
            commands::clear_history,
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
