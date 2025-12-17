use tauri::State;
use std::sync::Mutex;
use crate::models::PtrcConfig;
use crate::services::ConfigLoader;
use crate::AppState;

#[tauri::command]
pub fn open_project(
    state: State<'_, Mutex<AppState>>,
    path: String,
) -> Result<PtrcConfig, String> {
    // Check if .ptrc exists
    if !ConfigLoader::exists(&path) {
        return Err(format!("No .ptrc found in {}", path));
    }

    // Load config
    let config = ConfigLoader::load(&path)
        .map_err(|e| e.to_string())?;

    // Update state
    {
        let mut state = state.lock().map_err(|e| e.to_string())?;
        state.current_project = Some(path.clone());

        // Add to recent projects
        state.recent_projects.retain(|p| p != &path);
        state.recent_projects.insert(0, path);
        state.recent_projects.truncate(10);
    }

    Ok(config)
}

#[tauri::command]
pub fn get_current_project(
    state: State<'_, Mutex<AppState>>,
) -> Result<Option<String>, String> {
    let state = state.lock().map_err(|e| e.to_string())?;
    Ok(state.current_project.clone())
}

#[tauri::command]
pub fn get_recent_projects(
    state: State<'_, Mutex<AppState>>,
) -> Result<Vec<String>, String> {
    let state = state.lock().map_err(|e| e.to_string())?;
    Ok(state.recent_projects.clone())
}

#[tauri::command]
pub fn close_project(
    state: State<'_, Mutex<AppState>>,
) -> Result<(), String> {
    let mut state = state.lock().map_err(|e| e.to_string())?;
    state.current_project = None;
    Ok(())
}

#[tauri::command]
pub fn reload_config(
    state: State<'_, Mutex<AppState>>,
) -> Result<PtrcConfig, String> {
    let project_dir = {
        let state = state.lock().map_err(|e| e.to_string())?;
        state.current_project.clone().ok_or("No project open")?
    };

    ConfigLoader::load(&project_dir).map_err(|e| e.to_string())
}
