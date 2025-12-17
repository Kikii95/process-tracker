import { Clock, Play, Square, RotateCw, AlertTriangle } from "lucide-react";
import type { HistoryEntry } from "../types";

interface HistoryPanelProps {
  history: HistoryEntry[];
}

export function HistoryPanel({ history }: HistoryPanelProps) {
  const actionIcons = {
    start: <Play className="w-3 h-3 text-accent" />,
    stop: <Square className="w-3 h-3 text-gray-400" />,
    restart: <RotateCw className="w-3 h-3 text-warning" />,
    error: <AlertTriangle className="w-3 h-3 text-danger" />,
  };

  const formatTime = (timestamp: string) => {
    const date = new Date(timestamp);
    return date.toLocaleTimeString("en-US", {
      hour: "2-digit",
      minute: "2-digit",
      second: "2-digit",
    });
  };

  return (
    <div className="w-72 bg-surface-50 border-l border-surface-200 flex flex-col">
      <div className="px-4 py-3 border-b border-surface-200">
        <h2 className="font-semibold text-sm flex items-center gap-2">
          <Clock className="w-4 h-4 text-gray-400" />
          Recent Activity
        </h2>
      </div>

      <div className="flex-1 overflow-y-auto">
        {history.length > 0 ? (
          <ul className="divide-y divide-surface-200">
            {history.map((entry, index) => (
              <li key={index} className="px-4 py-3 hover:bg-surface-100">
                <div className="flex items-start gap-2">
                  <span className="mt-1">{actionIcons[entry.action]}</span>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="text-sm font-medium text-white truncate">
                        {entry.service_name}
                      </span>
                      <span className="text-xs text-gray-500 capitalize">
                        {entry.action}
                      </span>
                    </div>
                    <span className="text-xs text-gray-500">
                      {formatTime(entry.timestamp)}
                    </span>
                    {entry.details && (
                      <p className="text-xs text-gray-400 mt-1 truncate">
                        {entry.details}
                      </p>
                    )}
                  </div>
                </div>
              </li>
            ))}
          </ul>
        ) : (
          <div className="flex items-center justify-center h-full text-gray-500 text-sm">
            No activity yet
          </div>
        )}
      </div>
    </div>
  );
}
