import { ServiceCard } from "./ServiceCard";
import type { Service } from "../types";

interface ServiceListProps {
  services: Service[];
  onStart: (name: string) => void;
  onStop: (name: string) => void;
  onRestart: (name: string) => void;
}

export function ServiceList({
  services,
  onStart,
  onStop,
  onRestart,
}: ServiceListProps) {
  const runningServices = services.filter((s) => s.status === "running");
  const stoppedServices = services.filter((s) => s.status !== "running");

  return (
    <div className="flex-1 overflow-y-auto p-4 space-y-6">
      {/* Running Services */}
      {runningServices.length > 0 && (
        <section>
          <h2 className="text-sm font-semibold text-accent mb-3 flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-accent animate-pulse" />
            Running ({runningServices.length})
          </h2>
          <div className="grid gap-3">
            {runningServices.map((service) => (
              <ServiceCard
                key={service.name}
                service={service}
                onStart={() => onStart(service.name)}
                onStop={() => onStop(service.name)}
                onRestart={() => onRestart(service.name)}
              />
            ))}
          </div>
        </section>
      )}

      {/* Stopped/Other Services */}
      {stoppedServices.length > 0 && (
        <section>
          <h2 className="text-sm font-semibold text-gray-500 mb-3 flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-gray-500" />
            Stopped ({stoppedServices.length})
          </h2>
          <div className="grid gap-3">
            {stoppedServices.map((service) => (
              <ServiceCard
                key={service.name}
                service={service}
                onStart={() => onStart(service.name)}
                onStop={() => onStop(service.name)}
                onRestart={() => onRestart(service.name)}
              />
            ))}
          </div>
        </section>
      )}

      {services.length === 0 && (
        <div className="flex flex-col items-center justify-center h-full text-gray-500">
          <p>No services configured</p>
          <p className="text-sm mt-1">
            Add services to your <code className="text-accent">.ptrc</code> file
          </p>
        </div>
      )}
    </div>
  );
}
