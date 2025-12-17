#!/usr/bin/env bash
# Process Tracker - Utils Module
# Common utilities: timestamps, duration, JSON validation, logging

# Exit codes
readonly EXIT_SUCCESS=0
readonly EXIT_ERROR=1
readonly EXIT_ALREADY_RUNNING=2
readonly EXIT_NOT_FOUND=3
readonly EXIT_PORT_IN_USE=4
readonly EXIT_HEALTH_FAILED=5
readonly EXIT_CONFIG_ERROR=6
readonly EXIT_LOCK_FAILED=7

# Colors (will be initialized by colors_init)
_COLOR_ENABLED=true
_RED=""
_GREEN=""
_YELLOW=""
_BLUE=""
_CYAN=""
_BOLD=""
_RESET=""

# Initialize colors based on terminal capabilities
colors_init() {
    if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]] && [[ "${PT_NO_COLOR:-}" != "1" ]]; then
        _COLOR_ENABLED=true
        _RED='\033[0;31m'
        _GREEN='\033[0;32m'
        _YELLOW='\033[0;33m'
        _BLUE='\033[0;34m'
        _CYAN='\033[0;36m'
        _BOLD='\033[1m'
        _RESET='\033[0m'
    else
        _COLOR_ENABLED=false
        _RED=""
        _GREEN=""
        _YELLOW=""
        _BLUE=""
        _CYAN=""
        _BOLD=""
        _RESET=""
    fi
}

# Disable colors
colors_disable() {
    _COLOR_ENABLED=false
    _RED=""
    _GREEN=""
    _YELLOW=""
    _BLUE=""
    _CYAN=""
    _BOLD=""
    _RESET=""
}

# Color helper functions
color_red()    { echo -e "${_RED}$*${_RESET}"; }
color_green()  { echo -e "${_GREEN}$*${_RESET}"; }
color_yellow() { echo -e "${_YELLOW}$*${_RESET}"; }
color_blue()   { echo -e "${_BLUE}$*${_RESET}"; }
color_cyan()   { echo -e "${_CYAN}$*${_RESET}"; }
color_bold()   { echo -e "${_BOLD}$*${_RESET}"; }

# Display formatted messages
display_success() { echo -e "${_GREEN}[PT]${_RESET} ✅ $*"; }
display_error()   { echo -e "${_RED}[PT]${_RESET} ❌ $*" >&2; }
display_warning() { echo -e "${_YELLOW}[PT]${_RESET} ⚠️  $*"; }
display_info()    { echo -e "${_CYAN}[PT]${_RESET} ℹ️  $*"; }
display_hint()    { echo -e "${_BLUE}[PT]${_RESET} 💡 $*"; }

# Get current timestamp in ISO 8601 format
# Returns: 2025-12-17T10:30:00Z
timestamp_now() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

# Get current timestamp for display
# Returns: 2025-12-17 10:30:00
timestamp_display() {
    date +"%Y-%m-%d %H:%M:%S"
}

# Convert seconds to human-readable duration
# Args: $1 = seconds
# Returns: "2h15m" or "45s" or "3d2h"
duration_human() {
    local seconds="${1:-0}"
    local days=$((seconds / 86400))
    local hours=$(((seconds % 86400) / 3600))
    local minutes=$(((seconds % 3600) / 60))
    local secs=$((seconds % 60))

    local result=""

    if [[ $days -gt 0 ]]; then
        result="${days}d"
        [[ $hours -gt 0 ]] && result="${result}${hours}h"
    elif [[ $hours -gt 0 ]]; then
        result="${hours}h"
        [[ $minutes -gt 0 ]] && result="${result}${minutes}m"
    elif [[ $minutes -gt 0 ]]; then
        result="${minutes}m"
        [[ $secs -gt 0 ]] && result="${result}${secs}s"
    else
        result="${secs}s"
    fi

    echo "$result"
}

# Calculate seconds between two ISO timestamps
# Args: $1 = start (ISO), $2 = end (ISO, optional - defaults to now)
# Returns: seconds
duration_seconds() {
    local start="$1"
    local end="${2:-$(timestamp_now)}"

    local start_epoch end_epoch
    start_epoch=$(date -d "$start" +%s 2>/dev/null || echo "0")
    end_epoch=$(date -d "$end" +%s 2>/dev/null || date +%s)

    echo $((end_epoch - start_epoch))
}

# Validate JSON string
# Args: $1 = json string
# Returns: 0 if valid, 1 if invalid
json_validate() {
    local json="$1"
    echo "$json" | jq . >/dev/null 2>&1
}

# Validate JSON file
# Args: $1 = file path
# Returns: 0 if valid, 1 if invalid
json_validate_file() {
    local file="$1"
    [[ -f "$file" ]] && jq . "$file" >/dev/null 2>&1
}

# Resolve relative path to absolute
# Args: $1 = path, $2 = base (default: pwd)
# Returns: absolute path
path_resolve() {
    local path="$1"
    local base="${2:-$(pwd)}"

    if [[ "$path" = /* ]]; then
        # Already absolute
        echo "$path"
    elif [[ "$path" = ~* ]]; then
        # Home-relative
        echo "${path/#\~/$HOME}"
    else
        # Relative to base
        echo "$base/$path"
    fi
}

# Check if a command exists
# Args: $1 = command name
# Returns: 0 if exists, 1 if not
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check if a process exists by PID
# Args: $1 = PID
# Returns: 0 if exists, 1 if not
process_exists() {
    local pid="$1"
    [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

# Get PID using a specific port
# Args: $1 = port
# Returns: PID or empty string
port_get_pid() {
    local port="$1"
    lsof -ti :"$port" 2>/dev/null | head -1
}

# Check if port is in use
# Args: $1 = port
# Returns: 0 if in use, 1 if free
port_in_use() {
    local port="$1"
    lsof -ti :"$port" >/dev/null 2>&1
}

# Internal PT logging (to ~/.pt/pt.log)
pt_log() {
    local level="$1"
    local message="$2"
    local log_dir="$HOME/.pt"
    local log_file="$log_dir/pt.log"

    [[ -d "$log_dir" ]] || mkdir -p "$log_dir"

    echo "[$(timestamp_display)] [$level] $message" >> "$log_file"
}

# Verbose output (only if PT_VERBOSE is set)
verbose() {
    [[ "${PT_VERBOSE:-}" == "1" ]] && display_info "$*"
    return 0
}

# Debug output (only if PT_DEBUG is set)
debug() {
    [[ "${PT_DEBUG:-}" == "1" ]] && echo -e "${_CYAN}[DEBUG]${_RESET} $*" >&2
    return 0
}

# Initialize colors on source
colors_init
