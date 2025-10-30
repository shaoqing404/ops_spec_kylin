#!/usr/bin/env bash
# Project Sentinel - Monitoring Toolkit Orchestrator
# 功能：安装与校验监控工具集，支持多包管理器与离线配置

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEFAULT_CONFIG="${REPO_ROOT}/configs/tools/monitoring.json"
PERFORMANCE_LOG="${REPO_ROOT}/logs/performance.log"

CONFIG_PATH="${MONITORING_CONFIG_PATH:-$DEFAULT_CONFIG}"
DRY_RUN=false
INCLUDE_OPTIONAL=false
ACTION="help"

log_info()  { printf '[INFO] %s\n' "$*"; }
log_warn()  { printf '[WARN] %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }
log_ok()    { printf '[OK] %s\n' "$*"; }

require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        log_error "jq 未安装，无法解析监控工具配置"
        exit 1
    fi
}

detect_package_manager() {
    for pm in apt-get apt dnf yum zypper pacman; do
        if command -v "$pm" >/dev/null 2>&1; then
            echo "$pm"
            return 0
        fi
    done
    log_error "未检测到受支持的包管理器 (apt/dnf/yum/zypper/pacman)"
    exit 1
}

load_package_list() {
    local pm="$1"
    local section="$2"
    [[ -f "$CONFIG_PATH" ]] || return 1
    require_jq
    jq -r --arg pm "$pm" --arg section "$section" '.packages[$pm] // [] | @sh' "$CONFIG_PATH" | tr -d "'"
}

load_optional_list() {
    local pm="$1"
    [[ -f "$CONFIG_PATH" ]] || return 1
    require_jq
    jq -r --arg pm "$pm" '.optional_packages[$pm] // [] | @sh' "$CONFIG_PATH" | tr -d "'"
}

load_checks() {
    [[ -f "$CONFIG_PATH" ]] || return 1
    require_jq
    jq -r '.binary_checks // [] | .[]' "$CONFIG_PATH" 2>/dev/null
}

install_packages() {
    local pm="$1"; shift
    local packages=("$@")

    if [[ ${#packages[@]} -eq 0 ]]; then
        log_warn "未找到需要安装的监控工具"
        return 0
    fi

    log_info "将安装监控工具包: ${packages[*]}"

    if [[ "$DRY_RUN" == "true" ]]; then
        log_info "[dry-run] $pm install ${packages[*]}"
        return 0
    fi

    case "$pm" in
        apt|apt-get)
            sudo "$pm" update >/dev/null 2>&1 || true
            sudo "$pm" install -y "${packages[@]}"
            ;;
        dnf|yum)
            sudo "$pm" install -y "${packages[@]}"
            ;;
        zypper)
            sudo zypper --non-interactive refresh >/dev/null 2>&1 || true
            sudo zypper --non-interactive install "${packages[@]}"
            ;;
        pacman)
            sudo pacman -Sy --noconfirm "${packages[@]}"
            ;;
        *)
            log_error "暂不支持的包管理器: $pm"
            return 1
            ;;
    esac

    log_ok "监控工具安装完成"
}

list_packages() {
    local pm="$1"
    local base_packages optional_packages
    base_packages=$(load_package_list "$pm" "packages" || echo "")
    optional_packages=$(load_optional_list "$pm" || echo "")

    echo "当前包管理器: $pm"
    echo "基础包:"
    for pkg in $base_packages; do
        echo "  - $pkg"
    done
    if [[ -n "$optional_packages" ]]; then
        echo "可选包:"
        for pkg in $optional_packages; do
            echo "  - $pkg"
        done
    fi
}

check_status() {
    local checks optional result=0
    checks=$(load_checks || echo "htop")
    echo "监控工具可用性检查:"
    while read -r binary; do
        [[ -z "$binary" ]] && continue
        if command -v "$binary" >/dev/null 2>&1; then
            log_ok "$binary 可用"
        else
            log_warn "$binary 未找到"
            result=1
        fi
    done <<< "$checks"
    return $result
}

append_performance_log() {
    local action="$1"
    local pm="$2"
    shift 2
    local packages=("$@")
    local packages_str="${packages[*]}"
    mkdir -p "$(dirname "$PERFORMANCE_LOG")"
    printf '%s - monitoring:%s via %s -> %s\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        "$action" \
        "$pm" \
        "$packages_str" >> "$PERFORMANCE_LOG"
}

print_help() {
    cat <<'EOF'
监控工具管理脚本

Usage: monitoring.sh [OPTIONS]

Options:
  --install             安装监控工具
  --status              检查关键命令是否可用
  --list                列出当前包管理器对应的工具包
  --include-optional    在安装时包含可选工具
  --config PATH         指定配置文件 (默认: configs/tools/monitoring.json)
  --dry-run             模拟执行，不实际安装
  --help                显示帮助信息

示例:
  ./scripts/monitoring.sh --install
  ./scripts/monitoring.sh --status
  ./scripts/monitoring.sh --list --config custom.json
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --install)
                ACTION="install"
                shift
                ;;
            --status)
                ACTION="status"
                shift
                ;;
            --list)
                ACTION="list"
                shift
                ;;
            --include-optional)
                INCLUDE_OPTIONAL=true
                shift
                ;;
            --config)
                CONFIG_PATH="$2"
                shift 2
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --help|-h)
                print_help
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                print_help
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"

    if [[ "$ACTION" == "help" ]]; then
        print_help
        exit 0
    fi

    local pm
    pm=$(detect_package_manager)

    case "$ACTION" in
        install)
            local base_packages optional_packages packages=()
            base_packages=$(load_package_list "$pm" "packages" || echo "")
            for pkg in $base_packages; do
                packages+=("$pkg")
            done
            if [[ "$INCLUDE_OPTIONAL" == "true" ]]; then
                optional_packages=$(load_optional_list "$pm" || echo "")
                for pkg in $optional_packages; do
                    packages+=("$pkg")
                done
            fi
            install_packages "$pm" "${packages[@]}"
            append_performance_log "install" "$pm" "${packages[@]}"
            ;;
        status)
            check_status
            ;;
        list)
            list_packages "$pm"
            ;;
    esac
}

main "$@"
