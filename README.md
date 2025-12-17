# Process Tracker (pt)

> Lightweight CLI process manager for local development

## Problem

When developing with multiple services (backend, frontend, database, etc.), you often face:
- 🔴 **Duplicate processes** — Starting a service that's already running
- 🔴 **Port conflicts** — "Port already in use" errors
- 🔴 **No visibility** — What's running? What crashed?
- 🔴 **Inconsistent commands** — Different devs start services differently

## Solution

**Process Tracker** unifies all of this with a simple CLI:

```bash
pt start backend          # Start a service
pt start all              # Start all services in a group
pt status                 # See what's running
pt stop --all             # Stop everything
pt logs backend -f        # Watch logs
```

## Features

- ✅ **Duplicate detection** — Refuses to start if already running
- ✅ **Port checking** — Detects occupied ports before starting
- ✅ **Health checks** — Waits for HTTP endpoint to respond
- ✅ **Service groups** — Start multiple services with one command
- ✅ **History tracking** — Records all stops and crashes
- ✅ **Crash detection** — Detects dead processes on status check
- ✅ **JSON config** — Define services once in `.ptrc`

## Installation

### Prerequisites

```bash
# Ubuntu/Debian
sudo apt install jq lsof curl
```

### Install

```bash
# Clone
git clone https://github.com/YOUR_USER/process-tracker.git ~/projects/perso/process-tracker

# Make executable
chmod +x ~/projects/perso/process-tracker/pt.sh
chmod +x ~/projects/perso/process-tracker/lib/*.sh

# Create global symlink
sudo ln -sf ~/projects/perso/process-tracker/pt.sh /usr/local/bin/pt

# Verify
pt --version
pt doctor
```

## Quick Start

### Without config (ad-hoc)

```bash
cd ~/my-project

# Start a service
pt start backend --cmd "npm run dev" --port 3000

# Check status
pt status

# Stop
pt stop backend
```

### With config (recommended)

Create `.ptrc` in your project root:

```json
{
  "version": "1.0",
  "project": "my-app",
  "services": {
    "backend": {
      "cmd": "npm run dev",
      "port": 3000,
      "cwd": "./backend",
      "health_check": "http://localhost:3000/health"
    },
    "frontend": {
      "cmd": "npm start",
      "port": 3001,
      "cwd": "./frontend"
    }
  },
  "groups": {
    "all": ["backend", "frontend"]
  }
}
```

Then:

```bash
pt start all        # Starts backend, then frontend
pt status           # Shows both services
pt restart backend  # Restart just backend
pt stop --all       # Stop everything
```

## Commands

| Command | Description |
|---------|-------------|
| `pt start <name>` | Start a service |
| `pt stop <name>` | Stop a service |
| `pt stop --all` | Stop all services |
| `pt restart <name>` | Restart a service |
| `pt status` | Show active services |
| `pt check <name>` | Check if running (for scripts) |
| `pt logs <name> -f` | Follow service logs |
| `pt init` | Create `.ptrc` template |
| `pt doctor` | Check environment |
| `pt history` | Show stopped/crashed services |
| `pt clean` | Clean stale entries |

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | Success |
| 1 | General error |
| 2 | Service already running |
| 3 | Service not found |
| 4 | Port in use |
| 5 | Health check failed |
| 6 | Config error |

## Files

| File | Location | Description |
|------|----------|-------------|
| `.ptrc` | Project root | Service configuration |
| `.pt-registry.json` | Project root | Runtime state (gitignored) |
| `.pt.lock` | Project root | Lock file for writes |

## License

MIT
