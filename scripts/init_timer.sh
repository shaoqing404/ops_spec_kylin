#!/usr/bin/env bash
# Project Sentinel - Init Timer
# 功能：测量 /ops.init (bootstrap) 执行时间并输出报告

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PERF_LOG="${REPO_ROOT}/logs/performance.log"
DEFAULT_COMMAND="${REPO_ROOT}/scripts/bootstrap.sh --dry-run"

CUSTOM_COMMAND="$DEFAULT_COMMAND"

log_info() { printf '[INFO] %s\n' "$*"; }

print_help() {
    cat <<'EOF'
初始化耗时记录脚本

Usage: init_timer.sh [OPTIONS]

Options:
  --command "CMD"   指定要执行的初始化命令 (默认 bootstrap --dry-run)
  --help            显示帮助信息

示例:
  ./scripts/init_timer.sh
  ./scripts/init_timer.sh --command "./scripts/bootstrap.sh --offline"
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --command)
                CUSTOM_COMMAND="$2"
                shift 2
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

run_with_timer() {
    local command="$1"
    local start end duration
    start=$(date +%s)
    bash -lc "$command"
    end=$(date +%s)
    duration=$((end - start))
    echo "$duration"
}

append_log() {
    local duration="$1"
    mkdir -p "$(dirname "$PERF_LOG")"
    printf '%s\tinit_duration=%ss\tcommand=%s\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        "$duration" \
        "$CUSTOM_COMMAND" >> "$PERF_LOG"
}

main() {
    parse_args "$@"
    log_info "执行初始化命令: $CUSTOM_COMMAND"
    local elapsed
    elapsed=$(run_with_timer "$CUSTOM_COMMAND")
    append_log "$elapsed"
    log_info "初始化耗时 ${elapsed}s (记录已写入 logs/performance.log)"
}

main "$@"
