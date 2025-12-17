#!/usr/bin/env bash
# Process Tracker - Health Check Module
# HTTP and command-based health checks

readonly DEFAULT_HEALTH_TIMEOUT=30
readonly HEALTH_CHECK_INTERVAL=1

# Perform an HTTP health check
# Args: $1 = URL, $2 = timeout (per request)
# Returns: 0 if 2xx response, 1 otherwise
health_check_http() {
    local url="$1"
    local timeout="${2:-5}"

    local http_code
    http_code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout "$timeout" --max-time "$timeout" "$url" 2>/dev/null)

    [[ "$http_code" =~ ^2[0-9][0-9]$ ]]
}

# Perform a command health check
# Args: $1 = command, $2 = timeout
# Returns: exit code of command
health_check_cmd() {
    local cmd="$1"
    local timeout="${2:-5}"

    timeout "$timeout" bash -c "$cmd" >/dev/null 2>&1
}

# Determine health check type and execute
# Args: $1 = health check string (URL or command), $2 = timeout
# Returns: 0 if healthy, 1 if not
health_check() {
    local check="$1"
    local timeout="${2:-5}"

    if [[ "$check" =~ ^https?:// ]]; then
        health_check_http "$check" "$timeout"
    else
        health_check_cmd "$check" "$timeout"
    fi
}

# Wait for health check to pass with retries
# Args: $1 = health check, $2 = total timeout, $3 = interval
# Returns: 0 if passed, EXIT_HEALTH_FAILED if timeout
health_wait() {
    local check="$1"
    local total_timeout="${2:-$DEFAULT_HEALTH_TIMEOUT}"
    local interval="${3:-$HEALTH_CHECK_INTERVAL}"

    local start_time elapsed attempt
    start_time=$(date +%s)
    attempt=0

    display_info "Waiting for health check... (timeout: ${total_timeout}s)"

    while true; do
        ((attempt++))
        elapsed=$(($(date +%s) - start_time))

        if health_check "$check" 5; then
            printf "\r\033[K"  # Clear line
            display_success "Health check passed (${elapsed}s)"
            return 0
        fi

        if [[ $elapsed -ge $total_timeout ]]; then
            printf "\r\033[K"  # Clear line
            display_error "Health check failed after ${total_timeout}s"
            return $EXIT_HEALTH_FAILED
        fi

        # Show progress
        printf "\r${_CYAN}[PT]${_RESET} ℹ️  Health check attempt %d... ❌ (%.0fs remaining)  " "$attempt" "$((total_timeout - elapsed))"

        sleep "$interval"
    done
}

# Update health status in registry
# Args: $1 = service name, $2 = status (healthy|unhealthy|unknown)
health_update_status() {
    local name="$1"
    local status="$2"

    local patch
    patch=$(cat << EOF
{
  "health_status": "$status",
  "last_health_at": "$(timestamp_now)"
}
EOF
)

    registry_update_active "$name" "$patch"
}

# Check health of a running service
# Args: $1 = service name
# Returns: 0 if healthy or no health check, 1 if unhealthy
health_check_service() {
    local name="$1"

    local service
    service=$(registry_get_active "$name")

    if [[ -z "$service" ]]; then
        return $EXIT_NOT_FOUND
    fi

    local health_check_url
    health_check_url=$(echo "$service" | jq -r '.health_check // empty')

    if [[ -z "$health_check_url" ]]; then
        # No health check configured
        return 0
    fi

    if health_check "$health_check_url" 5; then
        health_update_status "$name" "healthy"
        return 0
    else
        health_update_status "$name" "unhealthy"
        return 1
    fi
}
