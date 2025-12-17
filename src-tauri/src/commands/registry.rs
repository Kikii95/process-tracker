use tauri::State;
use std::sync::Mutex;
use crate::models::HistoryEntry;
use crate::services::RegistryManager;
use crate::AppState;

#[tauri::command]
pub fn get_history(
    state: State<'_, Mutex<AppState>>,
    limit: Option<usize>,
) -> Result<Vec<HistoryEntry>, String> {
    let project_dir = {
        let state = state.lock().map_err(|e| e.to_string())?;
        match &state.current_project {
            Some(p) => p.clone(),
            None => return Ok(vec![]),
        }
    };

    let registry = RegistryManager::load(&project_dir)
        .map_err(|e| e.to_string())?;

    let limit = limit.unwrap_or(20);
    Ok(registry.history.into_iter().take(limit).collect())
}

#[tauri::command]
pub fn clear_history(
    state: State<'_, Mutex<AppState>>,
) -> Result<(), String> {
    let project_dir = {
        let state = state.lock().map_err(|e| e.to_string())?;
        state.current_project.clone().ok_or("No project open")?
    };

    let mut registry = RegistryManager::load(&project_dir)
        .map_err(|e| e.to_string())?;

    registry.history.clear();

    RegistryManager::save(&project_dir, &registry)
        .map_err(|e| e.to_string())
}
