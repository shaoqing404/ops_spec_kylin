#!/usr/bin/env bash
# Project Sentinel - Performance Benchmark
# 功能：执行轻量级基准测试并输出耗时

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PERF_LOG="${REPO_ROOT}/logs/performance.log"

BENCH_TYPE="io"
ITERATIONS=3

log_info() { printf '[INFO] %s\n' "$*"; }

measure_time() {
    local start end
    start=$(date +%s%3N)
    "$@"
    end=$(date +%s%3N)
    echo $((end - start))
}

bench_io() {
    local tmp_file
    tmp_file=$(mktemp)
    dd if=/dev/zero of="$tmp_file" bs=1M count=50 status=none
    rm -f "$tmp_file"
}

bench_cpu() {
    python3 - <<'PY' >/dev/null
import math
total=0
for i in range(1_000_00):
    total += math.sqrt(i)
PY
}

run_benchmark() {
    local label="$1"
    local command="$2"
    local i duration total=0
    for ((i=1; i<=ITERATIONS; i++)); do
        duration=$(measure_time bash -c "$command")
        log_info "$label 第${i}次耗时: ${duration}ms"
        total=$((total + duration))
    done
    echo $((total / ITERATIONS))
}

append_log() {
    local entry="$1"
    mkdir -p "$(dirname "$PERF_LOG")"
    printf '%s\tbenchmark=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$entry" >> "$PERF_LOG"
}

print_help() {
    cat <<'EOF'
性能基准测试脚本

Usage: performance_benchmark.sh [OPTIONS]

Options:
  --type io|cpu   选择基准测试类型 (默认 io)
  --iterations N  测试次数 (默认 3)
  --help          显示帮助信息

示例:
  ./scripts/performance_benchmark.sh --type cpu --iterations 5
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --type)
                BENCH_TYPE="$2"
                shift 2
                ;;
            --iterations)
                ITERATIONS="$2"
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
    local avg
    case "$BENCH_TYPE" in
        io)
            avg=$(run_benchmark "IO" "bench_io")
            append_log "io_avg=${avg}ms"
            ;;
        cpu)
            avg=$(run_benchmark "CPU" "bench_cpu")
            append_log "cpu_avg=${avg}ms"
            ;;
        *)
            log_info "未知类型: $BENCH_TYPE"
            print_help
            exit 1
            ;;
    esac
    log_info "平均耗时: ${avg}ms"
}

main "$@"
