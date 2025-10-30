#!/usr/bin/env bash
# Project Sentinel - Offline Detector
# 功能：检测当前网络连通性并输出可供自动化使用的状态信息

set -Eeuo pipefail

TIMEOUT=3
OUTPUT_FORMAT="text"

TARGETS=(
    "https://mirrors.tuna.tsinghua.edu.cn"
    "https://mirrors.ustc.edu.cn"
    "https://www.baidu.com"
    "https://8.8.8.8"
)

log_info() { printf '[INFO] %s\n' "$*"; }
log_warn() { printf '[WARN] %s\n' "$*" >&2; }

check_target() {
    local url="$1"
    if curl -s --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" -o /dev/null "$url"; then
        echo "online"
    else
        echo "offline"
    fi
}

generate_json() {
    local overall="$1"; shift
    local entries=()
    local target status
    while [[ $# -gt 0 ]]; do
        target="$1"; status="$2"
        entries+=("{\"target\":\"$target\",\"status\":\"$status\"}")
        shift 2
    done
    printf '{"status":"%s","timeout_seconds":%d,"targets":[%s]}\n' \
        "$overall" "$TIMEOUT" "$(IFS=,; echo "${entries[*]}")"
}

print_help() {
    cat <<'EOF'
离线检测脚本

Usage: offline_detector.sh [OPTIONS]

Options:
  --timeout SECONDS   设置单个目标测试超时时间 (默认: 3)
  --json              以JSON格式输出
  --help              显示此帮助信息

返回码:
  0 表示网络可用
  1 表示部分或全部目标不可达
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --timeout)
                TIMEOUT="${2:-3}"
                shift 2
                ;;
            --json)
                OUTPUT_FORMAT="json"
                shift
                ;;
            --help|-h)
                print_help
                exit 0
                ;;
            *)
                log_warn "未知参数: $1"
                print_help
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"

    local overall="online"
    local results=()
    local status

    for target in "${TARGETS[@]}"; do
        status=$(check_target "$target")
        results+=("$target" "$status")
        if [[ "$status" != "online" ]]; then
            overall="degraded"
        fi
    done

    if [[ "$OUTPUT_FORMAT" == "json" ]]; then
        generate_json "$overall" "${results[@]}"
    else
        log_info "总体状态: $overall"
        for ((i=0; i<${#results[@]}; i+=2)); do
            printf '%-45s %s\n' "${results[i]}" "${results[i+1]}"
        done
    fi

    [[ "$overall" == "online" ]] && exit 0 || exit 1
}

main "$@"
