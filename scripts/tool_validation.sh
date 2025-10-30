#!/usr/bin/env bash
# Project Sentinel - Tool Validation Helper
# 功能：检查监控与安全工具是否正确安装

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MONITORING_CONFIG="${REPO_ROOT}/configs/tools/monitoring.json"
SECURITY_CONFIG="${REPO_ROOT}/configs/tools/security.json"

OUTPUT_FORMAT="text"
DECLARE_CATEGORIES=()

log_info() { printf '[INFO] %s\n' "$*"; }
log_ok()   { printf '[OK] %s\n' "$*"; }
log_fail() { printf '[FAIL] %s\n' "$*" >&2; }

require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        log_fail "jq 未安装，无法解析配置"
        exit 1
    fi
}

collect_checks() {
    local file="$1"
    [[ -f "$file" ]] || return
    jq -r '.binary_checks // [] | .[]' "$file" 2>/dev/null
}

validate_category() {
    local name="$1"
    local config="$2"
    local missing=()
    local present=()

    while read -r binary; do
        [[ -z "$binary" ]] && continue
        if command -v "$binary" >/dev/null 2>&1; then
            present+=("$binary")
        else
            missing+=("$binary")
        fi
    done <<< "$(collect_checks "$config")"

    printf '{"category":"%s","present":%s,"missing":%s}\n' \
        "$name" \
        "$(printf '%s\n' "${present[@]}" | jq -R . | jq -s .)" \
        "$(printf '%s\n' "${missing[@]}" | jq -R . | jq -s .)"
}

print_text_report() {
    local json="$1"
    local present missing
    present=$(echo "$json" | jq -r '.present[]?' 2>/dev/null || true)
    missing=$(echo "$json" | jq -r '.missing[]?' 2>/dev/null || true)
    local category
    category=$(echo "$json" | jq -r '.category')

    log_info "类别: $category"
    if [[ -n "$present" ]]; then
        log_ok "可用工具:"
        while read -r bin; do
            [[ -z "$bin" ]] && continue
            log_ok "  - $bin"
        done <<< "$present"
    fi

    if [[ -n "$missing" ]]; then
        log_fail "缺失工具:"
        while read -r bin; do
            [[ -z "$bin" ]] && continue
            log_fail "  - $bin"
        done <<< "$missing"
        return 1
    fi

    return 0
}

print_help() {
    cat <<'EOF'
工具校验脚本

Usage: tool_validation.sh [OPTIONS]

Options:
  --category monitoring   仅校验监控工具
  --category security     仅校验安全工具
  --json                  以JSON格式输出
  --help                  显示此帮助信息

示例:
  ./scripts/tool_validation.sh --category monitoring
  ./scripts/tool_validation.sh --json
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --category)
                DECLARE_CATEGORIES+=("$2")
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
                log_fail "未知参数: $1"
                print_help
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"
    require_jq

    if [[ ${#DECLARE_CATEGORIES[@]} -eq 0 ]]; then
        DECLARE_CATEGORIES=("monitoring" "security")
    fi

    local payloads=()
    local overall_status=0

    for category in "${DECLARE_CATEGORIES[@]}"; do
        local config_path=""
        case "$category" in
            monitoring)
                config_path="$MONITORING_CONFIG"
                ;;
            security)
                config_path="$SECURITY_CONFIG"
                ;;
            *)
                log_fail "未知类别: $category"
                exit 1
                ;;
        esac

        if [[ ! -f "$config_path" ]]; then
            log_fail "配置文件不存在: $config_path"
            overall_status=1
            continue
        fi

        local result
        result=$(validate_category "$category" "$config_path")
        payloads+=("$result")

        if [[ "$OUTPUT_FORMAT" == "text" ]]; then
            if ! print_text_report "$result"; then
                overall_status=1
            fi
        fi
    done

    if [[ "$OUTPUT_FORMAT" == "json" ]]; then
        printf '%s\n' "${payloads[@]}" | jq -s .
    fi

    exit $overall_status
}

main "$@"
