import { open } from "@tauri-apps/plugin-dialog";
import { useServices } from "./hooks/useServices";
import {
  Header,
  ServiceList,
  HistoryPanel,
  EmptyState,
  ErrorBanner,
} from "./components";

function App() {
  const {
    services,
    history,
    currentProject,
    error,
    openProject,
    closeProject,
    startService,
    stopService,
    restartService,
    startAll,
    stopAll,
    reloadConfig,
    clearError,
  } = useServices();

  const handleOpenProject = async () => {
    const selected = await open({
      directory: true,
      multiple: false,
      title: "Select project folder",
    });

    if (selected && typeof selected === "string") {
      await openProject(selected);
    }
  };

  const runningCount = services.filter((s) => s.status === "running").length;

  return (
    <div className="h-screen flex flex-col bg-surface">
      <Header
        projectPath={currentProject}
        onOpenProject={handleOpenProject}
        onCloseProject={closeProject}
        onReload={reloadConfig}
        onStartAll={startAll}
        onStopAll={stopAll}
        runningCount={runningCount}
        totalCount={services.length}
      />

      {error && <ErrorBanner message={error} onDismiss={clearError} />}

      <div className="flex-1 flex overflow-hidden">
        {currentProject ? (
          <>
            <ServiceList
              services={services}
              onStart={startService}
              onStop={stopService}
              onRestart={restartService}
            />
            <HistoryPanel history={history} />
          </>
        ) : (
          <EmptyState onOpenProject={handleOpenProject} />
        )}
      </div>
    </div>
  );
}

export default App;
