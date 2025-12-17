import { AlertCircle, X } from "lucide-react";

interface ErrorBannerProps {
  message: string;
  onDismiss: () => void;
}

export function ErrorBanner({ message, onDismiss }: ErrorBannerProps) {
  return (
    <div className="bg-danger/10 border-b border-danger/30 px-4 py-2 flex items-center gap-3">
      <AlertCircle className="w-4 h-4 text-danger flex-shrink-0" />
      <span className="text-sm text-danger flex-1">{message}</span>
      <button
        onClick={onDismiss}
        className="text-danger hover:text-white transition-colors"
      >
        <X className="w-4 h-4" />
      </button>
    </div>
  );
}
