#!/usr/bin/env bash
# Project Sentinel - State Tracker
# 提供通用的步骤状态检测与幂等控制能力

set -Eeuo pipefail

# 允许被 source，若外部已定义 REPO_ROOT 则复用
STATE_TRACKER_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -n "${REPO_ROOT:-}" ]]; then
    STATE_TRACKER_REPO_ROOT="$REPO_ROOT"
else
    STATE_TRACKER_REPO_ROOT="$(cd "${STATE_TRACKER_SCRIPT_DIR}/.." && pwd)"
fi

STATE_TRACKER_DIR="${STATE_TRACKER_DIR:-${STATE_TRACKER_REPO_ROOT}/configs/state}"
STATE_TRACKER_FILE="${STATE_TRACKER_FILE:-${STATE_TRACKER_DIR}/steps.json}"

state_tracker_log() {
    printf '[state-tracker] %s\n' "$*" >&2
}

state_tracker_require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        state_tracker_log "缺少 jq，无法使用状态追踪功能"
        return 1
    fi
    return 0
}

state_tracker_init() {
    mkdir -p "$STATE_TRACKER_DIR"
    if [[ ! -f "$STATE_TRACKER_FILE" ]]; then
        echo '{"steps":{}}' > "$STATE_TRACKER_FILE"
    fi
}

state_tracker_is_completed() {
    local step="$1"
    state_tracker_require_jq || return 1
    state_tracker_init
    jq -e --arg step "$step" '.steps[$step].completed == true' "$STATE_TRACKER_FILE" >/dev/null 2>&1
}

state_tracker_mark_completed() {
    local step="$1"
    local description="${2:-}"
    state_tracker_require_jq || return 1
    state_tracker_init
    local timestamp
    timestamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    jq --arg step "$step" --arg desc "$description" --arg ts "$timestamp" '
        .steps[$step] = {
            "completed": true,
            "completed_at": $ts,
            "description": ($desc // "")
        }' "$STATE_TRACKER_FILE" > "${STATE_TRACKER_FILE}.tmp" && mv "${STATE_TRACKER_FILE}.tmp" "$STATE_TRACKER_FILE"
    return 0
}

state_tracker_clear() {
    local step="$1"
    state_tracker_require_jq || return 1
    state_tracker_init
    jq --arg step "$step" 'del(.steps[$step])' "$STATE_TRACKER_FILE" > "${STATE_TRACKER_FILE}.tmp" && mv "${STATE_TRACKER_FILE}.tmp" "$STATE_TRACKER_FILE"
}

state_tracker_list() {
    state_tracker_require_jq || return 1
    state_tracker_init
    jq '.' "$STATE_TRACKER_FILE"
}

state_tracker_status() {
    local step="$1"
    state_tracker_require_jq || return 1
    state_tracker_init
    jq --arg step "$step" '.steps[$step]' "$STATE_TRACKER_FILE"
}

state_tracker_help() {
    cat <<'EOF'
状态追踪工具

Usage: state_tracker.sh [OPTIONS]

Options:
  --mark STEP [DESC]    标记步骤完成，可附描述
  --clear STEP          清除步骤状态
  --status STEP         查看指定步骤状态
  --list                列出所有步骤状态
  --help                显示此帮助信息

示例:
  ./scripts/state_tracker.sh --mark gpg_initialized "GPG 初始化"
  ./scripts/state_tracker.sh --status gpg_initialized
EOF
}

state_tracker_cli() {
    local mode=""
    local step=""
    local desc=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --mark)
                mode="mark"
                step="$2"
                if [[ -n "${3:-}" && "$3" != "--"* ]]; then
                    desc="$3"
                    shift 3
                else
                    shift 2
                fi
                ;;
            --clear)
                mode="clear"
                step="$2"
                shift 2
                ;;
            --status)
                mode="status"
                step="$2"
                shift 2
                ;;
            --list)
                mode="list"
                shift
                ;;
            --help|-h)
                state_tracker_help
                exit 0
                ;;
            *)
                state_tracker_log "未知参数: $1"
                state_tracker_help
                exit 1
                ;;
        esac
    done

    case "$mode" in
        mark)
            [[ -n "$step" ]] || { state_tracker_log "缺少步骤名称"; exit 1; }
            state_tracker_mark_completed "$step" "$desc"
            ;;
        clear)
            [[ -n "$step" ]] || { state_tracker_log "缺少步骤名称"; exit 1; }
            state_tracker_clear "$step"
            ;;
        status)
            [[ -n "$step" ]] || { state_tracker_log "缺少步骤名称"; exit 1; }
            state_tracker_status "$step"
            ;;
        list)
            state_tracker_list
            ;;
        *)
            state_tracker_help
            ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    state_tracker_cli "$@"
fi
