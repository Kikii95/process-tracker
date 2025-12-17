#!/usr/bin/env bash
# Process Tracker - Registry Module
# Manages .pt-registry.json: read/write, lock, active services, history

# Default registry file name
readonly REGISTRY_FILE=".pt-registry.json"
readonly LOCK_FILE=".pt.lock"
readonly LOCK_TIMEOUT=5
readonly HISTORY_LIMIT=100

# Get registry file path for current project
# Returns: absolute path to registry file
registry_path() {
    echo "$(pwd)/$REGISTRY_FILE"
}

# Get lock file path
lock_path() {
    echo "$(pwd)/$LOCK_FILE"
}

# Initialize registry if it doesn't exist
# Creates empty registry with version and project name
registry_init() {
    local registry_file
    registry_file=$(registry_path)

    if [[ ! -f "$registry_file" ]]; then
        local project_name
        project_name=$(basename "$(pwd)")

        cat > "$registry_file" << EOF
{
  "version": "1.0",
  "project": "$project_name",
  "created_at": "$(timestamp_now)",
  "updated_at": "$(timestamp_now)",
  "active": [],
  "history": []
}
EOF
        debug "Registry initialized at $registry_file"
    fi
}

# Read the entire registry
# Returns: JSON content
registry_read() {
    local registry_file
    registry_file=$(registry_path)

    if [[ -f "$registry_file" ]]; then
        cat "$registry_file"
    else
        registry_init
        cat "$registry_file"
    fi
}

# Write to registry (internal, use with lock)
# Args: $1 = JSON content
_registry_write() {
    local content="$1"
    local registry_file
    registry_file=$(registry_path)

    # Update timestamp
    content=$(echo "$content" | jq --arg ts "$(timestamp_now)" '.updated_at = $ts')

    # Write to temp file first, then move (atomic)
    local temp_file="${registry_file}.tmp"
    echo "$content" | jq . > "$temp_file"
    mv "$temp_file" "$registry_file"
}

# Acquire lock for registry writes
# Returns: 0 if acquired, EXIT_LOCK_FAILED if timeout
registry_lock() {
    local lock_file
    lock_file=$(lock_path)
    local start_time
    start_time=$(date +%s)

    while true; do
        # Try to create lock file
        if (set -o noclobber; echo "$$" > "$lock_file") 2>/dev/null; then
            # Got the lock
            local lock_content
            lock_content=$(cat << EOF
{
  "pid": $$,
  "command": "${PT_COMMAND:-pt}",
  "locked_at": "$(timestamp_now)"
}
EOF
)
            echo "$lock_content" > "$lock_file"
            debug "Lock acquired"
            return 0
        fi

        # Lock exists, check if stale
        if [[ -f "$lock_file" ]]; then
            local lock_pid
            lock_pid=$(jq -r '.pid // empty' "$lock_file" 2>/dev/null || cat "$lock_file" 2>/dev/null)

            if [[ -n "$lock_pid" ]] && ! kill -0 "$lock_pid" 2>/dev/null; then
                # Stale lock, remove it
                rm -f "$lock_file"
                debug "Removed stale lock (PID $lock_pid dead)"
                continue
            fi
        fi

        # Check timeout
        local elapsed=$(($(date +%s) - start_time))
        if [[ $elapsed -ge $LOCK_TIMEOUT ]]; then
            display_error "Could not acquire lock (timeout after ${LOCK_TIMEOUT}s)"
            display_hint "Another PT process may be running. Check: cat $lock_file"
            return $EXIT_LOCK_FAILED
        fi

        # Wait and retry
        sleep 0.1
    done
}

# Release lock
registry_unlock() {
    local lock_file
    lock_file=$(lock_path)
    rm -f "$lock_file"
    debug "Lock released"
}

# Get a service from active list by name
# Args: $1 = service name
# Returns: JSON object or empty
registry_get_active() {
    local name="$1"
    registry_read | jq -r --arg name "$name" '.active[] | select(.name == $name) // empty'
}

# List all active services
# Returns: JSON array
registry_list_active() {
    registry_read | jq '.active'
}

# Count active services
# Returns: number
registry_count_active() {
    registry_read | jq '.active | length'
}

# Add a service to active list
# Args: $1 = service JSON object
registry_add_active() {
    local service="$1"

    registry_lock || return $?

    local registry
    registry=$(registry_read)

    # Add to active array
    registry=$(echo "$registry" | jq --argjson svc "$service" '.active += [$svc]')

    _registry_write "$registry"
    registry_unlock

    debug "Added service to registry: $(echo "$service" | jq -r '.name')"
}

# Remove a service from active list by name
# Args: $1 = service name
# Returns: the removed service JSON or empty
registry_remove_active() {
    local name="$1"

    registry_lock || return $?

    local registry
    registry=$(registry_read)

    # Get the service before removing
    local service
    service=$(echo "$registry" | jq -r --arg name "$name" '.active[] | select(.name == $name) // empty')

    # Remove from active
    registry=$(echo "$registry" | jq --arg name "$name" '.active = [.active[] | select(.name != $name)]')

    _registry_write "$registry"
    registry_unlock

    echo "$service"
}

# Move a service from active to history
# Args: $1 = service name, $2 = stop_type, $3 = stop_reason
registry_move_to_history() {
    local name="$1"
    local stop_type="${2:-manual}"
    local stop_reason="${3:-User requested}"

    registry_lock || return $?

    local registry
    registry=$(registry_read)

    # Get the service
    local service
    service=$(echo "$registry" | jq -r --arg name "$name" '.active[] | select(.name == $name) // empty')

    if [[ -z "$service" ]]; then
        registry_unlock
        return $EXIT_NOT_FOUND
    fi

    # Calculate duration
    local started_at
    started_at=$(echo "$service" | jq -r '.started_at')
    local duration_secs
    duration_secs=$(duration_seconds "$started_at")
    local duration_human_str
    duration_human_str=$(duration_human "$duration_secs")

    # Create history entry
    local history_entry
    history_entry=$(echo "$service" | jq \
        --arg stopped_at "$(timestamp_now)" \
        --arg stop_type "$stop_type" \
        --arg stop_reason "$stop_reason" \
        --argjson duration_seconds "$duration_secs" \
        --arg duration_human "$duration_human_str" \
        '. + {
            stopped_at: $stopped_at,
            stop_type: $stop_type,
            stop_reason: $stop_reason,
            duration_seconds: $duration_seconds,
            duration_human: $duration_human
        }')

    # Remove from active, add to history
    registry=$(echo "$registry" | jq --arg name "$name" '.active = [.active[] | select(.name != $name)]')
    registry=$(echo "$registry" | jq --argjson entry "$history_entry" '.history = [$entry] + .history')

    # Trim history if needed
    registry=$(echo "$registry" | jq --argjson limit "$HISTORY_LIMIT" '.history = .history[:$limit]')

    _registry_write "$registry"
    registry_unlock

    echo "$duration_human_str"
}

# Update a service in active list
# Args: $1 = service name, $2 = JSON patch object
registry_update_active() {
    local name="$1"
    local patch="$2"

    registry_lock || return $?

    local registry
    registry=$(registry_read)

    # Update the service
    registry=$(echo "$registry" | jq --arg name "$name" --argjson patch "$patch" \
        '.active = [.active[] | if .name == $name then . + $patch else . end]')

    _registry_write "$registry"
    registry_unlock
}

# Check and clean crashed services (PID no longer exists)
# Returns: array of crashed service names
registry_clean_crashed() {
    local registry
    registry=$(registry_read)

    local crashed=()
    local active_services
    active_services=$(echo "$registry" | jq -c '.active[]')

    while IFS= read -r service; do
        [[ -z "$service" ]] && continue

        local name pid
        name=$(echo "$service" | jq -r '.name')
        pid=$(echo "$service" | jq -r '.pid')

        if ! process_exists "$pid"; then
            crashed+=("$name")
            registry_move_to_history "$name" "crash" "Process not found (PID $pid no longer exists)"
            display_warning "Detected crashed service: $name (PID $pid)"
        fi
    done <<< "$active_services"

    if [[ ${#crashed[@]} -gt 0 ]]; then
        printf '%s\n' "${crashed[@]}"
    fi
}

# Get history entries
# Args: $1 = limit (optional, default: 20)
# Returns: JSON array
registry_get_history() {
    local limit="${1:-20}"
    registry_read | jq --argjson limit "$limit" '.history[:$limit]'
}

# Clear history
registry_clear_history() {
    registry_lock || return $?

    local registry
    registry=$(registry_read)
    registry=$(echo "$registry" | jq '.history = []')

    _registry_write "$registry"
    registry_unlock
}
