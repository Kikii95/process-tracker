import {
  FolderOpen,
  X,
  RefreshCw,
  Play,
  Square,
  Settings,
} from "lucide-react";

interface HeaderProps {
  projectPath: string | null;
  onOpenProject: () => void;
  onCloseProject: () => void;
  onReload: () => void;
  onStartAll: () => void;
  onStopAll: () => void;
  runningCount: number;
  totalCount: number;
}

export function Header({
  projectPath,
  onOpenProject,
  onCloseProject,
  onReload,
  onStartAll,
  onStopAll,
  runningCount,
  totalCount,
}: HeaderProps) {
  const projectName = projectPath?.split("/").pop() || "No Project";

  return (
    <header className="titlebar bg-surface-50 border-b border-surface-200 px-4 py-3">
      <div className="flex items-center justify-between">
        {/* Left: Project info */}
        <div className="flex items-center gap-4">
          <div className="flex items-center gap-2">
            <Settings className="w-5 h-5 text-accent" />
            <span className="font-semibold text-lg">Process Tracker</span>
          </div>

          {projectPath && (
            <div className="flex items-center gap-2 px-3 py-1 bg-surface rounded border border-surface-200">
              <span className="text-gray-400 text-sm">Project:</span>
              <span className="text-white font-medium">{projectName}</span>
              <span className="text-gray-500 text-xs">
                ({runningCount}/{totalCount} running)
              </span>
            </div>
          )}
        </div>

        {/* Right: Actions */}
        <div className="flex items-center gap-2">
          {projectPath ? (
            <>
              <button
                onClick={onStartAll}
                className="btn btn-ghost flex items-center gap-1.5"
                title="Start all services"
              >
                <Play className="w-4 h-4" />
                <span>Start All</span>
              </button>
              <button
                onClick={onStopAll}
                className="btn btn-ghost flex items-center gap-1.5"
                title="Stop all services"
              >
                <Square className="w-4 h-4" />
                <span>Stop All</span>
              </button>
              <div className="w-px h-6 bg-surface-200 mx-1" />
              <button
                onClick={onReload}
                className="btn btn-ghost flex items-center gap-1.5"
                title="Reload configuration"
              >
                <RefreshCw className="w-4 h-4" />
              </button>
              <button
                onClick={onCloseProject}
                className="btn btn-ghost flex items-center gap-1.5"
                title="Close project"
              >
                <X className="w-4 h-4" />
              </button>
            </>
          ) : (
            <button
              onClick={onOpenProject}
              className="btn btn-primary flex items-center gap-1.5"
            >
              <FolderOpen className="w-4 h-4" />
              <span>Open Project</span>
            </button>
          )}
        </div>
      </div>
    </header>
  );
}
