# Process Tracker - User Guide

Desktop app to manage your local development services.

## Installation

### Option 1: AppImage (Recommended)
```bash
# Make executable
chmod +x ~/projects/perso/process-tracker/src-tauri/target/release/bundle/appimage/"Process Tracker_1.0.0_amd64.AppImage"

# Create symlink for easy access
sudo ln -sf ~/projects/perso/process-tracker/src-tauri/target/release/bundle/appimage/"Process Tracker_1.0.0_amd64.AppImage" /usr/local/bin/process-tracker
```

### Option 2: Debian Package
```bash
sudo dpkg -i ~/projects/perso/process-tracker/src-tauri/target/release/bundle/deb/"Process Tracker_1.0.0_amd64.deb"
```

## Quick Start

### 1. Create a `.ptrc` file in your project root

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
    },
    {
      "name": "database",
      "command": "docker compose up postgres",
      "port": 5432
    }
  ]
}
```

### 2. Launch Process Tracker

```bash
process-tracker
```

Or run the AppImage directly:
```bash
./src-tauri/target/release/bundle/appimage/"Process Tracker_1.0.0_amd64.AppImage"
```

### 3. Open your project

1. Click **"Open Project"** button
2. Navigate to your project folder containing `.ptrc`
3. All configured services will appear

## Features

### Service Management
- **Start** - Launch a stopped service
- **Stop** - Kill a running service (SIGTERM then SIGKILL)
- **Restart** - Stop then start a service
- **Start All** - Start all stopped services
- **Stop All** - Stop all running services

### Service Status
- 🟢 **Running** - Service is active
- ⚪ **Stopped** - Service is not running
- 🟡 **Starting** - Service is launching
- 🔴 **Error** - Service failed to start

### Health Checks
Define HTTP endpoints to verify service health:
```json
{
  "name": "api",
  "command": "npm start",
  "port": 8080,
  "health_check": "http://localhost:8080/api/health"
}
```

### History Panel
View recent actions (start, stop, restart, errors) with timestamps.

## Configuration Reference

### Service Fields

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `name` | string | ✅ | Unique service identifier |
| `command` | string | ✅ | Shell command to run |
| `working_dir` | string | ❌ | Working directory (relative to project) |
| `port` | number | ❌ | Port number for status display |
| `health_check` | string | ❌ | HTTP URL to check service health |
| `env` | object | ❌ | Environment variables |
| `depends_on` | string[] | ❌ | Services that must start first |
| `auto_restart` | boolean | ❌ | Auto-restart on crash (default: false) |

### Environment Variables

```json
{
  "name": "api",
  "command": "node server.js",
  "env": {
    "NODE_ENV": "development",
    "DATABASE_URL": "postgres://localhost:5432/mydb"
  }
}
```

### Dependencies

Services with `depends_on` will wait for dependencies to start first:
```json
{
  "services": [
    { "name": "db", "command": "docker compose up postgres" },
    { "name": "api", "command": "npm run dev", "depends_on": ["db"] }
  ]
}
```

## Example: HYPE Project

`.ptrc` file for a typical Expo + Backend project:

```json
{
  "name": "hype",
  "services": [
    {
      "name": "postgres",
      "command": "docker compose up -d postgres",
      "port": 5432
    },
    {
      "name": "backend",
      "command": "pnpm dev",
      "working_dir": "./backend",
      "port": 3001,
      "health_check": "http://localhost:3001/api/events/status",
      "depends_on": ["postgres"]
    },
    {
      "name": "expo",
      "command": "pnpm start",
      "working_dir": "./apps/mobile",
      "port": 8081,
      "depends_on": ["backend"]
    }
  ]
}
```

## Keyboard Shortcuts

| Action | Shortcut |
|--------|----------|
| Reload config | Click refresh icon |
| Close project | Click X icon |

## Troubleshooting

### Service won't stop
Process Tracker sends SIGTERM first, then SIGKILL after 5 seconds.

### Health check failing
- Verify the URL is correct
- Check service logs manually
- Ensure the endpoint returns 2xx status

### Config not loading
- Verify `.ptrc` is valid JSON
- Check file permissions
- Ensure file is in project root

## Files

- **Config**: `<project>/.ptrc` - Service definitions
- **Registry**: `<project>/.pt-registry.json` - Runtime state (auto-generated)
