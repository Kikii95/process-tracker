import { Play, Square, RotateCw, Terminal, Clock, AlertCircle } from "lucide-react";
import type { Service } from "../types";

interface ServiceCardProps {
  service: Service;
  onStart: () => void;
  onStop: () => void;
  onRestart: () => void;
}

export function ServiceCard({
  service,
  onStart,
  onStop,
  onRestart,
}: ServiceCardProps) {
  const statusColors = {
    running: "status-running",
    stopped: "status-stopped",
    starting: "status-starting",
    error: "status-error",
  };

  const statusLabels = {
    running: "Running",
    stopped: "Stopped",
    starting: "Starting...",
    error: "Error",
  };

  return (
    <div className="service-card bg-surface-50 rounded-lg border border-surface-200 p-4">
      {/* Header */}
      <div className="flex items-center justify-between mb-3">
        <div className="flex items-center gap-3">
          <div className={`status-dot ${statusColors[service.status]}`} />
          <div>
            <h3 className="font-semibold text-white">{service.name}</h3>
            <span className="text-xs text-gray-500">
              {statusLabels[service.status]}
            </span>
          </div>
        </div>

        {/* Actions */}
        <div className="flex items-center gap-1">
          {service.status === "stopped" || service.status === "error" ? (
            <button
              onClick={onStart}
              className="btn btn-primary flex items-center gap-1"
              title="Start service"
            >
              <Play className="w-4 h-4" />
            </button>
          ) : service.status === "running" ? (
            <>
              <button
                onClick={onRestart}
                className="btn btn-ghost flex items-center gap-1"
                title="Restart service"
              >
                <RotateCw className="w-4 h-4" />
              </button>
              <button
                onClick={onStop}
                className="btn btn-danger flex items-center gap-1"
                title="Stop service"
              >
                <Square className="w-4 h-4" />
              </button>
            </>
          ) : null}
        </div>
      </div>

      {/* Details */}
      <div className="space-y-2 text-sm">
        <div className="flex items-center gap-2 text-gray-400">
          <Terminal className="w-4 h-4 flex-shrink-0" />
          <code className="text-xs bg-surface px-2 py-1 rounded truncate max-w-full">
            {service.command}
          </code>
        </div>

        {service.port && (
          <div className="flex items-center gap-2 text-gray-400">
            <span className="text-xs">Port:</span>
            <span className="text-accent text-xs font-medium">
              {service.port}
            </span>
          </div>
        )}

        {service.pid && service.status === "running" && (
          <div className="flex items-center gap-4 text-xs text-gray-500">
            <span>PID: {service.pid}</span>
            {service.uptime && (
              <span className="flex items-center gap-1">
                <Clock className="w-3 h-3" />
                {service.uptime}
              </span>
            )}
          </div>
        )}

        {service.error_message && (
          <div className="flex items-start gap-2 text-danger text-xs mt-2 p-2 bg-danger/10 rounded">
            <AlertCircle className="w-4 h-4 flex-shrink-0 mt-0.5" />
            <span>{service.error_message}</span>
          </div>
        )}
      </div>
    </div>
  );
}
