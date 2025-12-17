export type ServiceStatus = "stopped" | "running" | "starting" | "error";

export interface Service {
  name: string;
  command: string;
  working_dir?: string;
  port?: number;
  health_check?: string;
  env?: Record<string, string>;
  depends_on?: string[];
  auto_restart?: boolean;
  status: ServiceStatus;
  pid?: number;
  uptime?: string;
  error_message?: string;
}

export interface HistoryEntry {
  timestamp: string;
  service_name: string;
  action: "start" | "stop" | "restart" | "error";
  details?: string;
}

export interface ProjectConfig {
  name: string;
  services: Service[];
}
