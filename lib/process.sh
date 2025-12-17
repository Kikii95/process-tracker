#!/usr/bin/env bash
# Process Tracker - Process Module
# Manages process lifecycle: spawn, kill, check

# Spawn a process in background
# Args: $1 = command, $2 = cwd, $3 = log_file, $4 = env vars (optional, KEY=VAL format)
# Returns: PID of spawned process
process_spawn() {
    local cmd="$1"
    local cwd="$2"
    local log_file="$3"
    local env_vars="${4:-}"

    # Ensure log directory exists
    local log_dir
    log_dir=$(dirname "$log_file")
    [[ -d "$log_dir" ]] || mkdir -p "$log_dir"

    # Build the command with environment
    local full_cmd="$cmd"
    if [[ -n "$env_vars" ]]; then
        full_cmd="$env_vars $cmd"
    fi

    # Spawn in background with nohup
    local pid
    cd "$cwd" || return $EXIT_ERROR

    # Use nohup and redirect output to log file
    nohup bash -c "$full_cmd" > "$log_file" 2>&1 &
    pid=$!

    # Return to original directory
    cd - > /dev/null || true

    # Small delay to check if process started successfully
    sleep 0.2

    if process_exists "$pid"; then
        echo "$pid"
        return 0
    else
        return $EXIT_ERROR
    fi
}

# Kill a process by PID
# Args: $1 = PID, $2 = signal (default: TERM), $3 = timeout before SIGKILL (default: 10)
# Returns: 0 if killed, 1 if failed
process_kill() {
    local pid="$1"
    local signal="${2:-TERM}"
    local timeout="${3:-10}"

    if ! process_exists "$pid"; then
        debug "Process $pid already dead"
        return 0
    fi

    # Send signal
    kill -"$signal" "$pid" 2>/dev/null

    if [[ "$signal" == "KILL" ]] || [[ "$signal" == "9" ]]; then
        # SIGKILL is immediate
        sleep 0.2
        return 0
    fi

    # Wait for graceful shutdown
    local waited=0
    while process_exists "$pid" && [[ $waited -lt $timeout ]]; do
        sleep 0.5
        ((waited++)) || true
    done

    # Force kill if still alive
    if process_exists "$pid"; then
        debug "Process $pid didn't stop gracefully, sending SIGKILL"
        kill -KILL "$pid" 2>/dev/null
        sleep 0.2
    fi

    ! process_exists "$pid"
}

# Get process info by PID
# Args: $1 = PID
# Returns: JSON with process info or empty
process_info() {
    local pid="$1"

    if ! process_exists "$pid"; then
        echo ""
        return
    fi

    local cmd
    cmd=$(ps -p "$pid" -o args= 2>/dev/null | head -1)

    local start_time
    start_time=$(ps -p "$pid" -o lstart= 2>/dev/null | head -1)

    cat << EOF
{
  "pid": $pid,
  "command": $(echo "$cmd" | jq -Rs .),
  "start_time": $(echo "$start_time" | jq -Rs .)
}
EOF
}

# Start a service
# Args: $1 = name, $2 = cmd, $3 = cwd, $4 = port (optional), $5 = log_file, $6 = env (optional)
# Returns: 0 success, EXIT_ALREADY_RUNNING, EXIT_PORT_IN_USE, EXIT_ERROR
do_start_service() {
    local name="$1"
    local cmd="$2"
    local cwd="$3"
    local port="${4:-}"
    local log_file="${5:-/tmp/pt-${name}.log}"
    local env_vars="${6:-}"

    # Resolve cwd to absolute path
    cwd=$(path_resolve "$cwd")

    # Check if already running
    local existing
    existing=$(registry_get_active "$name")
    if [[ -n "$existing" ]]; then
        local existing_pid
        existing_pid=$(echo "$existing" | jq -r '.pid')

        if process_exists "$existing_pid"; then
            local started_at duration_str
            started_at=$(echo "$existing" | jq -r '.started_at')
            duration_str=$(duration_human "$(duration_seconds "$started_at")")

            display_error "Service '$name' already running (PID: $existing_pid, started $duration_str ago)"
            display_hint "Use 'pt stop $name' first, or 'pt start $name --force' to restart"
            return $EXIT_ALREADY_RUNNING
        else
            # Stale entry, clean it up
            display_warning "Found stale entry for '$name' (PID $existing_pid no longer exists)"
            registry_move_to_history "$name" "crash" "Process not found on start attempt"
        fi
    fi

    # Check port if specified
    if [[ -n "$port" ]] && port_in_use "$port"; then
        local port_pid
        port_pid=$(port_get_pid "$port")

        # Check if it's one of our tracked services
        local tracked_service
        tracked_service=$(registry_read | jq -r --arg port "$port" '.active[] | select(.port == ($port | tonumber)) | .name // empty')

        if [[ -n "$tracked_service" ]]; then
            display_error "Port $port is in use by '$tracked_service' (PID: $port_pid)"
            display_hint "Stop it first: pt stop $tracked_service"
        else
            display_error "Port $port is in use by PID $port_pid (not tracked by PT)"
            display_hint "Kill it manually: kill $port_pid"
            display_hint "Or find what it is: lsof -i :$port"
        fi
        return $EXIT_PORT_IN_USE
    fi

    # Check if cwd exists
    if [[ ! -d "$cwd" ]]; then
        display_error "Working directory does not exist: $cwd"
        return $EXIT_ERROR
    fi

    # Spawn the process
    verbose "Starting '$name': $cmd (cwd: $cwd)"

    local pid
    pid=$(process_spawn "$cmd" "$cwd" "$log_file" "$env_vars")

    if [[ -z "$pid" ]] || ! process_exists "$pid"; then
        display_error "Failed to start '$name'"
        display_hint "Check logs: cat $log_file"
        return $EXIT_ERROR
    fi

    # Register the service
    local service_json
    service_json=$(cat << EOF
{
  "name": "$name",
  "pid": $pid,
  "command": $(echo "$cmd" | jq -Rs .),
  "cwd": "$cwd",
  "port": ${port:-null},
  "log_file": "$log_file",
  "started_at": "$(timestamp_now)",
  "started_by": "manual",
  "health_status": "unknown"
}
EOF
)

    registry_add_active "$service_json"

    echo "$pid"
    return 0
}

# Stop a service
# Args: $1 = name, $2 = force (optional, 0 or 1), $3 = timeout (optional)
# Returns: 0 success, EXIT_NOT_FOUND
do_stop_service() {
    local name="$1"
    local force="${2:-0}"
    local timeout="${3:-10}"

    local service
    service=$(registry_get_active "$name")

    if [[ -z "$service" ]]; then
        display_error "Service '$name' not found"
        return $EXIT_NOT_FOUND
    fi

    local pid
    pid=$(echo "$service" | jq -r '.pid')

    if ! process_exists "$pid"; then
        display_warning "Service '$name' was not running (PID $pid already dead)"
        registry_move_to_history "$name" "crash" "Process already dead on stop"
        return 0
    fi

    verbose "Stopping '$name' (PID: $pid)"

    local signal="TERM"
    [[ "$force" == "1" ]] && signal="KILL"

    if process_kill "$pid" "$signal" "$timeout"; then
        local duration_str
        duration_str=$(registry_move_to_history "$name" "manual" "User requested")
        display_success "Service '$name' stopped"
        display_info "Runtime: $duration_str"
        return 0
    else
        display_error "Failed to stop '$name' (PID: $pid)"
        return $EXIT_ERROR
    fi
}

# Restart a service (stop + start using registry info)
# Args: $1 = name
do_restart_service() {
    local name="$1"

    local service
    service=$(registry_get_active "$name")

    if [[ -z "$service" ]]; then
        display_error "Service '$name' not found - cannot restart"
        display_hint "Use 'pt start $name' instead"
        return $EXIT_NOT_FOUND
    fi

    # Extract service details for restart
    local cmd cwd port log_file
    cmd=$(echo "$service" | jq -r '.command')
    cwd=$(echo "$service" | jq -r '.cwd')
    port=$(echo "$service" | jq -r '.port // empty')
    log_file=$(echo "$service" | jq -r '.log_file')

    # Stop
    do_stop_service "$name" 0 10 || true

    # Small delay
    sleep 0.5

    # Start with same config
    do_start_service "$name" "$cmd" "$cwd" "$port" "$log_file"
}

# Check if a service is running
# Args: $1 = name
# Returns: 0 if running, EXIT_NOT_FOUND if not
do_check_service() {
    local name="$1"

    local service
    service=$(registry_get_active "$name")

    if [[ -z "$service" ]]; then
        return $EXIT_NOT_FOUND
    fi

    local pid
    pid=$(echo "$service" | jq -r '.pid')

    if process_exists "$pid"; then
        return 0
    else
        # Clean up stale entry
        registry_move_to_history "$name" "crash" "Process not found on check"
        return $EXIT_NOT_FOUND
    fi
}
