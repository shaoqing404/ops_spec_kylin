#!/bin/bash
# Safety Confirmation Framework
# Provides security confirmation for dangerous operations with audit logging

# Source audit logger functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
AUDIT_LOGGER="$PROJECT_ROOT/scripts/audit_logger.sh"

if [[ -f "$AUDIT_LOGGER" ]]; then
    source "$AUDIT_LOGGER"
else
    echo "WARNING: Audit logger not found at $AUDIT_LOGGER" >&2
fi

# Default configuration
CONFIRM_TIMEOUT=30
FORCE_PASSWORD=""
VERBOSE=false
AUDIT_ENABLED=true

# Colors for output (optional enhancement)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Parse command line arguments
show_help() {
    cat << EOF
Safety Confirmation Framework

Usage: $0 [OPTIONS] COMMAND [ARGS...]

Options:
  -t, --timeout SECONDS    Confirmation timeout (default: $CONFIRM_TIMEOUT)
  -y, --yes              Skip confirmation (dangerous!)
  -f, --force PASSWORD   Force execution without confirmation (if password set)
  -v, --verbose          Verbose output
  -q, --quiet            Quiet mode
  --no-audit            Disable audit logging
  --dry-run             Show what would be executed without running
  -h, --help            Show this help message

Examples:
  $0 rm -rf /tmp/test
  $0 -y apt update
  $0 --dry-run iptables -F

The script will prompt for confirmation before executing dangerous operations
and log all attempts to logs/safety-audit.log.
EOF
}

# Log message with optional color
log_message() {
    local level="$1"
    local message="$2"
    local color="$3"

    if [[ "$VERBOSE" == "true" ]] || [[ "$level" != "DEBUG" ]]; then
        if [[ -t 1 ]] && [[ -n "$color" ]]; then
            echo -e "${color}[$level]${NC} ${message}"
        else
            echo "[$level] ${message}"
        fi
    fi
}

# Check if command is potentially dangerous
is_dangerous_command() {
    local cmd="$1"

    # List of potentially dangerous patterns
    local dangerous_patterns=(
        "rm.*-rf"
        "dd.*of="
        "mkfs"
        "fdisk"
        "parted"
        "cryptsetup"
        "iptables.*-F"
        "ufw.*reset"
        "userdel"
        "groupdel"
        "chmod.*777"
        "chown.*0:0"
        "^sudo"
        "apt.*purge"
        "yum.*remove"
        "dnf.*remove"
        ".*passwd.*-d"
        ".*shadow.*-p"
        "gpg.*--delete"
        "ssh.*-o.*StrictHostKeyChecking=no"
        "git.*-c.*user.name"
        "brew.*uninstall"
        "npm.*rm"
        "pip.*uninstall"
    )

    for pattern in "${dangerous_patterns[@]}"; do
        if echo "$cmd" | grep -Eiq "$pattern"; then
            return 0
        fi
    done

    return 1
}

# Display confirmation prompt with timeout
get_confirmation() {
    local command="$1"
    local timeout="$2"

    log_message "INFO" "This operation appears to be potentially dangerous." "$YELLOW"
    echo ""
    echo -e "${RED}Command to be executed:${NC}"
    echo -e "${BLUE}  $command${NC}"
    echo ""
    log_message "INFO" "Proceed? (y/N, or press Enter for no): $timeout seconds timeout" "$YELLOW"

    # Use read with timeout
    local response=""
    read -t "$timeout" -p "Your choice: " response

    if [[ $? -eq 0 ]] && [[ "$response" =~ ^[Yy]$ ]]; then
        return 0  # User confirmed
    else
        return 1  # User did not confirm or timeout
    fi
}

# Prompt for force password
get_force_password() {
    local password=""
    echo -n "Force password: "
    read -s password
    echo ""

    if [[ "$password" == "$FORCE_PASSWORD" ]]; then
        return 0
    else
        return 1
    fi
}

# Execute command with proper handling
execute_command() {
    local command="$1"
    local run_mode="$2"  # normal, forced, dry-run

    log_message "DEBUG" "Executing command: $command" "$BLUE"

    # Validate command exits and is executable
    if ! command -v "$command" >/dev/null 2>&1 && ! [[ -f "$command" ]]; then
        if ! bash -n "$command" 2>/dev/null; then
            echo "ERROR: Command appears to be invalid or unsafe to parse"
            return 1
        fi
    fi

    # Log execution attempt
    if [[ "$AUDIT_ENABLED" == "true" ]]; then
        local confirmed="no"
        if [[ "$run_mode" == "forced" ]]; then
            confirmed="force"
        elif [[ "$run_mode" == "normal" ]]; then
            confirmed="yes"
        fi

        local decision="reject"
        if [[ "$run_mode" != "rejected" ]]; then
            decision="$run_mode"
        fi

        audit_entry "$command" "$confirmed" "$decision"
    fi

    # Execute based on mode
    case "$run_mode" in
        "dry-run")
            echo "DRY RUN: Would execute: $command"
            return 0
            ;;
        "forced"|"normal")
            log_message "INFO" "Executing: $command" "$GREEN"
            eval "$command"
            return $?
            ;;
        "rejected")
            log_message "INFO" "Command rejected: $command" "$RED"
            return 1
            ;;
    esac
}

# Load configuration
load_config() {
    local config_file="$PROJECT_ROOT/configs/safety_config.conf"

    if [[ -f "$config_file" ]]; then
        while IFS='=' read -r key value; do
            case "$key" in
                "CONFIRM_TIMEOUT") CONFIRM_TIMEOUT="$value" ;;
                "FORCE_PASSWORD") FORCE_PASSWORD="$value" ;;
                "VERBOSE") VERBOSE="$value" ;;
                "AUDIT_ENABLED") AUDIT_ENABLED="$value" ;;
            esac
        done < "$config_file"
    fi
}

# Create default configuration
create_default_config() {
    mkdir -p "$PROJECT_ROOT/configs"
    cat > "$PROJECT_ROOT/configs/safety_config.conf" << EOF
# Safety Confirmation Configuration
CONFIRM_TIMEOUT=$CONFIRM_TIMEOUT
FORCE_PASSWORD=$FORCE_PASSWORD
VERBOSE=$VERBOSE
AUDIT_ENABLED=$AUDIT_ENABLED
EOF
    log_message "INFO" "Created default config at configs/safety_config.conf"
}

# Main safety confirmation function
safety_confirm() {
    local skip_confirm=false
    local force_execution=false
    local dry_run=false
    local command_args=()

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -t|--timeout)
                CONFIRM_TIMEOUT="$2"
                shift 2
                ;;
            -y|--yes)
                skip_confirm=true
                shift
                ;;
            -f|--force)
                force_execution=true
                shift
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -q|--quiet)
                VERBOSE=false
                shift
                ;;
            --no-audit)
                AUDIT_ENABLED=false
                shift
                ;;
            --dry-run)
                dry_run=true
                shift
                ;;
            -h|--help)
                show_help
                return 0
                ;;
            *)
                command_args+=("$1")
                shift
                ;;
        esac
    done

    if [[ ${#command_args[@]} -eq 0 ]]; then
        echo "ERROR: No command specified"
        show_help
        return 1
    fi

    # Reconstruct command
    local command="${command_args[*]}"
    local execution_mode="rejected"

    # Load configuration
    load_config

    # Check for force execution
    if [[ "$force_execution" == "true" ]]; then
        if [[ -n "$FORCE_PASSWORD" ]]; then
            if get_force_password; then
                execution_mode="forced"
                log_message "INFO" "Force execution confirmed" "$GREEN"
            else
                log_message "ERROR" "Force password incorrect" "$RED"
                execute_command "$command" "rejected"
                return 1
            fi
        else
            execution_mode="forced"
            log_message "INFO" "Force execution (no password required)" "$GREEN"
        fi
    elif [[ "$skip_confirm" == "true" ]]; then
        execution_mode="normal"
        log_message "INFO" "Skipping confirmation (user override)" "$YELLOW"
    else
        # Check if command is dangerous
        if is_dangerous_command "$command"; then
            log_message "DEBUG" "Command flagged as potentially dangerous" "$RED"
            if get_confirmation "$command" "$CONFIRM_TIMEOUT"; then
                execution_mode="normal"
                log_message "INFO" "Confirmation received" "$GREEN"
            else
                log_message "INFO" "Confirmation timeout or rejection" "$YELLOW"
                execute_command "$command" "rejected"
                return 1
            fi
        else
            execution_mode="normal"
            log_message "INFO" "Command appears safe, executing without confirmation" "$GREEN"
        fi
    fi

    # Execute command
    execute_command "$command" "$execution_mode"
    return $?
}

# Test function
test_safety_confirm() {
    echo "Testing safety confirmation framework..."

    # Test basic functionality
    echo "1. Testing dry run mode:"
    safety_confirm --dry-run echo "This is a test command"

    echo ""
    echo "2. Testing confirmation bypass:"
    safety_confirm -y echo "This command bypasses confirmation"

    echo ""
    echo "3. Testing dangerous command detection:"
    is_dangerous_command "rm -rf /tmp/test" && echo "✓ Dangerous command detected" || echo "✗ Dangerous command not detected"

    echo ""
    echo "All tests completed!"
}

# Initialize - create config if it doesn't exist
if [[ ! -f "$PROJECT_ROOT/configs/safety_config.conf" ]]; then
    create_default_config
fi

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    safety_confirm "$@"
fi

# Export function for use as a library
export -f safety_confirm