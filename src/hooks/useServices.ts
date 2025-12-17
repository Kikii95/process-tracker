import { useState, useEffect, useCallback } from "react";
import { invoke } from "@tauri-apps/api/core";
import type { Service, HistoryEntry } from "../types";

export function useServices() {
  const [services, setServices] = useState<Service[]>([]);
  const [history, setHistory] = useState<HistoryEntry[]>([]);
  const [currentProject, setCurrentProject] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const fetchServices = useCallback(async () => {
    if (!currentProject) return;
    try {
      const result = await invoke<Service[]>("get_services");
      setServices(result);
      setError(null);
    } catch (e) {
      setError(String(e));
    }
  }, [currentProject]);

  const fetchHistory = useCallback(async () => {
    if (!currentProject) return;
    try {
      const result = await invoke<HistoryEntry[]>("get_history", { limit: 20 });
      setHistory(result);
    } catch (e) {
      console.error("Failed to fetch history:", e);
    }
  }, [currentProject]);

  const fetchCurrentProject = useCallback(async () => {
    try {
      const result = await invoke<string | null>("get_current_project");
      setCurrentProject(result);
    } catch (e) {
      console.error("Failed to fetch current project:", e);
    }
  }, []);

  const openProject = useCallback(async (path: string) => {
    setLoading(true);
    try {
      await invoke("open_project", { path });
      setCurrentProject(path);
      await fetchServices();
      await fetchHistory();
      setError(null);
    } catch (e) {
      setError(String(e));
    } finally {
      setLoading(false);
    }
  }, [fetchServices, fetchHistory]);

  const closeProject = useCallback(async () => {
    try {
      await invoke("close_project");
      setCurrentProject(null);
      setServices([]);
      setHistory([]);
    } catch (e) {
      setError(String(e));
    }
  }, []);

  const startService = useCallback(async (name: string) => {
    try {
      await invoke("start_service", { name });
      await fetchServices();
      await fetchHistory();
    } catch (e) {
      setError(String(e));
    }
  }, [fetchServices, fetchHistory]);

  const stopService = useCallback(async (name: string) => {
    try {
      await invoke("stop_service", { name });
      await fetchServices();
      await fetchHistory();
    } catch (e) {
      setError(String(e));
    }
  }, [fetchServices, fetchHistory]);

  const restartService = useCallback(async (name: string) => {
    try {
      await invoke("restart_service", { name });
      await fetchServices();
      await fetchHistory();
    } catch (e) {
      setError(String(e));
    }
  }, [fetchServices, fetchHistory]);

  const startAll = useCallback(async () => {
    for (const service of services) {
      if (service.status === "stopped") {
        await startService(service.name);
      }
    }
  }, [services, startService]);

  const stopAll = useCallback(async () => {
    for (const service of services) {
      if (service.status === "running") {
        await stopService(service.name);
      }
    }
  }, [services, stopService]);

  const reloadConfig = useCallback(async () => {
    try {
      await invoke("reload_config");
      await fetchServices();
    } catch (e) {
      setError(String(e));
    }
  }, [fetchServices]);

  // Fetch current project on mount
  useEffect(() => {
    fetchCurrentProject();
  }, [fetchCurrentProject]);

  // Poll services every 2 seconds when project is open
  useEffect(() => {
    if (!currentProject) return;

    fetchServices();
    fetchHistory();

    const interval = setInterval(() => {
      fetchServices();
    }, 2000);

    return () => clearInterval(interval);
  }, [currentProject, fetchServices, fetchHistory]);

  return {
    services,
    history,
    currentProject,
    loading,
    error,
    openProject,
    closeProject,
    startService,
    stopService,
    restartService,
    startAll,
    stopAll,
    reloadConfig,
    clearError: () => setError(null),
  };
}
