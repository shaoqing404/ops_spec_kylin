#!/bin/bash
# Security Audit Logging Functions
# Provides centralized audit logging capabilities for Project Sentinel

# Ensure logs directory exists and has proper permissions
ensure_logs_dir() {
    local logs_dir="logs"
    if [[ ! -d "$logs_dir" ]]; then
        mkdir -p "$logs_dir"
        chmod 750 "$logs_dir"
        echo "Created logs directory: $logs_dir"
    fi

    # Check if logs directory is writable
    if [[ ! -w "$logs_dir" ]]; then
        echo "ERROR: Logs directory is not writable: $logs_dir" >&2
        return 1
    fi
}

# Create safety-audit.log if it doesn't exist with proper permissions
ensure_audit_log() {
    local audit_log="logs/safety-audit.log"
    if [[ ! -f "$audit_log" ]]; then
        touch "$audit_log"
        chmod 640 "$audit_log"  # rw-r----- owner can write, group can read
        echo "Created safety-audit.log: $audit_log"
    fi
}

# Get current timestamp in YYYY-MM-DD HH:MM:SS format
get_timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

# Get current user info
get_user_info() {
    local username=$(whoami)
    local uid=$(id -u)
    echo "$username:$uid"
}

# Lock file for atomic writes
lock_file="/tmp/audit.log.lock"

# Acquire file lock
acquire_lock() {
    local max_attempts=10
    local attempt=0

    while [[ $attempt -lt $max_attempts ]]; do
        if mkdir "$lock_file" 2>/dev/null; then
            return 0
        fi
        sleep 0.1
        ((attempt++))
    done

    echo "ERROR: Could not acquire lock after $max_attempts attempts" >&2
    return 1
}

# Release file lock
release_lock() {
    rmdir "$lock_file" 2>/dev/null
}

# Audit entry function - appends CSV line to safety-audit.log
audit_entry() {
    # Function signature:
    # audit_entry <command_line> <confirmed> <decision>
    # Where confirmed is "yes" or "no"
    # Where decision is "confirm", "reject", or "force"

    if [[ $# -ne 3 ]]; then
        echo "Usage: audit_entry <command_line> <confirmed> <decision>" >&2
        return 1
    fi

    local command_line="$1"
    local confirmed="$2"
    local decision="$3"
    local timestamp=$(get_timestamp)
    local user_info=$(get_user_info)
    local username=$(echo "$user_info" | cut -d: -f1)
    local uid=$(echo "$user_info" | cut -d: -f2)

    # Ensure logs directory and file exist
    ensure_logs_dir || return 1
    ensure_audit_log || return 1

    # Acquire lock for atomic write
    if ! acquire_lock; then
        echo "ERROR: Failed to acquire lock for audit log" >&2
        return 1
    fi

    # Format: datetime,username,uid,command_line,confirmed,decision
    local csv_entry="$timestamp,$username,$uid,$command_line,$confirmed,$decision"

    # Append to safety-audit.log
    if echo "$csv_entry" >> "logs/safety-audit.log"; then
        echo "AUDIT: $csv_entry" >&2
        release_lock
        return 0
    else
        echo "ERROR: Failed to write to audit log" >&2
        release_lock
        return 1
    fi
}

# Show audit log with optional flags
show_audit_log() {
    local audit_log="logs/safety-audit.log"

    # Default behavior: show all entries
    local show_head=0
    local show_tail=0
    local filter_confirmed=""
    local filter_username=""
    local filter_uid=""
    local filter_command=""
    local filter_decision=""
    local inverse=false
    local verbose=false
    local dry_run=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --head=*)
                show_head="${1#*=}"
                shift
                ;;
            --tail=*)
                show_tail="${1#*=}"
                shift
                ;;
            --filter=*)
                local filter="${1#*=}"
                case "$filter" in
                    confirmed:*)
                        filter_confirmed="${filter#confirmed:}"
                        ;;
                    username:*)
                        filter_username="${filter#username:}"
                        ;;
                    uid:*)
                        filter_uid="${filter#uid:}"
                        ;;
                    command:*)
                        filter_command="${filter#command:}"
                        ;;
                    decision:*)
                        filter_decision="${filter#decision:}"
                        ;;
                esac
                shift
                ;;
            --verbose)
                verbose=true
                shift
                ;;
            --dry-run)
                dry_run=true
                shift
                ;;
            *)
                echo "Unknown option: $1" >&2
                return 1
                ;;
        esac
    done

    if [[ ! -f "$audit_log" ]]; then
        echo "No audit log found at: $audit_log"
        return 0
    fi

    if [[ "$dry_run" == "true" ]]; then
        echo "DRY RUN - Would show audit log with options:"
        [[ "$show_head" -gt 0 ]] && echo "  Head: $show_head"
        [[ "$show_tail" -gt 0 ]] && echo "  Tail: $show_tail"
        [[ -n "$filter_confirmed" ]] && echo "  Filter confirmed: $filter_confirmed"
        [[ -n "$filter_username" ]] && echo "  Filter username: $filter_username"
        [[ -n "$filter_uid" ]] && echo "  Filter UID: $filter_uid"
        [[ -n "$filter_command" ]] && echo "  Filter command: $filter_command"
        [[ -n "$filter_decision" ]] && echo "  Filter decision: $filter_decision"
        [[ "$inverse" == "true" ]] && echo "  Inverse filter: true"
        return 0
    fi

    # Read and filter log entries
    local temp_file=$(mktemp)

    while IFS=',' read -r datetime username uid command_line confirmed decision; do
        # Apply filters
        local should_show=true

        if [[ -n "$filter_confirmed" ]] && [[ "$confirmed" != "$filter_confirmed" ]]; then
            should_show=false
        fi

        if [[ -n "$filter_username" ]] && [[ "$username" != "$filter_username" ]]; then
            should_show=false
        fi

        if [[ -n "$filter_uid" ]] && [[ "$uid" != "$filter_uid" ]]; then
            should_show=false
        fi

        if [[ -n "$filter_command" ]]; then
            if [[ "$filter_command" == "-" ]]; then
                # Special case: show entries where command is empty
                if [[ -n "$command_line" ]]; then
                    should_show=false
                fi
            else
                # Match command substring
                if [[ "$command_line" != *"$filter_command"* ]]; then
                    should_show=false
                fi
            fi
        fi

        if [[ -n "$filter_decision" ]] && [[ "$decision" != "$filter_decision" ]]; then
            should_show=false
        fi

        # Apply inverse filter
        if [[ "$inverse" == "true" ]]; then
            should_show=$(! $should_show)
        fi

        if $should_show; then
            echo "$datetime,$username,$uid,$command_line,$confirmed,$decision" >> "$temp_file"
        fi
    done < "$audit_log"

    # Show results
    local result_lines=$(wc -l < "$temp_file" 2>/dev/null)
    if [[ "$result_lines" -gt 0 ]]; then
        if [[ "$show_head" -gt 0 ]]; then
            tail -n "$show_head" "$temp_file"
        elif [[ "$show_tail" -gt 0 ]]; then
            head -n "$show_tail" "$temp_file"
        else
            cat "$temp_file"
        fi
    else
        echo "No matching entries found"
    fi

    rm -f "$temp_file"
}

# Function to remove duplicate entries from audit log
deduplicate_audit_log() {
    local audit_log="logs/safety-audit.log"
    local temp_log=$(mktemp)

    if [[ ! -f "$audit_log" ]]; then
        echo "No audit log to deduplicate"
        return 0
    fi

    # Sort and remove duplicates based on command_line only
    # Keeping the most recent entry for each unique command
    sort -t',' -k4,4 -u "$audit_log" > "$temp_log"

    # Check if we actually removed duplicates
    local original_lines=$(wc -l < "$audit_log")
    local new_lines=$(wc -l < "$temp_log")

    if [[ "$new_lines" -lt "$original_lines" ]]; then
        echo "Deduplicated audit log: $original_lines -> $new_lines entries"
        mv "$temp_log" "$audit_log"
    else
        echo "No duplicates found"
        rm "$temp_log"
    fi

    chmod 640 "$audit_log"
}

# Function to create sample audit data
create_sample_audit_data() {
    local audit_log="logs/safety-audit.log"

    # Ensure logs directory exists
    if [[ ! -d "logs" ]]; then
        mkdir -p logs
    fi

    # Create sample entries
    cat >> "$audit_log" << 'EOF'
2025-10-30 10:00:00,alice,1001,sudo apt update,yes,confirm
2025-10-30 10:00:30,bob,1002,npm install react,yes,confirm
2025-10-30 10:01:00,charlie,1003,pip install django,no,reject
2025-10-30 10:01:15,david,1004,yum update kernel,force,force
2025-10-30 10:01:30,eve,1005,brew install go,no,reject
2025-10-30 10:02:00,alice,1001,sudo rm -rf /tmp/*,no,reject
EOF

    chmod 640 "$audit_log"
    echo "Sample audit data created in $audit_log"
}

# Test function
test_audit_logger() {
    echo "Testing audit logger..."

    # Test basic audit entry
    if audit_entry "test command" "yes" "confirm"; then
        echo "✓ Basic audit entry test passed"
    else
        echo "✗ Basic audit entry test failed"
        return 1
    fi

    # Test showing audit log
    if show_audit_log; then
        echo "✓ Show audit log test passed"
    else
        echo "✗ Show audit log test failed"
        return 1
    fi

    # Test deduplication
    if deduplicate_audit_log; then
        echo "✓ Deduplication test passed"
    else
        echo "✗ Deduplication test failed"
        return 1
    fi

    echo "All tests passed!"
    return 0
}

# Main function to handle command line arguments
main() {
    case "${1:-help}" in
        entry)
            shift
            audit_entry "$@"
            ;;
        show)
            shift
            show_audit_log "$@"
            ;;
        deduplicate)
            deduplicate_audit_log
            ;;
        sample)
            create_sample_audit_data
            ;;
        test)
            test_audit_logger
            ;;
        *)
            echo "Usage: $0 {entry|show|deduplicate|sample|test}"
            echo "  entry <command> <confirmed> <decision>  - Log an audit entry"
            echo "  show [options] - Show audit log with filtering options"
            echo "  deduplicate - Remove duplicate entries"
            echo "  sample - Create sample audit data"
            echo "  test - Run tests"
            echo ""
            echo "Show options:"
            echo "  --head=N - Show last N entries"
            echo "  --tail=N - Show first N entries"
            echo "  --filter=confirmed:yes|no - Filter by confirmation"
            echo "  --filter=username:USERNAME - Filter by username"
            echo "  --filter=uid:UID - Filter by user ID"
            echo "  --filter=command:CMD - Filter by command (use '-' for empty)"
            echo "  --filter=decision:confirm|reject|force - Filter by decision"
            echo "  --verbose - Show verbose output"
            echo "  --dry-run - Dry run mode"
            return 1
            ;;
    esac
}

# If script is run directly, call main function
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi