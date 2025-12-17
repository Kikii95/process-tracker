#!/usr/bin/env bash
#
# Process Tracker (pt) - Lightweight process manager for local development
# https://github.com/kiki/process-tracker
#
set -euo pipefail

# Version
readonly PT_VERSION="1.0.0"

# Paths - resolve symlinks to get real path
_SCRIPT_PATH="${BASH_SOURCE[0]}"
while [[ -L "$_SCRIPT_PATH" ]]; do
    _SCRIPT_DIR="$(cd -P "$(dirname "$_SCRIPT_PATH")" && pwd)"
    _SCRIPT_PATH="$(readlink "$_SCRIPT_PATH")"
    [[ "$_SCRIPT_PATH" != /* ]] && _SCRIPT_PATH="$_SCRIPT_DIR/$_SCRIPT_PATH"
done
PT_ROOT="$(cd -P "$(dirname "$_SCRIPT_PATH")" && pwd)"
readonly PT_ROOT
readonly PT_LIB="$PT_ROOT/lib"
unset _SCRIPT_PATH _SCRIPT_DIR

# Export for subprocesses
export PT_COMMAND="${0##*/}"

# Load modules in order (dependencies first)
source "$PT_LIB/utils.sh"
source "$PT_LIB/config.sh"
source "$PT_LIB/registry.sh"
source "$PT_LIB/health.sh"
source "$PT_LIB/process.sh"
source "$PT_LIB/display.sh"

# ============================================================================
# Command implementations
# ============================================================================

# pt start <name> [options]
cmd_start() {
    local name=""
    local cmd_arg=""
    local port_arg=""
    local cwd_arg=""
    local log_arg=""
    local health_arg=""
    local health_timeout_arg=""
    local force=false
    local no_health=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --cmd|-c)      cmd_arg="$2"; shift 2 ;;
            --port|-p)     port_arg="$2"; shift 2 ;;
            --cwd|-d)      cwd_arg="$2"; shift 2 ;;
            --log|-l)      log_arg="$2"; shift 2 ;;
            --health|-H)   health_arg="$2"; shift 2 ;;
            --health-timeout|-t) health_timeout_arg="$2"; shift 2 ;;
            --force|-f)    force=true; shift ;;
            --no-health)   no_health=true; shift ;;
            -*)            display_error "Unknown option: $1"; return 1 ;;
            *)
                if [[ -z "$name" ]]; then
                    name="$1"
                else
                    display_error "Unexpected argument: $1"
                    return 1
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$name" ]]; then
        display_error "Service name required"
        display_hint "Usage: pt start <name> [--cmd <command>] [--port <port>]"
        return 1
    fi

    # Load config
    config_load || return $?

    # Check if it's a group
    local target_type
    target_type=$(config_resolve_target "$name")

    if [[ "$target_type" == "group" ]]; then
        # Start group
        local services
        services=$(config_get_group "$name")
        local count
        count=$(echo "$services" | wc -l)

        display_info "Starting group '$name' ($count services)..."

        local idx=0
        local failed=false
        while IFS= read -r svc_name; do
            [[ -z "$svc_name" ]] && continue
            ((idx++))

            echo -e "${_CYAN}[PT]${_RESET} [$idx/$count] Starting '$svc_name'..."

            if ! cmd_start "$svc_name"; then
                failed=true
                display_error "Failed to start '$svc_name'"
                # Rollback: stop already started services
                display_warning "Stopping already started services..."
                cmd_stop --all 2>/dev/null || true
                break
            fi
        done <<< "$services"

        if [[ "$failed" == "true" ]]; then
            display_error "Group '$name' failed to start"
            return 1
        fi

        display_success "Group '$name' started successfully"
        return 0
    fi

    # Single service
    # Get config for service (if exists)
    local service_config
    service_config=$(config_build_service "$name" "$cwd_arg" "$port_arg" "$log_arg" "$cmd_arg")

    # Extract values (CLI overrides config)
    local cmd cwd port log_file health_check health_timeout

    cmd="${cmd_arg:-$(echo "$service_config" | jq -r '.cmd // empty')}"
    cwd="${cwd_arg:-$(echo "$service_config" | jq -r '.cwd // "."')}"
    port="${port_arg:-$(echo "$service_config" | jq -r '.port // empty')}"
    log_file="${log_arg:-$(echo "$service_config" | jq -r '.log // empty')}"
    health_check="${health_arg:-$(echo "$service_config" | jq -r '.health_check // empty')}"
    health_timeout="${health_timeout_arg:-$(echo "$service_config" | jq -r '.health_timeout // "30"')}"

    # Default log file if not set
    [[ -z "$log_file" ]] && log_file="/tmp/pt-${name}.log"

    # Validate
    if [[ -z "$cmd" ]]; then
        display_error "No command specified for '$name'"
        display_hint "Use --cmd or define in .ptrc"
        return 1
    fi

    # Force: stop first if running
    if [[ "$force" == "true" ]]; then
        local existing
        existing=$(registry_get_active "$name")
        if [[ -n "$existing" ]]; then
            display_warning "Service '$name' is running, forcing restart..."
            cmd_stop "$name" --force 2>/dev/null || true
            sleep 0.5
        fi
    fi

    # Start the service
    display_info "Starting '$name'..."

    local pid
    pid=$(do_start_service "$name" "$cmd" "$cwd" "$port" "$log_file")
    local start_result=$?

    if [[ $start_result -ne 0 ]]; then
        return $start_result
    fi

    display_success "Service '$name' started (PID: $pid${port:+, port: $port})"

    # Health check if configured and not disabled
    if [[ -n "$health_check" ]] && [[ "$no_health" != "true" ]]; then
        if health_wait "$health_check" "$health_timeout"; then
            health_update_status "$name" "healthy"
            # Add health check URL to registry
            registry_update_active "$name" "{\"health_check\": \"$health_check\"}"
        else
            health_update_status "$name" "unhealthy"
            display_warning "Service started but health check failed"
            display_hint "Check logs: pt logs $name"
            return $EXIT_HEALTH_FAILED
        fi
    fi

    return 0
}

# pt stop <name> [options]
cmd_stop() {
    local name=""
    local stop_all=false
    local force=false
    local timeout=10

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --all|-a)      stop_all=true; shift ;;
            --force|-f)    force=true; shift ;;
            --timeout|-t)  timeout="$2"; shift 2 ;;
            -*)            display_error "Unknown option: $1"; return 1 ;;
            *)
                if [[ -z "$name" ]]; then
                    name="$1"
                else
                    display_error "Unexpected argument: $1"
                    return 1
                fi
                shift
                ;;
        esac
    done

    config_load || return $?

    if [[ "$stop_all" == "true" ]]; then
        # Stop all active services
        local active_services
        active_services=$(registry_list_active | jq -r '.[].name')

        if [[ -z "$active_services" ]]; then
            display_info "No active services to stop"
            return 0
        fi

        local count
        count=$(echo "$active_services" | wc -l)
        display_info "Stopping all services ($count)..."

        local idx=0
        while IFS= read -r svc_name; do
            [[ -z "$svc_name" ]] && continue
            ((idx++))
            echo -e "${_CYAN}[PT]${_RESET} [$idx/$count] Stopping '$svc_name'..."

            local force_flag=0
            [[ "$force" == "true" ]] && force_flag=1

            do_stop_service "$svc_name" "$force_flag" "$timeout" || true
        done <<< "$active_services"

        display_success "All services stopped"
        return 0
    fi

    # Check if it's a group
    if [[ -n "$name" ]]; then
        local target_type
        target_type=$(config_resolve_target "$name")

        if [[ "$target_type" == "group" ]]; then
            # Stop group (in reverse order)
            local services
            services=$(config_get_group "$name" | tac)
            local count
            count=$(echo "$services" | wc -l)

            display_info "Stopping group '$name' ($count services)..."

            local idx=0
            while IFS= read -r svc_name; do
                [[ -z "$svc_name" ]] && continue
                ((idx++))
                echo -e "${_CYAN}[PT]${_RESET} [$idx/$count] Stopping '$svc_name'..."

                local force_flag=0
                [[ "$force" == "true" ]] && force_flag=1

                do_stop_service "$svc_name" "$force_flag" "$timeout" || true
            done <<< "$services"

            display_success "Group '$name' stopped"
            return 0
        fi
    fi

    if [[ -z "$name" ]]; then
        display_error "Service name required (or use --all)"
        return 1
    fi

    # Stop single service
    local force_flag=0
    [[ "$force" == "true" ]] && force_flag=1

    do_stop_service "$name" "$force_flag" "$timeout"
}

# pt restart <name>
cmd_restart() {
    local name="$1"

    if [[ -z "$name" ]]; then
        display_error "Service name required"
        return 1
    fi

    config_load || return $?

    # Check if it's a group
    local target_type
    target_type=$(config_resolve_target "$name")

    if [[ "$target_type" == "group" ]]; then
        display_info "Restarting group '$name'..."
        cmd_stop "$name" || true
        sleep 0.5
        cmd_start "$name"
        return $?
    fi

    do_restart_service "$name"
}

# pt status [options]
cmd_status() {
    local json_output=false
    local watch_mode=false
    local watch_interval=2

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --json|-j)     json_output=true; shift ;;
            --watch|-w)    watch_mode=true; shift ;;
            --interval|-i) watch_interval="$2"; shift 2 ;;
            *)             shift ;;
        esac
    done

    config_load 2>/dev/null || true

    if [[ "$watch_mode" == "true" ]]; then
        while true; do
            clear
            if [[ "$json_output" == "true" ]]; then
                display_status --json
            else
                display_status
            fi
            echo ""
            echo -e "${_CYAN}Refreshing every ${watch_interval}s... Press Ctrl+C to stop${_RESET}"
            sleep "$watch_interval"
        done
    else
        if [[ "$json_output" == "true" ]]; then
            display_status --json
        else
            display_status
        fi
    fi
}

# pt check <name>
cmd_check() {
    local name="$1"

    if [[ -z "$name" ]]; then
        display_error "Service name required"
        return 1
    fi

    do_check_service "$name"
}

# pt logs <name> [options]
cmd_logs() {
    local name=""
    local follow=false
    local lines=50

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --follow|-f)  follow=true; shift ;;
            --lines|-n)   lines="$2"; shift 2 ;;
            -*)           display_error "Unknown option: $1"; return 1 ;;
            *)
                if [[ -z "$name" ]]; then
                    name="$1"
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$name" ]]; then
        display_error "Service name required"
        return 1
    fi

    # Get log file from registry or config
    local log_file=""

    # Try registry first
    local service
    service=$(registry_get_active "$name")
    if [[ -n "$service" ]]; then
        log_file=$(echo "$service" | jq -r '.log_file // empty')
    fi

    # Fall back to config
    if [[ -z "$log_file" ]]; then
        config_load 2>/dev/null || true
        local svc_config
        svc_config=$(config_get_service "$name")
        if [[ -n "$svc_config" ]]; then
            log_file=$(echo "$svc_config" | jq -r '.log // empty')
        fi
    fi

    # Default
    [[ -z "$log_file" ]] && log_file="/tmp/pt-${name}.log"

    if [[ ! -f "$log_file" ]]; then
        display_error "Log file not found: $log_file"
        return 1
    fi

    if [[ "$follow" == "true" ]]; then
        tail -n "$lines" -f "$log_file"
    else
        tail -n "$lines" "$log_file"
    fi
}

# pt init
cmd_init() {
    local force=false
    local project_name=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --force|-f)  force=true; shift ;;
            --name|-n)   project_name="$2"; shift 2 ;;
            *)           shift ;;
        esac
    done

    local config_file
    config_file=$(config_path)

    if [[ -f "$config_file" ]] && [[ "$force" != "true" ]]; then
        display_error "Config file already exists: $config_file"
        display_hint "Use --force to overwrite"
        return 1
    fi

    [[ -z "$project_name" ]] && project_name=$(basename "$(pwd)")

    cat > "$config_file" << EOF
{
  "version": "1.0",
  "project": "$project_name",
  "services": {
    "example": {
      "cmd": "echo 'Hello from example'",
      "port": 3000,
      "cwd": ".",
      "health_check": "http://localhost:3000/health"
    }
  },
  "groups": {
    "all": ["example"]
  },
  "defaults": {
    "log_dir": "/tmp",
    "health_timeout": 30,
    "stop_timeout": 10
  }
}
EOF

    display_success "Created $config_file"
    display_hint "Edit it to add your services"
}

# pt doctor
cmd_doctor() {
    config_load 2>/dev/null || true
    display_doctor
}

# pt history
cmd_history() {
    local limit=20
    local json_output=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --limit|-n)  limit="$2"; shift 2 ;;
            --json|-j)   json_output=true; shift ;;
            *)           shift ;;
        esac
    done

    if [[ "$json_output" == "true" ]]; then
        registry_get_history "$limit"
    else
        display_history "$limit"
    fi
}

# pt clean
cmd_clean() {
    local clean_history=false
    local keep=100

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --history|-H)  clean_history=true; shift ;;
            --keep|-k)     keep="$2"; shift 2 ;;
            *)             shift ;;
        esac
    done

    # Clean crashed services
    display_info "Checking for crashed services..."
    local crashed
    crashed=$(registry_clean_crashed)

    if [[ -n "$crashed" ]]; then
        display_success "Cleaned $(echo "$crashed" | wc -l) crashed services"
    else
        display_info "No crashed services found"
    fi

    # Clean history if requested
    if [[ "$clean_history" == "true" ]]; then
        display_info "Cleaning history (keeping last $keep entries)..."
        registry_clear_history
        display_success "History cleared"
    fi
}

# ============================================================================
# Main entry point
# ============================================================================

main() {
    local command="${1:-}"
    shift || true

    # Handle global options before command
    case "$command" in
        --help|-h)
            display_help
            exit 0
            ;;
        --version|-v)
            display_version
            exit 0
            ;;
        --no-color)
            colors_disable
            command="${1:-}"
            shift || true
            ;;
    esac

    # Dispatch to command
    case "$command" in
        start)    cmd_start "$@" ;;
        stop)     cmd_stop "$@" ;;
        restart)  cmd_restart "$@" ;;
        status|ps) cmd_status "$@" ;;
        check)    cmd_check "$@" ;;
        logs|log) cmd_logs "$@" ;;
        init)     cmd_init "$@" ;;
        doctor)   cmd_doctor "$@" ;;
        history)  cmd_history "$@" ;;
        clean)    cmd_clean "$@" ;;
        "")
            display_help
            exit 0
            ;;
        *)
            # Check if it's an alias
            config_load 2>/dev/null || true
            local alias_cmd
            alias_cmd=$(config_get_alias "$command")

            if [[ -n "$alias_cmd" ]]; then
                # Execute alias
                eval "main $alias_cmd $*"
            else
                display_error "Unknown command: $command"
                display_hint "Run 'pt --help' for usage"
                exit 1
            fi
            ;;
    esac
}

# Run
main "$@"
