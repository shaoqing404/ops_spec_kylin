#!/usr/bin/env bash
set -Eeuo pipefail

# ==============================================================================
# GPG Setup Script for OPS Project
# ==============================================================================
# Purpose: Automated GPG configuration and trust anchor setup for first-time use
# Author: OPS Team
# Version: 1.0.0
# Created: $(date +%Y-%m-%d)
#
# Description:
# This script provides automated GPG setup for common Linux distributions,
# including package manager detection, GnuPG installation verification, and
# trust anchor configuration for Debian, Ubuntu, Fedora, and CentOS.
#
# Features:
# - Power-safe operations (can be safely re-run)
# - Support for multiple package managers (apt, dnf, yum, zypper, pacman, brew)
# - Dry-run mode for testing without system changes
# - Verbose logging with timestamps
# - Interactive confirmation steps (unless --yes flag is used)
# - Comprehensive error handling
# - Task status management with overlays
#
# Usage:
#   ./scripts/gpg_setup.sh [OPTIONS]
#
# Options:
#   --dry-run, -d     Show what would be done without making changes
#   --verbose, -v     Enable verbose output
#   --yes, -y         Auto-approve prompts (except dangerous operations)
#   --help, -h        Show this help message
#
# Examples:
#   ./scripts/gpg_setup.sh                    # Normal operation
#   ./scripts/gpg_setup.sh --dry-run          # Test without changes
#   ./scripts/gpg_setup.sh --verbose          # Detailed output
#   ./scripts/gpg_setup.sh --yes              # Non-interactive mode
# ==============================================================================

# Configuration
SCRIPT_NAME="gpg_setup.sh"
LOG_FILE="./logs/gpg-setup.log"
SCRIPT_START_TIME=$(date +%s)

# Default values for flags
DRY_RUN=false
VERBOSE=false
AUTO_YES=false

# Task status management
TASK_STATUS_TTL=$((10 * 1000))  # 10 seconds in milliseconds

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly WHITE='\033[1;37m'
readonly NC='\033[0m'  # No Color

# Supported distributions and their GPG keys
declare -A DISTRO_GPG_KEYS=(
    ["debian"]="D94AA3F0EFE21092"
    ["ubuntu"]="749D6EEA003CBEF6"
    ["fedora"]="3C2F8B671C3E57AB"
    ["centos"]="8B7B5AAC7E617B1A2B47"  # CentOS 8+ key
)

declare -A DISTRO_KEYSERVERS=(
    ["debian"]="keyserver.ubuntu.com"
    ["ubuntu"]="keyserver.ubuntu.com"
    ["fedora"]="keyserver.ubuntu.com"
    ["centos"]="keyserver.ubuntu.com"
)

# Package managers and their commands
declare -A PKG_MANAGERS=(
    ["apt"]="apt-get"
    ["dnf"]="dnf"
    ["yum"]="yum"
    ["zypper"]="zypper"
    ["pacman"]="pacman"
    ["brew"]="brew"
)

# Global variables for state tracking
PKG_MANAGER=""
DISTRO_NAME=""
DISTRO_VERSION=""

# Import required modules/functions
# (None for now, can be extended)

# ==============================================================================
# Functions Section
# ==============================================================================

# Function to log messages with timestamp and task status overlay
# Usage: log_message "LEVEL" "MESSAGE"
log_message() {
    local level="$1"
    local message="$2"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # Log to file with timestamp
    echo "[$timestamp] [$level] $message" >> "$LOG_FILE"

    # Display to console with color coding
    case "$level" in
        "ERROR")
            echo -e "${RED}[ERROR]${NC} $message"
            ;;
        "WARN")
            echo -e "${YELLOW}[WARN]${NC} $message"
            ;;
        "INFO")
            echo -e "${BLUE}[INFO]${NC} $message"
            ;;
        "SUCCESS")
            echo -e "${GREEN}[SUCCESS]${NC} $message"
            ;;
        "DEBUG")
            if [[ "$VERBOSE" == true ]]; then
                echo -e "${CYAN}[DEBUG]${NC} $message"
            fi
            ;;
        *)
            echo "[$level] $message"
            ;;
    esac
}

# Function to display task status overlay
# Usage: task_status "STATUS" "MESSAGE"
task_status() {
    local status="$1"
    local message="$2"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    case "$status" in
        "pending")
            echo -e "${YELLOW}[⏳]${NC} $message"
            ;;
        "completed")
            echo -e "${GREEN}[✓]${NC} $message"
            ;;
        "error")
            echo -e "${RED}[✗]${NC} $message"
            ;;
    esac

    # Log status with timestamp
    echo "[$timestamp] [STATUS] $status: $message" >> "$LOG_FILE"
}

# Function to wait for specified milliseconds
# Usage: wait_ms 1000 (waits for 1 second)
wait_ms() {
    local ms="$1"
    local seconds=$(echo "scale=3; $ms / 1000" | bc 2>/dev/null || echo "0.001")
    sleep "$seconds"
}

# Function to parse command line arguments
# Usage: parse_args "$@"
parse_args() {
    log_message "DEBUG" "Parsing command line arguments: $*"

    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--dry-run)
                DRY_RUN=true
                log_message "INFO" "Dry-run mode enabled"
                shift
                ;;
            -v|--verbose)
                VERBOSE=true
                log_message "INFO" "Verbose mode enabled"
                shift
                ;;
            -y|--yes)
                AUTO_YES=true
                log_message "INFO" "Auto-yes mode enabled"
                shift
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                log_message "ERROR" "Unknown argument: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# Function to display help message
# Usage: show_help
show_help() {
    cat << EOF
${WHITE}GPG Setup Script${NC}

${CYAN}Usage:${NC} $0 [OPTIONS]

${CYAN}Options:${NC}
  ${YELLOW}--dry-run, -d${NC}    Show what would be done without making changes
  ${YELLOW}--verbose, -v${NC}    Enable verbose output
  ${YELLOW}--yes, -y${NC}        Auto-approve prompts (except dangerous operations)
  ${YELLOW}--help, -h${NC}       Show this help message

${CYAN}Examples:${NC}
  $0                    # Normal operation
  $0 --dry-run          # Test without changes
  $0 --verbose          # Detailed output
  $0 --yes              # Non-interactive mode

${CYAN}Description:${NC}
This script provides automated GPG setup for common Linux distributions,
including package manager detection, GnuPG installation verification, and
trust anchor configuration. All operations are idempotent and can be safely
re-run.

${CYAN}Supported Platforms:${NC}
  - Debian/Ubuntu-based (apt)
  - RHEL-based (dnf, yum, zypper, apt, pacman, brew)

EOF
}

# Function to check if command exists
# Usage: command_exists "command_name"
command_exists() {
    local command="$1"
    command -v "$command" >/dev/null 2>&1
}

# Function to get the current distribution
# Usage: detect_distribution
detect_distribution() {
    log_message "DEBUG" "Detecting Linux distribution"

    if command_exists "lsb_release"; then
        DISTRO_NAME=$(lsb_release -si 2>/dev/null || echo "Unknown")
        DISTRO_VERSION=$(lsb_release -sr 2>/dev/null || echo "Unknown")
    elif [[ -f /etc/os-release ]]; then
        source /etc/os-release
        DISTRO_NAME="${ID:-Unknown}"
        DISTRO_VERSION="${VERSION_ID:-Unknown}"
    elif [[ -f /etc/redhat-release ]]; then
        DISTRO_NAME="redhat"
        DISTRO_VERSION=$(cat /etc/redhat-release | grep -oE '[0-9]+\.[0-9]+' | head -1)
    else
        DISTRO_NAME="unknown"
        DISTRO_VERSION="unknown"
    fi

    log_message "INFO" "Detected distribution: $DISTRO_NAME $DISTRO_VERSION"
    task_status "pending" "Detected distribution: $DISTRO_NAME $DISTRO_VERSION"
}

# Function to detect package manager
# Usage: detect_package_manager
detect_package_manager() {
    log_message "DEBUG" "Detecting package manager"

    for pm in "${!PKG_MANAGERS[@]}"; do
        if command_exists "$pm"; then
            PKG_MANAGER="$pm"
            log_message "INFO" "Detected package manager: $PKG_MANAGER"
            task_status "pending" "Detected package manager: $PKG_MANAGER"
            return 0
        fi
    done

    log_message "WARN" "No supported package manager found"
    PKG_MANAGER="unknown"
    return 1
}

# Function to ensure logs directory exists
# Usage: ensure_log_directory
ensure_log_directory() {
    if [[ ! -d "$(dirname "$LOG_FILE")" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            log_message "INFO" "[DRY-RUN] Would create log directory: $(dirname "$LOG_FILE")"
        else
            mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
            log_message "INFO" "Log directory created/verified"
        fi
    fi
}

# Function to verify GnuPG installation
# Usage: verify_gnupg
verify_gnupg() {
    log_message "DEBUG" "Verifying GnuPG installation"

    if command_exists "gpg" && command_exists "gpgconf"; then
        local gnupg_version=$(gpg --version | head -1)
        log_message "INFO" "GnuPG is already installed: $gnupg_version"
        return 0
    else
        log_message "WARN" "GnuPG not found, will need to install"
        return 1
    fi
}

# Function to install GnuPG if missing
# Usage: install_gnupg
install_gnupg() {
    log_message "DEBUG" "Installing GnuPG"

    if [[ "$PKG_MANAGER" == "unknown" ]]; then
        log_message "ERROR" "Cannot install GnuPG - no supported package manager found"
        return 1
    fi

    local install_cmd=""
    case "$PKG_MANAGER" in
        "apt")
            install_cmd="apt-get update -qq && apt-get install -y gnupg"
            ;;
        "dnf")
            install_cmd="dnf install -y gnupg2"
            ;;
        "yum")
            install_cmd="yum install -y gnupg"
            ;;
        "zypper")
            install_cmd="zypper install -y gnupg2"
            ;;
        "pacman")
            install_cmd="pacman -S --noconfirm gnupg"
            ;;
        "brew")
            install_cmd="brew install gnupg"
            ;;
    esac

    if [[ -n "$install_cmd" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            log_message "INFO" "[DRY-RUN] Would execute: $install_cmd"
        else
            if eval "$install_cmd" >/dev/null 2>&1; then
                log_message "SUCCESS" "GnuPG installed successfully"
                return 0
            else
                log_message "ERROR" "Failed to install GnuPG"
                return 1
            fi
        fi
    fi

    return 0  # Return 0 for dry-run mode
}

# Function to check if GPG key is already trusted
# Usage: is_key_trusted "key_id"
is_key_trusted() {
    local key_id="$1"
    log_message "DEBUG" "Checking if key $key_id is trusted"

    if [[ "$DRY_RUN" == true ]]; then
        log_message "INFO" "[DRY-RUN] Would check if key $key_id is trusted"
        return 1  # Return not trusted in dry-run mode to simulate key addition
    fi

    # Check if key is already in the keyring
    if gpg --list-keys "$key_id" >/dev/null 2>&1; then
        log_message "INFO" "Key $key_id is already in the keyring"
        return 0  # Already trusted
    else
        log_message "DEBUG" "Key $key_id not found in keyring"
        return 1  # Not trusted
    fi
}

# Function to import GPG key safely
# Usage: import_gpg_key "key_id" "description"
import_gpg_key() {
    local key_id="$1"
    local description="$2"
    local keyserver="${DISTRO_KEYSERVERS[$DISTRO_NAME]}"

    log_message "INFO" "Importing GPG key for $description"

    if [[ "$DRY_RUN" == true ]]; then
        log_message "INFO" "[DRY-RUN] Would import key $key_id from $keyserver for $description"
        return 0
    fi

    # Import key from keyserver
    if gpg --keyserver "$keyserver" --recv-keys "$key_id" >/dev/null 2>&1; then
        log_message "SUCCESS" "GPG key $key_id imported successfully for $description"
        return 0
    else
        log_message "ERROR" "Failed to import GPG key $key_id for $description"
        return 1
    fi
}

# Function to add trust for specific distribution
# Usage: add_distribution_trust "distro"
add_distribution_trust() {
    local distro="$1"

    if [[ ! ${DISTRO_GPG_KEYS[$distro]+_} ]]; then
        log_message "WARN" "No GPG key configured for distribution: $distro"
        return 0
    fi

    local key_id="${DISTRO_GPG_KEYS[$distro]}"
    local description="$distro"

    log_message "DEBUG" "Checking trust for $description (key: $key_id)"

    if is_key_trusted "$key_id"; then
        log_message "INFO" "GPG key $key_id is already trusted for $description"
        return 0
    fi

    # Prompt for confirmation unless in auto-yes mode
    if [[ "$AUTO_YES" != true ]]; then
        echo -e "${YELLOW}Would you like to add GPG trust for $description ($key_id)?${NC}"
        echo -e "${CYAN}This will import the official $description GPG key from $keyserver. Only proceed if you trust this source.${NC}"
        read -p "Add trust for $description? [y/N]: " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_message "INFO" "User declined to add GPG trust for $description"
            return 0
        fi
    fi

    if import_gpg_key "$key_id" "$description"; then
        log_message "SUCCESS" "GPG trust established for $description"
        return 0
    else
        log_message "ERROR" "Failed to add GPG trust for $description"
        return 1
    fi
}

# Function to run all GPG setup tasks
# Usage: run_gpg_setup
run_gpg_setup() {
    local errors=0
    local processed_distributions=0

    log_message "INFO" "Starting GPG setup process..."

    # Check for GnuPG and install if needed
    if ! verify_gnupg; then
        task_status "pending" "Installing GnuPG..."
        if ! install_gnupg; then
            log_message "ERROR" "Failed to install GnuPG, continuing with current setup..."
        else
            # Verify installation succeeded
            verify_gnupg || {
                log_message "ERROR" "GnuPG installation verification failed"
                return 1
            }
        fi
    fi

    # If GnuPG is still not available, exit with error
    if ! verify_gnupg; then
        log_message "ERROR" "GnuPG is not available and could not be installed"
        return 1
    fi

    # Check each supported distribution for which we have keys
    for distro in "${!DISTRO_GPG_KEYS[@]}"; do
        # Only process current distribution or all if not clear from context
        if [[ "$distro" == "$DISTRO_NAME" ]]; then
            task_status "pending" "Processing $distro trust setup..."
            if ! add_distribution_trust "$distro"; then
                errors=$((errors + 1))
            else
                processed_distributions=$((processed_distributions + 1))
            fi
        else
            log_message "DEBUG" "Skipping $distro (not current distribution)"
        fi
    done

    # Display summary
    echo -e "\n${WHITE}=== GPG Setup Summary ===${NC}"
    if [[ $errors -eq 0 ]]; then
        echo -e "${GREEN}✅ Setup completed successfully${NC}"
        if [[ $processed_distributions -eq 0 ]]; then
            echo -e "${YELLOW}ℹ️  No GPG keys were processed (distribution not recognized or already trusted)${NC}"
        fi
    else
        echo -e "${RED}❌ Setup completed with $errors error(s)${NC}"
    fi

    return $errors
}

# Function to display final status and cleanup
# Usage: final_status $exit_code
final_status() {
    local exit_code=$1
    local duration=$(( $(date +%s) - SCRIPT_START_TIME ))
    local status_msg=""

    case $exit_code in
        0)
            status_msg="GPG setup completed successfully (${duration}s)"
            task_status "completed" "$status_msg"
            ;;
        1)
            status_msg="GPG setup completed with issues (${duration}s)"
            task_status "error" "$status_msg"
            ;;
        *)
            status_msg="GPG setup encountered unexpected errors (${duration}s)"
            task_status "error" "$status_msg"
            ;;
    esac

    log_message "INFO" "Task completed with exit code: $exit_code"

    # Wait for 10 seconds before marking as completed
    if [[ $exit_code -eq 0 ]]; then
        log_message "INFO" "Waiting 10 seconds before final completion..."
        echo -e "${CYAN}Waiting 10 seconds...${NC}"
        for i in {10..1}; do
            printf "${YELLOW}%d..${NC} " "$i"
            sleep 1
        done
        printf "\n"

        task_status "completed" "GPG setup process fully completed"
    fi
}

# Main function
# Entry point of the script
main() {
    # Ensure log directory exists
    ensure_log_directory

    # Initialize
    log_message "INFO" "Starting $SCRIPT_NAME v1.0.0"
    if [[ "$DRY_RUN" == true ]]; then
        log_message "INFO" "Running in DRY-RUN mode - no system changes will be made"
    fi

    # Parse arguments
    parse_args "$@"

    # Detect system
    detect_distribution
    detect_package_manager

    # Check if we can proceed
    if [[ "$DISTRO_NAME" == "unknown" ]]; then
        log_message "WARN" "Could not detect distribution, will still attempt GPG setup"
    fi

    # Run the setup process
    local result
    run_gpg_setup
    result=$?

    # Final status and cleanup
    final_status $result

    return $result
}

# ==============================================================================
# Script entry point
# ==============================================================================

# Ensure the script is being executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Check if bc is available for wait functionality
    if ! command_exists "bc"; then
        echo "Warning: 'bc' command not found. Some timing features may not work properly."
        echo "Consider installing 'bc' for better functionality."
    fi

    # Execute main function with all arguments
    main "$@"
fi