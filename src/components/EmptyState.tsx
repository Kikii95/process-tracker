import { FolderOpen, FileCode } from "lucide-react";

interface EmptyStateProps {
  onOpenProject: () => void;
}

export function EmptyState({ onOpenProject }: EmptyStateProps) {
  return (
    <div className="flex-1 flex flex-col items-center justify-center p-8">
      <div className="text-center max-w-md">
        <div className="w-16 h-16 rounded-full bg-surface-100 flex items-center justify-center mx-auto mb-6">
          <FileCode className="w-8 h-8 text-accent" />
        </div>

        <h2 className="text-xl font-semibold mb-2">No Project Open</h2>
        <p className="text-gray-400 mb-6">
          Open a project folder containing a{" "}
          <code className="text-accent bg-surface-100 px-1.5 py-0.5 rounded">
            .ptrc
          </code>{" "}
          configuration file to manage your development services.
        </p>

        <button
          onClick={onOpenProject}
          className="btn btn-primary flex items-center gap-2 mx-auto text-base px-6 py-2"
        >
          <FolderOpen className="w-5 h-5" />
          Open Project
        </button>

        <div className="mt-8 text-left bg-surface-50 rounded-lg p-4 border border-surface-200">
          <h3 className="font-medium text-sm mb-2 text-gray-300">
            Quick Start
          </h3>
          <p className="text-xs text-gray-500 mb-3">
            Create a <code className="text-accent">.ptrc</code> file in your
            project:
          </p>
          <pre className="text-xs bg-surface p-3 rounded overflow-x-auto">
            <code className="text-gray-300">{`{
  "name": "my-project",
  "services": [
    {
      "name": "api",
      "command": "npm run dev",
      "port": 3001
    },
    {
      "name": "web",
      "command": "npm start",
      "port": 3000
    }
  ]
}`}</code>
          </pre>
        </div>
      </div>
    </div>
  );
}
