#!/usr/bin/env bash
# Process Tracker - Config Module
# Manages .ptrc configuration file

readonly CONFIG_FILE=".ptrc"
readonly GLOBAL_CONFIG="$HOME/.pt/config.json"

# Loaded config cache
_CONFIG=""
_CONFIG_LOADED=false

# Get config file path for current project
config_path() {
    echo "$(pwd)/$CONFIG_FILE"
}

# Check if config exists
config_exists() {
    [[ -f "$(config_path)" ]]
}

# Load configuration from .ptrc and global config
# Returns: 0 if loaded (or no config), EXIT_CONFIG_ERROR if invalid
config_load() {
    local config_file
    config_file=$(config_path)

    if [[ -f "$config_file" ]]; then
        if ! json_validate_file "$config_file"; then
            display_error "Invalid JSON in $config_file"
            display_hint "Validate with: jq . $config_file"
            return $EXIT_CONFIG_ERROR
        fi

        _CONFIG=$(cat "$config_file")
        _CONFIG_LOADED=true
        debug "Config loaded from $config_file"
    else
        # No config file, use empty config
        _CONFIG='{}'
        _CONFIG_LOADED=true
        debug "No config file found, using defaults"
    fi

    # Merge with global config if exists
    if [[ -f "$GLOBAL_CONFIG" ]]; then
        if json_validate_file "$GLOBAL_CONFIG"; then
            local global_defaults
            global_defaults=$(jq '.defaults // {}' "$GLOBAL_CONFIG")
            # Merge: local config overrides global
            _CONFIG=$(echo "$_CONFIG" | jq --argjson global "$global_defaults" '. as $local | $global + $local')
            debug "Merged with global config"
        fi
    fi

    return 0
}

# Ensure config is loaded
_ensure_config() {
    if [[ "$_CONFIG_LOADED" != "true" ]]; then
        config_load || return $?
    fi
}

# Get project name from config
# Returns: project name or current directory name
config_get_project() {
    _ensure_config
    local project
    project=$(echo "$_CONFIG" | jq -r '.project // empty')

    if [[ -z "$project" ]]; then
        project=$(basename "$(pwd)")
    fi

    echo "$project"
}

# Check if a service is defined in config
# Args: $1 = service name
# Returns: 0 if exists, 1 if not
config_has_service() {
    local name="$1"
    _ensure_config

    local service
    service=$(echo "$_CONFIG" | jq -r --arg name "$name" '.services[$name] // empty')
    [[ -n "$service" ]]
}

# Get a service definition from config
# Args: $1 = service name
# Returns: JSON object with service config or empty
config_get_service() {
    local name="$1"
    _ensure_config

    echo "$_CONFIG" | jq -r --arg name "$name" '.services[$name] // empty'
}

# List all defined services
# Returns: JSON array of service names
config_list_services() {
    _ensure_config
    echo "$_CONFIG" | jq -r '.services | keys // []'
}

# Check if a group is defined
# Args: $1 = group name
# Returns: 0 if exists, 1 if not
config_has_group() {
    local name="$1"
    _ensure_config

    local group
    group=$(echo "$_CONFIG" | jq -r --arg name "$name" '.groups[$name] // empty')
    [[ -n "$group" ]]
}

# Get services in a group
# Args: $1 = group name
# Returns: newline-separated list of service names
config_get_group() {
    local name="$1"
    _ensure_config

    echo "$_CONFIG" | jq -r --arg name "$name" '.groups[$name] // [] | .[]'
}

# List all defined groups
# Returns: JSON array of group names
config_list_groups() {
    _ensure_config
    echo "$_CONFIG" | jq -r '.groups | keys // []'
}

# Get a default value
# Args: $1 = key, $2 = fallback
# Returns: value or fallback
config_get_default() {
    local key="$1"
    local fallback="$2"
    _ensure_config

    local value
    value=$(echo "$_CONFIG" | jq -r --arg key "$key" '.defaults[$key] // empty')

    if [[ -n "$value" ]]; then
        echo "$value"
    else
        echo "$fallback"
    fi
}

# Get an alias
# Args: $1 = alias name
# Returns: command or empty
config_get_alias() {
    local name="$1"
    _ensure_config

    echo "$_CONFIG" | jq -r --arg name "$name" '.aliases[$name] // empty'
}

# Resolve a target (could be service name or group name)
# Args: $1 = target name
# Returns: type (service|group|unknown) and details
config_resolve_target() {
    local name="$1"
    _ensure_config

    if config_has_service "$name"; then
        echo "service"
    elif config_has_group "$name"; then
        echo "group"
    else
        echo "unknown"
    fi
}

# Get full service config with defaults applied
# Args: $1 = service name, $2 = cwd override, $3 = port override, etc.
# Returns: JSON with all fields populated
config_build_service() {
    local name="$1"
    local cwd_override="$2"
    local port_override="$3"
    local log_override="$4"
    local cmd_override="$5"

    _ensure_config

    local service
    service=$(config_get_service "$name")

    if [[ -z "$service" ]]; then
        # Not in config, build from overrides only
        service='{}'
    fi

    # Apply overrides
    [[ -n "$cmd_override" ]] && service=$(echo "$service" | jq --arg v "$cmd_override" '.cmd = $v')
    [[ -n "$cwd_override" ]] && service=$(echo "$service" | jq --arg v "$cwd_override" '.cwd = $v')
    [[ -n "$port_override" ]] && service=$(echo "$service" | jq --arg v "$port_override" '.port = ($v | tonumber)')
    [[ -n "$log_override" ]] && service=$(echo "$service" | jq --arg v "$log_override" '.log = $v')

    # Apply defaults
    local default_log_dir
    default_log_dir=$(config_get_default "log_dir" "/tmp")

    local default_cwd="."
    local default_log="$default_log_dir/pt-${name}.log"

    service=$(echo "$service" | jq \
        --arg default_cwd "$default_cwd" \
        --arg default_log "$default_log" \
        '.cwd = (.cwd // $default_cwd) | .log = (.log // $default_log)')

    echo "$service"
}

# Create a basic .ptrc file
# Args: $1 = project name
config_init() {
    local project_name="${1:-$(basename "$(pwd)")}"
    local config_file
    config_file=$(config_path)

    if [[ -f "$config_file" ]]; then
        display_error "Config file already exists: $config_file"
        display_hint "Use --force to overwrite"
        return $EXIT_ERROR
    fi

    cat > "$config_file" << EOF
{
  "version": "1.0",
  "project": "$project_name",
  "services": {},
  "groups": {},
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
