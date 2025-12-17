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
  "name": "my-project",
  "services": [
    {
      "name": "backend",
      "command": "npm run dev",
      "working_dir": "./backend",
      "port": 3001,
      "health_check": "http://localhost:3001/health"
    },
    {
      "name": "frontend",
      "command": "npm start",
      "working_dir": "./frontend",
      "port": 3000,
      "depends_on": ["backend"]
    }
  ]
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
| `name` | string | ✅ | Service identifier |
| `command` | string | ✅ | Shell command to run |
| `working_dir` | string | ❌ | Working directory (relative) |
| `port` | number | ❌ | Port for display |
| `health_check` | string | ❌ | HTTP URL for health check |
| `env` | object | ❌ | Environment variables |
| `depends_on` | string[] | ❌ | Required services |
| `auto_restart` | boolean | ❌ | Restart on crash |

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
