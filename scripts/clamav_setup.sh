#!/usr/bin/env bash
# Project Sentinel - ClamAV Setup Helper
# 功能：安装、更新并运行 ClamAV 扫描任务

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEFAULT_CONFIG="${REPO_ROOT}/configs/tools/security.json"
PERFORMANCE_LOG="${REPO_ROOT}/logs/performance.log"

SECURITY_CONFIG_PATH="${SECURITY_CONFIG_PATH:-$DEFAULT_CONFIG}"
DRY_RUN=false
ACTION="help"
SCAN_PATH=""

log_info()  { printf '[INFO] %s\n' "$*"; }
log_warn()  { printf '[WARN] %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }
log_ok()    { printf '[OK] %s\n' "$*"; }

require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        log_error "jq 未安装，无法解析安全工具配置"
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
    log_error "未检测到受支持的包管理器"
    exit 1
}

load_security_packages() {
    local pm="$1"
    [[ -f "$SECURITY_CONFIG_PATH" ]] || return 1
    require_jq
    jq -r --arg pm "$pm" '.packages[$pm] // [] | @sh' "$SECURITY_CONFIG_PATH" | tr -d "'"
}

run_pm_install() {
    local pm="$1"; shift
    local packages=("$@")

    if [[ ${#packages[@]} -eq 0 ]]; then
        log_warn "未在配置中找到 ClamAV 安装包"
        return 1
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        log_info "[dry-run] 安装命令: $pm install ${packages[*]}"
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

    log_ok "ClamAV 及依赖安装完成"
}

enable_services() {
    local pm="$1"
    [[ -f "$SECURITY_CONFIG_PATH" ]] || return 0
    require_jq

    local services
    services=$(jq -r --arg pm "$pm" '.services | to_entries[] | .value[]?' "$SECURITY_CONFIG_PATH" 2>/dev/null || true)

    while read -r svc; do
        [[ -z "$svc" ]] && continue
        if [[ "$DRY_RUN" == "true" ]]; then
            log_info "[dry-run] systemctl enable --now $svc"
        else
        if systemctl list-unit-files "$svc" >/dev/null 2>&1; then
            sudo systemctl enable "$svc" >/dev/null 2>&1 || true
            sudo systemctl start "$svc" >/dev/null 2>&1 || true
            log_ok "服务已启用: $svc"
        fi
        fi
    done <<< "$services"
}

update_definitions() {
    if [[ "$DRY_RUN" == "true" ]]; then
        log_info "[dry-run] freshclam"
        return 0
    fi

    if command -v freshclam >/dev/null 2>&1; then
        sudo freshclam
        log_ok "病毒库更新完成"
    else
        log_warn "freshclam 未找到，跳过病毒库更新"
    fi
}

run_scan() {
    local target="$1"
    if [[ -z "$target" ]]; then
        log_error "请使用 --scan PATH 指定扫描路径"
        exit 1
    fi
    if [[ ! -e "$target" ]]; then
        log_error "扫描目标不存在: $target"
        exit 1
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        log_info "[dry-run] clamscan -r $target"
        return 0
    fi

    if ! command -v clamscan >/dev/null 2>&1; then
        log_error "clamscan 未安装，请先执行 --install"
        exit 1
    fi

    clamscan -r "$target"
}

write_perf_log() {
    local action="$1"
    mkdir -p "$(dirname "$PERFORMANCE_LOG")"
    printf '%s - clamav:%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$action" >> "$PERFORMANCE_LOG"
}

check_status() {
    local issues=0
    for bin in clamscan freshclam; do
        if command -v "$bin" >/dev/null 2>&1; then
            log_ok "$bin 已安装"
        else
            log_warn "$bin 未找到"
            issues=1
        fi
    done

    if systemctl list-unit-files clamd@scan >/dev/null 2>&1; then
        if systemctl is-active --quiet clamd@scan; then
            log_ok "clamd@scan 运行中"
        else
            log_warn "clamd@scan 未运行"
        fi
    fi

    return $issues
}

print_help() {
    cat <<'EOF'
ClamAV 安装与维护脚本

Usage: clamav_setup.sh [OPTIONS]

Options:
  --install             安装 ClamAV 及相关安全工具
  --update              更新病毒特征库 (freshclam)
  --scan PATH           扫描指定路径
  --status              检查 ClamAV 安装状态
  --config PATH         指定安全工具配置文件
  --dry-run             模拟执行
  --help                显示帮助信息

示例:
  ./scripts/clamav_setup.sh --install
  ./scripts/clamav_setup.sh --scan /home/user
  ./scripts/clamav_setup.sh --status
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --install)
                ACTION="install"
                shift
                ;;
            --update)
                ACTION="update"
                shift
                ;;
            --scan)
                ACTION="scan"
                SCAN_PATH="${2:-}"
                shift 2
                ;;
            --status)
                ACTION="status"
                shift
                ;;
            --config)
                SECURITY_CONFIG_PATH="$2"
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
            local packages
            packages=$(load_security_packages "$pm" || echo "")
            if [[ -z "$packages" ]]; then
                log_warn "配置中未针对 $pm 指定安全工具包，将尝试默认包名"
                packages="clamav"
            fi
            read -r -a package_array <<< "$packages"
            run_pm_install "$pm" "${package_array[@]}"
            enable_services "$pm"
            write_perf_log "install"
            ;;
        update)
            update_definitions
            write_perf_log "update"
            ;;
        scan)
            run_scan "$SCAN_PATH"
            write_perf_log "scan:${SCAN_PATH}"
            ;;
        status)
            check_status
            ;;
    esac
}

main "$@"
