#!/usr/bin/env bash
# Project Sentinel - Progress Tracker
# 功能：在长时间执行的任务中输出进度提示并可写入日志

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PROGRESS_LOG="${REPO_ROOT}/logs/progress.log"

STAGE=""
TOTAL_STEPS=0
CURRENT_STEP=0
MESSAGE=""
LOG_ONLY=false

log_info() { printf '[INFO] %s\n' "$*"; }

write_log() {
    mkdir -p "$(dirname "$PROGRESS_LOG")"
    printf '%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" >> "$PROGRESS_LOG"
}

print_help() {
    cat <<'EOF'
进度跟踪脚本

Usage: progress_tracker.sh [OPTIONS]

Options:
  --stage NAME        任务阶段名称
  --total N           总步骤数
  --current K         当前完成的步骤
  --message TEXT      自定义提示信息
  --log-only          仅写入日志，不输出到控制台
  --help              显示帮助信息

示例:
  ./scripts/progress_tracker.sh --stage init --total 5 --current 1 --message "检测系统"
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --stage)
                STAGE="$2"
                shift 2
                ;;
            --total)
                TOTAL_STEPS="$2"
                shift 2
                ;;
            --current)
                CURRENT_STEP="$2"
                shift 2
                ;;
            --message)
                MESSAGE="$2"
                shift 2
                ;;
            --log-only)
                LOG_ONLY=true
                shift
                ;;
            --help|-h)
                print_help
                exit 0
                ;;
            *)
                log_info "未知参数: $1"
                print_help
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"

    local text="stage=${STAGE:-unknown}"
    if [[ "$TOTAL_STEPS" -gt 0 ]]; then
        text+=" progress=${CURRENT_STEP}/${TOTAL_STEPS}"
    fi
    if [[ -n "$MESSAGE" ]]; then
        text+=" message=${MESSAGE}"
    fi

    write_log "$text"

    if [[ "$LOG_ONLY" != "true" ]]; then
        log_info "$text"
    fi
}

main "$@"
