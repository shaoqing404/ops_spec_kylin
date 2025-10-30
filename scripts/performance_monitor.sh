#!/usr/bin/env bash
# Project Sentinel - Performance Monitor
# 功能：采集 CPU/内存/磁盘等基础指标并写入日志

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PERF_LOG="${REPO_ROOT}/logs/performance.log"

SAMPLE_INTERVAL=5
SAMPLE_COUNT=1

log_info() { printf '[INFO] %s\n' "$*"; }

gather_metrics() {
    local timestamp cpu_load mem_usage disk_usage
    timestamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    cpu_load="$(uptime | awk -F'load average:' '{print $2}' | xargs)"
    mem_usage="$(free -m | awk '/Mem:/ {printf "%d/%dMB", $3, $2}')"
    disk_usage="$(df -h / | awk 'NR==2 {print $5 " (" $3 "/" $2 ")"}')"

    printf '%s\tcpu=%s\tmemory=%s\tdisk=%s\n' "$timestamp" "$cpu_load" "$mem_usage" "$disk_usage"
}

append_log() {
    mkdir -p "$(dirname "$PERF_LOG")"
    gather_metrics >> "$PERF_LOG"
}

print_help() {
    cat <<'EOF'
性能监控脚本

Usage: performance_monitor.sh [OPTIONS]

Options:
  --interval SECONDS   采样间隔 (默认 5s)
  --count N            采样次数 (默认 1 次)
  --help               显示帮助信息

示例:
  ./scripts/performance_monitor.sh --interval 10 --count 6
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --interval)
                SAMPLE_INTERVAL="$2"
                shift 2
                ;;
            --count)
                SAMPLE_COUNT="$2"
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

main() {
    parse_args "$@"
    log_info "开始采集性能指标 (interval=${SAMPLE_INTERVAL}s count=${SAMPLE_COUNT})"
    for ((i=0; i<SAMPLE_COUNT; i++)); do
        append_log
        (( i < SAMPLE_COUNT - 1 )) && sleep "$SAMPLE_INTERVAL"
    done
    log_info "采集完成，日志写入 ${PERF_LOG}"
}

main "$@"
