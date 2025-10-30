#!/usr/bin/env bash
# Project Sentinel - Mode Switcher
# 功能：在安全模式与专家模式之间切换，并输出当前状态

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MODES_DIR="${REPO_ROOT}/configs/modes"
STATE_FILE="${REPO_ROOT}/configs/modes/current_mode.json"

TARGET_MODE=""
LIST_ONLY=false
SHOW_STATUS=false

# shellcheck disable=SC2317
log_info() { printf '[INFO] %s\n' "$*"; }
# shellcheck disable=SC2317
log_warn() { printf '[WARN] %s\n' "$*" >&2; }
# shellcheck disable=SC2317
log_error(){ printf '[ERROR] %s\n' "$*" >&2; }
# shellcheck disable=SC2317
log_ok()  { printf '[OK] %s\n' "$*"; }

require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        log_error "jq 未安装，无法解析模式配置"
        exit 1
    fi
}

ensure_state_file() {
    if [[ ! -f "$STATE_FILE" ]]; then
        mkdir -p "$(dirname "$STATE_FILE")"
        cp "${MODES_DIR}/safe.json" "$STATE_FILE"
    fi
}

list_modes() {
    require_jq
    for file in "${MODES_DIR}"/*.json; do
        [[ -f "$file" ]] || continue
        jq -r '"\(.mode)\t\(.description)"' "$file"
    done
}

show_status() {
    ensure_state_file
    require_jq
    jq '.' "$STATE_FILE"
}

switch_mode() {
    local mode="$1"
    local target_file="${MODES_DIR}/${mode}.json"
    if [[ ! -f "$target_file" ]]; then
        log_error "未找到模式配置: $mode"
        exit 1
    fi
    ensure_state_file
    cp "$target_file" "$STATE_FILE"
    log_ok "模式已切换为: $mode"
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --mode)
                TARGET_MODE="$2"
                shift 2
                ;;
            --list)
                LIST_ONLY=true
                shift
                ;;
            --status)
                SHOW_STATUS=true
                shift
                ;;
            --help|-h)
                cat <<'EOF'
模式切换脚本

Usage: mode_switcher.sh [OPTIONS]

Options:
  --mode MODE    切换到指定模式 (safe/expert)
  --list         列出可用模式
  --status       显示当前模式
  --help         显示帮助信息

示例:
  ./scripts/mode_switcher.sh --status
  ./scripts/mode_switcher.sh --mode expert
EOF
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"

    if [[ "$LIST_ONLY" == "true" ]]; then
        list_modes
        exit 0
    fi

    if [[ "$SHOW_STATUS" == "true" ]]; then
        show_status
        exit 0
    fi

    if [[ -n "$TARGET_MODE" ]]; then
        switch_mode "$TARGET_MODE"
        show_status
        exit 0
    fi

    log_warn "未指定操作，使用 --help 查看可用选项"
    exit 1
}

main "$@"
