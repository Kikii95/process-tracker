#!/usr/bin/env bash
# Process Tracker - Display Module
# Formatted output: tables, status, colors

# Box drawing characters
readonly BOX_TL="╔"
readonly BOX_TR="╗"
readonly BOX_BL="╚"
readonly BOX_BR="╝"
readonly BOX_H="═"
readonly BOX_V="║"
readonly BOX_CROSS="╬"
readonly BOX_T_DOWN="╦"
readonly BOX_T_UP="╩"
readonly BOX_T_RIGHT="╠"
readonly BOX_T_LEFT="╣"
readonly BOX_H_THIN="─"
readonly BOX_V_THIN="│"
readonly BOX_CROSS_THIN="┼"

# Status icons
readonly ICON_RUNNING="✅"
readonly ICON_STOPPED="⏹️"
readonly ICON_CRASHED="💀"
readonly ICON_UNKNOWN="❓"
readonly ICON_HEALTHY="💚"
readonly ICON_UNHEALTHY="❤️‍🩹"

# Draw a horizontal line
# Args: $1 = width, $2 = char (default: ═)
draw_line() {
    local width="$1"
    local char="${2:-$BOX_H}"
    printf '%*s' "$width" '' | tr ' ' "$char"
}

# Pad string to width
# Args: $1 = string, $2 = width, $3 = align (left|right|center)
pad_string() {
    local str="$1"
    local width="$2"
    local align="${3:-left}"

    # Remove ANSI codes for length calculation
    local clean_str
    clean_str=$(echo -e "$str" | sed 's/\x1b\[[0-9;]*m//g')
    local len=${#clean_str}

    if [[ $len -ge $width ]]; then
        echo -n "$str"
        return
    fi

    local padding=$((width - len))

    case "$align" in
        left)
            printf "%s%*s" "$str" "$padding" ""
            ;;
        right)
            printf "%*s%s" "$padding" "" "$str"
            ;;
        center)
            local left=$((padding / 2))
            local right=$((padding - left))
            printf "%*s%s%*s" "$left" "" "$str" "$right" ""
            ;;
    esac
}

# Display status table
# Args: --json for JSON output
display_status() {
    local json_output=false
    [[ "${1:-}" == "--json" ]] && json_output=true

    # Clean crashed services first
    registry_clean_crashed >/dev/null

    local project
    project=$(config_get_project)

    local active_services
    active_services=$(registry_list_active)

    local active_count
    active_count=$(echo "$active_services" | jq 'length')

    local history_count
    history_count=$(registry_read | jq '.history | length')

    if [[ "$json_output" == "true" ]]; then
        # JSON output
        local result
        result=$(cat << EOF
{
  "project": "$project",
  "active": $active_services,
  "summary": {
    "active_count": $active_count,
    "history_count": $history_count
  }
}
EOF
)
        echo "$result" | jq .
        return
    fi

    # Table output
    local col_widths=(12 8 7 10 26)
    local total_width=0
    for w in "${col_widths[@]}"; do
        total_width=$((total_width + w + 3))
    done
    total_width=$((total_width - 1))

    # Header
    echo -e "${BOX_TL}$(draw_line $((total_width)))${BOX_TR}"
    echo -e "${BOX_V}  ${_BOLD}${project}${_RESET} — Process Tracker$(printf '%*s' $((total_width - ${#project} - 22)) '')${BOX_V}"
    echo -e "${BOX_T_RIGHT}$(draw_line $((total_width)))${BOX_T_LEFT}"

    # Column headers
    printf "${BOX_V}  "
    printf "${_BOLD}%-12s${_RESET} ${BOX_V_THIN} " "SERVICE"
    printf "${_BOLD}%-8s${_RESET} ${BOX_V_THIN} " "PID"
    printf "${_BOLD}%-7s${_RESET} ${BOX_V_THIN} " "PORT"
    printf "${_BOLD}%-10s${_RESET} ${BOX_V_THIN} " "UPTIME"
    printf "${_BOLD}%-24s${_RESET}" "STATUS"
    echo -e " ${BOX_V}"

    echo -e "${BOX_T_RIGHT}$(draw_line $((total_width)))${BOX_T_LEFT}"

    # Rows
    if [[ "$active_count" == "0" ]]; then
        printf "${BOX_V}  ${_YELLOW}%-${total_width}s${_RESET}${BOX_V}\n" "No active services"
    else
        echo "$active_services" | jq -c '.[]' | while read -r service; do
            local name pid port started_at health_status
            name=$(echo "$service" | jq -r '.name')
            pid=$(echo "$service" | jq -r '.pid')
            port=$(echo "$service" | jq -r '.port // "-"')
            started_at=$(echo "$service" | jq -r '.started_at')
            health_status=$(echo "$service" | jq -r '.health_status // "unknown"')

            # Calculate uptime
            local uptime_secs uptime_str
            uptime_secs=$(duration_seconds "$started_at")
            uptime_str=$(duration_human "$uptime_secs")

            # Determine status display
            local status_str
            if process_exists "$pid"; then
                case "$health_status" in
                    healthy)   status_str="${_GREEN}${ICON_RUNNING} Running (healthy)${_RESET}" ;;
                    unhealthy) status_str="${_YELLOW}${ICON_RUNNING} Running (unhealthy)${_RESET}" ;;
                    *)         status_str="${_GREEN}${ICON_RUNNING} Running${_RESET}" ;;
                esac
            else
                status_str="${_RED}${ICON_CRASHED} Crashed${_RESET}"
            fi

            printf "${BOX_V}  "
            printf "%-12s ${BOX_V_THIN} " "$name"
            printf "%-8s ${BOX_V_THIN} " "$pid"
            printf "%-7s ${BOX_V_THIN} " "$port"
            printf "%-10s ${BOX_V_THIN} " "$uptime_str"
            # Status needs special handling due to color codes
            echo -e "${status_str}$(printf '%*s' $((24 - 20)) '') ${BOX_V}"
        done
    fi

    # Footer
    echo -e "${BOX_BL}$(draw_line $((total_width)))${BOX_BR}"
    echo ""
    echo -e "Active: ${_GREEN}${active_count}${_RESET} services | History: ${_CYAN}${history_count}${_RESET} entries"
}

# Display history table
# Args: $1 = limit
display_history() {
    local limit="${1:-20}"

    local history
    history=$(registry_get_history "$limit")

    local count
    count=$(echo "$history" | jq 'length')

    if [[ "$count" == "0" ]]; then
        display_info "No history entries"
        return
    fi

    local project
    project=$(config_get_project)

    local total_width=78

    # Header
    echo -e "${BOX_TL}$(draw_line $total_width)${BOX_TR}"
    echo -e "${BOX_V}  ${_BOLD}${project}${_RESET} — Process History$(printf '%*s' $((total_width - ${#project} - 20)) '')${BOX_V}"
    echo -e "${BOX_T_RIGHT}$(draw_line $total_width)${BOX_T_LEFT}"

    # Column headers
    printf "${BOX_V}  "
    printf "${_BOLD}%-12s${_RESET} ${BOX_V_THIN} " "SERVICE"
    printf "${_BOLD}%-19s${_RESET} ${BOX_V_THIN} " "STOPPED AT"
    printf "${_BOLD}%-9s${_RESET} ${BOX_V_THIN} " "RUNTIME"
    printf "${_BOLD}%-8s${_RESET} ${BOX_V_THIN} " "TYPE"
    printf "${_BOLD}%-16s${_RESET}" "REASON"
    echo -e " ${BOX_V}"

    echo -e "${BOX_T_RIGHT}$(draw_line $total_width)${BOX_T_LEFT}"

    # Rows
    echo "$history" | jq -c '.[]' | while read -r entry; do
        local name stopped_at duration_human stop_type stop_reason
        name=$(echo "$entry" | jq -r '.name')
        stopped_at=$(echo "$entry" | jq -r '.stopped_at')
        duration_human=$(echo "$entry" | jq -r '.duration_human // "-"')
        stop_type=$(echo "$entry" | jq -r '.stop_type')
        stop_reason=$(echo "$entry" | jq -r '.stop_reason // "-"')

        # Format stopped_at for display
        local stopped_display
        stopped_display=$(date -d "$stopped_at" +"%Y-%m-%d %H:%M" 2>/dev/null || echo "$stopped_at")

        # Truncate reason if too long
        [[ ${#stop_reason} -gt 16 ]] && stop_reason="${stop_reason:0:13}..."

        # Color based on type
        local type_colored
        case "$stop_type" in
            manual)  type_colored="${_GREEN}${stop_type}${_RESET}" ;;
            crash)   type_colored="${_RED}${stop_type}${_RESET}" ;;
            force)   type_colored="${_YELLOW}${stop_type}${_RESET}" ;;
            restart) type_colored="${_CYAN}${stop_type}${_RESET}" ;;
            *)       type_colored="$stop_type" ;;
        esac

        printf "${BOX_V}  "
        printf "%-12s ${BOX_V_THIN} " "$name"
        printf "%-19s ${BOX_V_THIN} " "$stopped_display"
        printf "%-9s ${BOX_V_THIN} " "$duration_human"
        printf "%-8s ${BOX_V_THIN} " "$stop_type"
        printf "%-16s" "$stop_reason"
        echo -e " ${BOX_V}"
    done

    echo -e "${BOX_BL}$(draw_line $total_width)${BOX_BR}"
}

# Display help
display_help() {
    cat << 'EOF'
Process Tracker (pt) - Manage development processes

USAGE:
    pt <command> [options]

COMMANDS:
    start <name>       Start a service
    stop <name>        Stop a service
    stop --all         Stop all services
    restart <name>     Restart a service
    status             Show all active services
    check <name>       Check if service is running (for scripts)
    logs <name>        Show service logs
    init               Create .ptrc config file
    doctor             Check environment
    history            Show stopped/crashed services
    clean              Clean stale entries

OPTIONS:
    -h, --help         Show this help
    -v, --version      Show version
    --json             JSON output (for status)
    --force, -f        Force operation
    --port, -p         Specify port
    --cmd, -c          Specify command
    --cwd, -d          Specify working directory
    --log, -l          Specify log file
    --health, -H       Health check URL/command
    --health-timeout   Health check timeout (seconds)
    --no-color         Disable colors

EXAMPLES:
    pt start backend --cmd "pnpm dev" --port 3001
    pt start all                  # Start all services in group
    pt status --json              # JSON output
    pt check backend && echo "UP" # For scripts
    pt logs backend -f            # Follow logs

CONFIG:
    Create .ptrc in your project root for persistent config.
    Run 'pt init' to create a template.

EOF
}

# Display version
display_version() {
    echo "Process Tracker (pt) v${PT_VERSION:-1.0.0}"
}

# Display doctor (environment check)
display_doctor() {
    local total_width=65

    echo -e "${BOX_TL}$(draw_line $total_width)${BOX_TR}"
    echo -e "${BOX_V}  ${_BOLD}PT Doctor${_RESET} — Environment Check$(printf '%*s' $((total_width - 32)) '')${BOX_V}"
    echo -e "${BOX_T_RIGHT}$(draw_line $total_width)${BOX_T_LEFT}"

    printf "${BOX_V}  ${_BOLD}%-12s${_RESET} ${BOX_V_THIN} ${_BOLD}%-8s${_RESET} ${BOX_V_THIN} ${_BOLD}%-36s${_RESET} ${BOX_V}\n" "COMPONENT" "STATUS" "DETAILS"
    echo -e "${BOX_T_RIGHT}$(draw_line $total_width)${BOX_T_LEFT}"

    local all_ok=true

    # Check bash version
    local bash_version
    bash_version=$(bash --version | head -1 | grep -oE '[0-9]+\.[0-9]+' | head -1)
    local bash_status="${_GREEN}✅ OK${_RESET}"
    local bash_details="$bash_version (>= 4.0 required)"
    if [[ "${bash_version%%.*}" -lt 4 ]]; then
        bash_status="${_RED}❌ FAIL${_RESET}"
        all_ok=false
    fi
    printf "${BOX_V}  %-12s ${BOX_V_THIN} %-8s ${BOX_V_THIN} %-36s ${BOX_V}\n" "bash" "$bash_status" "$bash_details"

    # Check jq
    local jq_status jq_details
    if command_exists jq; then
        jq_status="${_GREEN}✅ OK${_RESET}"
        jq_details=$(jq --version 2>/dev/null || echo "installed")
    else
        jq_status="${_RED}❌ FAIL${_RESET}"
        jq_details="not found - install with: sudo apt install jq"
        all_ok=false
    fi
    printf "${BOX_V}  %-12s ${BOX_V_THIN} %-8s ${BOX_V_THIN} %-36s ${BOX_V}\n" "jq" "$jq_status" "$jq_details"

    # Check lsof
    local lsof_status lsof_details
    if command_exists lsof; then
        lsof_status="${_GREEN}✅ OK${_RESET}"
        lsof_details="installed"
    else
        lsof_status="${_RED}❌ FAIL${_RESET}"
        lsof_details="not found - install with: sudo apt install lsof"
        all_ok=false
    fi
    printf "${BOX_V}  %-12s ${BOX_V_THIN} %-8s ${BOX_V_THIN} %-36s ${BOX_V}\n" "lsof" "$lsof_status" "$lsof_details"

    # Check curl
    local curl_status curl_details
    if command_exists curl; then
        curl_status="${_GREEN}✅ OK${_RESET}"
        curl_details=$(curl --version 2>/dev/null | head -1 | cut -d' ' -f2 || echo "installed")
    else
        curl_status="${_YELLOW}⚠️ WARN${_RESET}"
        curl_details="not found - health checks may fail"
    fi
    printf "${BOX_V}  %-12s ${BOX_V_THIN} %-8s ${BOX_V_THIN} %-36s ${BOX_V}\n" "curl" "$curl_status" "$curl_details"

    # Check .ptrc
    local ptrc_status ptrc_details
    if config_exists; then
        if json_validate_file "$(config_path)"; then
            ptrc_status="${_GREEN}✅ OK${_RESET}"
            local service_count
            service_count=$(jq '.services | length' "$(config_path)" 2>/dev/null || echo "0")
            ptrc_details="found, valid ($service_count services)"
        else
            ptrc_status="${_RED}❌ FAIL${_RESET}"
            ptrc_details="found but invalid JSON"
            all_ok=false
        fi
    else
        ptrc_status="${_YELLOW}⚠️ NONE${_RESET}"
        ptrc_details="not found - run 'pt init' to create"
    fi
    printf "${BOX_V}  %-12s ${BOX_V_THIN} %-8s ${BOX_V_THIN} %-36s ${BOX_V}\n" ".ptrc" "$ptrc_status" "$ptrc_details"

    # Check registry
    local reg_status reg_details
    if [[ -f "$(registry_path)" ]]; then
        if json_validate_file "$(registry_path)"; then
            local active_count history_count
            active_count=$(jq '.active | length' "$(registry_path)" 2>/dev/null || echo "0")
            history_count=$(jq '.history | length' "$(registry_path)" 2>/dev/null || echo "0")
            reg_status="${_GREEN}✅ OK${_RESET}"
            reg_details="$active_count active, $history_count in history"
        else
            reg_status="${_RED}❌ FAIL${_RESET}"
            reg_details="found but invalid JSON"
        fi
    else
        reg_status="${_CYAN}ℹ️ NEW${_RESET}"
        reg_details="will be created on first start"
    fi
    printf "${BOX_V}  %-12s ${BOX_V_THIN} %-8s ${BOX_V_THIN} %-36s ${BOX_V}\n" "registry" "$reg_status" "$reg_details"

    echo -e "${BOX_BL}$(draw_line $total_width)${BOX_BR}"
    echo ""

    if [[ "$all_ok" == "true" ]]; then
        display_success "All checks passed!"
    else
        display_error "Some checks failed - fix issues above"
        return 1
    fi
}
