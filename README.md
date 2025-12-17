# Process Tracker

> Desktop application to manage local development services

![Process Tracker](https://img.shields.io/badge/Tauri-2.0-blue) ![License](https://img.shields.io/badge/license-MIT-green)

## The Problem

When developing with multiple services (backend, frontend, database, etc.), you often face:
- 🔴 **Duplicate processes** — Starting a service that's already running
- 🔴 **Port conflicts** — "Port already in use" errors
- 🔴 **No visibility** — What's running? What crashed?
- 🔴 **Inconsistent commands** — Different devs start services differently

## The Solution

**Process Tracker** provides a desktop GUI to manage all your dev services:

- ✅ Start/Stop/Restart services with one click
- ✅ See status of all services at a glance
- ✅ Health checks for HTTP endpoints
- ✅ Service dependencies (start in order)
- ✅ History tracking
- ✅ Works with WSL projects from Windows!

## Installation

### Windows

Download from [Releases](https://github.com/Kikii95/process-tracker/releases):
- `Process.Tracker_x.x.x_x64-setup.exe`

### Linux

Download from [Releases](https://github.com/Kikii95/process-tracker/releases):
- `.AppImage` — Run anywhere
- `.deb` — Debian/Ubuntu package

```bash
# AppImage
chmod +x Process*.AppImage
./Process*.AppImage

# Deb
sudo dpkg -i Process*.deb
process-tracker
```

## Quick Start

### 1. Create `.ptrc` in your project

```json
{
  "version": "1.0",
  "project": "my-project",
  "services": {
    "backend": {
      "cmd": "npm run dev",
      "port": 3001,
      "cwd": "./backend",
      "log": "/tmp/backend.log",
      "health_check": "http://localhost:3001/health",
      "health_timeout": 30,
      "env": {
        "NODE_ENV": "development"
      }
    },
    "frontend": {
      "cmd": "npm start",
      "port": 3000,
      "cwd": "./frontend",
      "depends_on": ["backend"]
    }
  },
  "groups": {
    "all": ["backend", "frontend"]
  },
  "defaults": {
    "log_dir": "/tmp",
    "health_timeout": 30,
    "stop_timeout": 10
  }
}
```

### 2. Open Process Tracker

1. Click **Open Project**
2. Select your project folder
3. Click **Start All** 🚀

## WSL Support

**Windows version can manage WSL projects!**

1. Open Project → type `\\wsl$\Ubuntu` in address bar
2. Navigate to your project: `home/user/projects/...`
3. Services run in WSL, ports shared with Windows

## Configuration

### Service Fields

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `cmd` | string | ✅ | Shell command to run |
| `port` | number | ❌ | Port to monitor (external process detection) |
| `cwd` | string | ❌ | Working directory (relative to project) |
| `log` | string | ❌ | Log file path |
| `health_check` | string | ❌ | HTTP URL for health check |
| `health_timeout` | number | ❌ | Timeout in seconds (default: 30) |
| `env` | object | ❌ | Environment variables |
| `depends_on` | string[] | ❌ | Required services |

### Top-Level Fields

| Field | Type | Description |
|-------|------|-------------|
| `version` | string | Config version (e.g. "1.0") |
| `project` | string | Project name |
| `services` | object | Map of service name → config |
| `groups` | object | Named groups of services |
| `defaults` | object | Default values for all services |
| `aliases` | object | Command shortcuts |

### External Process Detection

If a service has a `port` configured and is **not** started by Process Tracker, the app will still detect it as running if the port is in use. This allows monitoring services started externally (scripts, other terminals, etc.).

### Files Created

| File | Description | Git |
|------|-------------|-----|
| `.ptrc` | Service configuration | ✅ Commit |
| `.pt-registry.json` | Runtime state | ❌ Ignore |

## Development

```bash
# Install dependencies
pnpm install

# Dev mode
pnpm tauri dev

# Build
pnpm tauri build
```

## Tech Stack

- **Frontend**: React + TypeScript + Tailwind CSS
- **Backend**: Rust + Tauri 2.0
- **Build**: Vite

## License

MIT
