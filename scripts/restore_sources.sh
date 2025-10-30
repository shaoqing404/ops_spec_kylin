#!/usr/bin/env bash
# Project Sentinel: 源恢复脚本
# 功能：安全地恢复 Linux 发行版的软件源配置，支持自动检测和回滚

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly LOG_DIR="${REPO_ROOT}/logs"
readonly BACKUP_DIR="${REPO_ROOT}/configs/backup"
readonly DEFAULT_MIRRORS_DIR="${REPO_ROOT}/configs/mirrors"

# 锁文件
readonly LOCK_FILE="/tmp/source_restore.lock"

# 错误模板配置
declare -A RESTORE_STRATEGIES=(
    ["auto"]="自动检测最佳恢复策略"
    ["backup"]="从最近备份恢复"
    ["original"]="恢复原始默认源"
    ["custom"]="使用自定义配置文件"
)

# === 全局变量 ===
declare -g verbose_mode=false
declare -g dry_run_mode=false
declare -g force_mode=false
declare -g restore_strategy="auto"
declare -g custom_config_file=""
declare -g target_distribution=""

# 默认配置
DEFAULT_STRATEGY="auto"
DEFAULT_TIMEOUT=3

# === 工具函数 ===

# 日志函数
log_info() {
    echo "ℹ️  $1"
}

log_debug() {
    if [[ "$verbose_mode" == "true" ]]; then
        echo "🔍 $1"
    fi
}

log_success() {
    echo "✅ $1"
}

log_error() {
    echo "❌ $1" >&2
}

log_warning() {
    echo "⚠️  $1"
}

# 显示错误并退出
error_exit() {
    local error_msg="$1"
    local exit_code="${2:-1}"
    log_error "$error_msg"
    exit "$exit_code"
}

# 检查 root 权限
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要 root 权限，请使用 sudo 运行"
        return 1
    fi
    return 0
}

# 检查锁文件
check_lock() {
    if [[ -f "$LOCK_FILE" ]]; then
        local lock_pid=$(cat "$LOCK_FILE" 2>/dev/null || echo "unknown")
        log_error "检测到其他源操作进程 (PID: $lock_pid)，请等待其完成"
        return 1
    fi
    return 0
}

# 创建锁文件
create_lock() {
    echo $$ > "$LOCK_FILE"
    trap 'rm -f "$LOCK_FILE"; exit' INT TERM EXIT
}

# 清理锁文件
cleanup_lock() {
    rm -f "$LOCK_FILE"
}

# 创建目录
create_dir() {
    local dir_path="$1"
    if [[ ! -d "$dir_path" ]]; then
        mkdir -p "$dir_path" || error_exit "无法创建目录: $dir_path"
    fi
}

# 检查文件是否存在
check_file_exists() {
    local file_path="$1"
    if [[ ! -f "$file_path" ]]; then
        error_exit "文件不存在: $file_path"
    fi
}

# 检查目录是否存在
check_dir_exists() {
    local dir_path="$1"
    if [[ ! -d "$dir_path" ]]; then
        error_exit "目录不存在: $dir_path"
    fi
}

# === 系统检测函数 ===

# 检测发行版
detect_distribution() {
    local detected=""

    if [[ -f "/etc/os-release" ]]; then
        local id=$(grep "^ID=" /etc/os-release | cut -d'"' -f2 2>/dev/null || echo "unknown")
        local version_id=$(grep "^VERSION_ID=" /etc/os-release | cut -d'"' -f2 2>/dev/null || echo "unknown")

        case "$id" in
            deepin|uos|kylin|neokylin|ubuntu|debian)
                detected="debian"
                ;;
            centos|rocky|almalinux|fedora|opensuse)
                detected="redhat"
                ;;
            *)
                log_warning "检测到不支持的发行版: $id"
                detected="unknown"
                ;;
        esac
    fi

    echo "$detected"
}

# 检测网络连接
test_network_connectivity() {
    local test_urls=("mirrors.tuna.tsinghua.edu.cn" "mirrors.ustc.edu.cn" "archive.ubuntu.com")
    local success_count=0

    for url in "${test_urls[@]}"; do
        if curl -s --connect-timeout "${DEFAULT_TIMEOUT}" --max-time "${DEFAULT_TIMEOUT}" -o /dev/null "https://$url"; then
            ((success_count++))
        fi
    done

    echo "$success_count"
}

# === 备份管理 ===

# 列出可用备份
list_available_backups() {
    local distribution="${1:-$(detect_distribution)}"

    if [[ ! -d "$BACKUP_DIR" ]]; then
        log_info "没有找到备份目录: $BACKUP_DIR"
        return 1
    fi

    log_info "可用的备份文件:"

    # 查找与发行版相关的备份
    local backup_files=($(find "$BACKUP_DIR" -name "*sources*" -o -name "*mirror*" -o -name "*apt*" -o -name "*yum*" 2>/dev/null))

    if [[ ${#backup_files[@]} -eq 0 ]]; then
        log_warning "没有找到源配置备份文件"
        return 1
    fi

    # 按时间排序
    local sorted_files=($(printf '%s\n' "${backup_files[@]}" | sort -r))

    for file in "${sorted_files[@]}"; do
        local timestamp
        if [[ "$file" =~ \.backup\.([0-9]+_[0-9]+)$ ]]; then
            timestamp="${BASH_REMATCH[1]}"
        else
            timestamp="unknown"
        fi
        local size=$(stat -c%s "$file" 2>/dev/null || echo "0")
        printf "  %-40s %8s  %s\n" "$(basename "$file")" "${size}B" "$timestamp"
    done

    return 0
}

# 获取最新备份文件
get_latest_backup() {
    local distribution="$1"
    local pattern="*sources*backup*"

    if [[ -d "$BACKUP_DIR" ]]; then
        local latest_backup=$(find "$BACKUP_DIR" -name "$pattern" -type f 2>/dev/null | sort -r | head -1)
        echo "$latest_backup"
    fi
}

# 恢复单个文件
restore_single_file() {
    local backup_file="$1"
    local target_file="$2"

    if [[ -z "$backup_file" ]] || [[ -z "$target_file" ]]; then
        error_exit "备份文件和目标文件路径不能为空"
    fi

    check_file_exists "$backup_file"

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "恢复文件" "$target_file <- $backup_file"
        return 0
    fi

    # 确保目标目录存在
    create_dir "$(dirname "$target_file")"

    # 执行恢复
    cp "$backup_file" "$target_file" || error_exit "无法恢复文件: $backup_file -> $target_file"

    log_debug "文件已恢复: $target_file"
    return 0
}

# 回滚整个源配置
rollback_source_configuration() {
    local distribution="$1"
    local backup_file="$2"

    log_info "开始回滚源配置..."

    case "$distribution" in
        "debian")
            if [[ -z "$backup_file" ]]; then
                backup_file=$(get_latest_backup "$distribution")
            fi

            if [[ -n "$backup_file" ]]; then
                # 恢复 sources.list
                local source_file="/etc/apt/sources.list"
                restore_single_file "$backup_file" "$source_file"

                # 恢复 sources.list.d 目录
                local backup_dir="${backup_file%/*}/sources.list.d${backup_file#*sources.list}"
                local target_dir="/etc/apt/sources.list.d"

                if [[ -d "$backup_dir" ]]; then
                    if [[ "$dry_run_mode" == "true" ]]; then
                        execute_dry_run "恢复目录" "$target_dir <- $backup_dir"
                    else
                        rm -rf "$target_dir"
                        cp -r "$backup_dir" "$target_dir"
                        log_debug "目录已恢复: $target_dir"
                    fi
                fi
            else
                log_warning "没有找到 Debian 备份文件"
            fi
            ;;
        "redhat")
            if [[ -z "$backup_file" ]]; then
                backup_file=$(get_latest_backup "$distribution")
            fi

            if [[ -n "$backup_file" ]]; then
                local repo_dir="/etc/yum.repos.d"
                local backup_repo_dir="${backup_file%/*}/yum.repos.d${backup_file#*yum.repos.d}"

                if [[ -d "$backup_repo_dir" ]]; then
                    if [[ "$dry_run_mode" == "true" ]]; then
                        execute_dry_run "恢复目录" "$repo_dir <- $backup_repo_dir"
                    else
                        rm -rf "$repo_dir"
                        cp -r "$backup_repo_dir" "$repo_dir"
                        log_debug "目录已恢复: $repo_dir"
                    fi
                else
                    log_warning "没有找到 YUM 仓库备份目录"
                fi
            else
                log_warning "没有找到 RedHat 备份文件"
            fi
            ;;
        *)
            log_error "不支持的发行版: $distribution"
            return 1
            ;;
    esac

    log_success "源配置回滚完成"
    return 0
}

# === 默认源配置 ===

# 生成默认 Debian 源配置
generate_default_debian_sources() {
    local distribution="${1:-debian}"
    local version="${2:-bookworm}"

    cat << EOF
# 默认 Debian 源配置
# Generated by Project Sentinel

# 主仓库
deb http://deb.debian.org/debian/ $version main
deb-src http://deb.debian.org/debian/ $version main

# 更新仓库
deb http://deb.debian.org/debian/ $version-updates main
deb-src http://deb.debian.org/debian/ $version-updates main

# 安全更新
deb http://deb.debian.org/debian-security/ $version-security main
deb-src http://deb.debian.org/debian-security/ $version-security main

EOF
}

# 生成默认 Ubuntu 源配置
generate_default_ubuntu_sources() {
    local codename="${1:-jammy}"

    cat << EOF
# 默认 Ubuntu 源配置
# Generated by Project Sentinel

# 主仓库
deb http://archive.ubuntu.com/ubuntu/ $codename main restricted
deb-src http://archive.ubuntu.com/ubuntu/ $codename main restricted

# 更新仓库
deb http://archive.ubuntu.com/ubuntu/ $codename-updates main restricted
deb-src http://archive.ubuntu.com/ubuntu/ $codename-updates main restricted

# 安全更新
deb http://archive.ubuntu.com/ubuntu/ $codename-security main restricted
deb-src http://archive.ubuntu.com/ubuntu/ $codename-security main restricted

EOF
}

# 生成默认 RedHat 源配置
generate_default_redhat_sources() {
    local distribution="${1:-centos}"
    local version="${2:-8}"

    cat << 'EOF'
# 默认 RedHat/YUM 源配置
# Generated by Project Sentinel

[base]
name=CentOS-$releasever - Base
baseurl=http://mirror.centos.org/centos/$releasever/Base/$basearch/
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-CentOS-8

[updates]
name=CentOS-$releasever - Updates
baseurl=http://mirror.centos.org/centos/$releasever/updates/$basearch/
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-CentOS-8

EOF
}

# 恢复默认源配置
restore_default_sources() {
    local distribution="$1"

    log_info "恢复默认源配置..."

    case "$distribution" in
        "debian")
            local sources_content
            sources_content=$(generate_default_debian_sources)

            if [[ "$dry_run_mode" == "true" ]]; then
                execute_dry_run "写入默认源配置" "/etc/apt/sources.list"
                return 0
            fi

            create_dir "/etc/apt"
            echo "$sources_content" > "/etc/apt/sources.list"
            log_debug "默认 Debian 源配置已写入"
            ;;
        "redhat")
            local sources_content
            sources_content=$(generate_default_redhat_sources)

            if [[ "$dry_run_mode" == "true" ]]; then
                execute_dry_run "写入默认源配置" "/etc/yum.repos.d/default.repo"
                return 0
            fi

            create_dir "/etc/yum.repos.d"
            echo "$sources_content" > "/etc/yum.repos.d/default.repo"
            log_debug "默认 RedHat 源配置已写入"
            ;;
        *)
            log_error "不支持的发行版: $distribution"
            return 1
            ;;
    esac

    log_success "默认源配置恢复完成"
    return 0
}

# === 国内镜像配置 ===

# 加载国内镜像配置
load_chinese_mirror_config() {
    local mirror_file="${1:-${DEFAULT_MIRRORS_DIR}/tuna.json}"

    if [[ ! -f "$mirror_file" ]]; then
        log_warning "镜像配置文件不存在: $mirror_file"
        return 1
    fi

    # 使用 jq 解析 JSON 配置
    if command -v jq &> /dev/null; then
        local mirror_name=$(jq -r '.name // "unknown"' "$mirror_file" 2>/dev/null)
        local mirror_url=$(jq -r '.url // ""' "$mirror_file" 2>/dev/null)

        if [[ -n "$mirror_url" && "$mirror_url" != "null" ]]; then
            echo "$mirror_url"
            return 0
        fi
    fi

    return 1
}

# 应用国内镜像配置
apply_chinese_mirror_config() {
    local distribution="$1"
    local mirror_url="$2"

    if [[ -z "$mirror_url" ]]; then
        log_warning "镜像 URL 为空，跳过配置"
        return 1
    fi

    log_info "应用国内镜像配置..."

    case "$distribution" in
        "debian")
            # 为 Debian 系统应用 TUNA 镜像
            local tuna_sources=$(cat << EOF
# 清华大学开源软件镜像站
deb $mirror_url/ubuntu/ focal main restricted universe multiverse
deb $mirror_url/ubuntu/ focal-updates main restricted universe multiverse
deb $mirror_url/ubuntu/ focal-backports main restricted universe multiverse
deb $mirror_url/ubuntu/ focal-security main restricted universe multiverse

EOF
            )

            if [[ "$dry_run_mode" == "true" ]]; then
                execute_dry_run "应用国内镜像" "/etc/apt/sources.list"
                return 0
            fi

            create_dir "/etc/apt"
            echo "$tuna_sources" > "/etc/apt/sources.list"
            log_debug "国内镜像配置已应用"
            ;;
        *)
            log_warning "暂不支持 $distribution 的自动镜像配置"
            ;;
    esac

    return 0
}

# === 恢复策略执行 ===

# 自动恢复策略
execute_auto_restore() {
    local distribution="$1"

    log_info "执行自动恢复策略..."

    # 检查网络连接
    local network_status
    network_status=$(test_network_connectivity)

    if [[ "$network_status" -gt 0 ]]; then
        log_info "网络连接正常 ($network_status/3 个测试通过)"
    else
        log_warning "网络连接异常，将使用离线备份"
    fi

    # 优先尝试从备份恢复
    if rollback_source_configuration "$distribution"; then
        log_success "从备份成功恢复源配置"
        return 0
    fi

    # 备份恢复失败时，尝试恢复默认配置
    if restore_default_sources "$distribution"; then
        log_success "成功恢复默认源配置"
        return 0
    fi

    log_error "自动恢复策略执行失败"
    return 1
}

# 备份恢复策略
execute_backup_restore() {
    local distribution="$1"
    local custom_backup="$2"

    log_info "执行备份恢复策略..."

    if [[ -n "$custom_backup" ]]; then
        if rollback_source_configuration "$distribution" "$custom_backup"; then
            log_success "从指定备份成功恢复"
            return 0
        fi
    else
        if rollback_source_configuration "$distribution"; then
            log_success "从自动检测的备份成功恢复"
            return 0
        fi
    fi

    log_error "备份恢复失败"
    return 1
}

# 自定义恢复策略
execute_custom_restore() {
    local custom_file="$1"

    if [[ -z "$custom_file" ]]; then
        log_error "需要指定自定义配置文件"
        return 1
    fi

    log_info "执行自定义恢复策略..."

    # 复制自定义配置到系统目录
    case "$(detect_distribution)" in
        "debian")
            if [[ "$dry_run_mode" == "true" ]]; then
                execute_dry_run "应用自定义配置" "/etc/apt/sources.list"
                return 0
            fi
            create_dir "/etc/apt"
            cp "$custom_file" "/etc/apt/sources.list"
            log_debug "自定义配置已应用"
            ;;
        "redhat")
            if [[ "$dry_run_mode" == "true" ]]; then
                execute_dry_run "应用自定义配置" "/etc/yum.repos.d/custom.repo"
                return 0
            fi
            create_dir "/etc/yum.repos.d"
            cp "$custom_file" "/etc/yum.repos.d/custom.repo"
            log_debug "自定义配置已应用"
            ;;
        *)
            log_error "不支持的发行版"
            return 1
            ;;
    esac

    log_success "自定义配置应用完成"
    return 0
}

# 执行源更新
update_package_index() {
    log_info "更新包索引..."

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "更新包索引" "apt-get update 或 yum makecache"
        return 0
    fi

    case "$(detect_distribution)" in
        "debian")
            if command -v apt-get >/dev/null; then
                if apt-get update; then
                    log_success "APT 包索引更新完成"
                    return 0
                else
                    log_error "APT 包索引更新失败"
                    return 1
                fi
            fi
            ;;
        "redhat")
            if command -v yum >/dev/null; then
                if yum makecache; then
                    log_success "YUM 缓存更新完成"
                    return 0
                else
                    log_error "YUM 缓存更新失败"
                    return 1
                fi
            fi
            ;;
    esac

    log_error "无法找到可用的包管理器"
    return 1
}

# 验证恢复结果
verify_restore_result() {
    local distribution="$1"

    log_info "验证恢复结果..."

    case "$distribution" in
        "debian")
            if grep -q "deb " /etc/apt/sources.list; then
                log_success "源文件验证通过"
                return 0
            else
                log_error "源文件验证失败"
                return 1
            fi
            ;;
        "redhat")
            if [[ -d "/etc/yum.repos.d" && $(ls /etc/yum.repos.d/*.repo 2>/dev/null | wc -l) -gt 0 ]]; then
                log_success "仓库文件验证通过"
                return 0
            else
                log_error "仓库文件验证失败"
                return 1
            fi
            ;;
    esac

    return 1
}

# === 参数解析与主函数 ===

# 显示帮助信息
show_help() {
    cat << 'EOF'
源恢复脚本

Usage: restore_sources.sh [OPTIONS]

功能：安全地恢复 Linux 发行版的软件源配置，支持多种恢复策略。

选项:
  --strategy STRATEGY     恢复策略 (auto, backup, original, custom)
  --distribution DISTRO   目标发行版 (auto, debian, redhat)
  --custom-file FILE      自定义配置文件路径 (用于 custom 策略)
  --backup-file FILE      指定备份文件路径 (用于 backup 策略)
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，显示将要执行的操作而不实际执行
  --force, -f           强制模式，跳过确认提示
  --list-backups         列出可用的备份文件
  --help, -h             显示此帮助信息

恢复策略说明:
  auto       自动检测最佳恢复策略（默认）
  backup     从最近备份恢复源配置
  original   恢复原始默认源配置
  custom     使用自定义配置文件

示例:
  ./restore_sources.sh                     # 使用默认自动策略
  ./restore_sources.sh --strategy backup   # 从备份恢复
  ./restore_sources.sh --list-backups      # 列出可用备份
  ./restore_sources.sh --strategy custom --custom-file /path/to/config
  ./restore_sources.sh --dry-run          # 干运行模式

EOF
}

# 解析参数
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --strategy)
                restore_strategy="$2"
                shift 2
                ;;
            --distribution)
                target_distribution="$2"
                shift 2
                ;;
            --custom-file)
                custom_config_file="$2"
                shift 2
                ;;
            --backup-file)
                backup_file="$2"
                shift 2
                ;;
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
                ;;
            --force|-f)
                force_mode=true
                shift
                ;;
            --list-backups)
                list_available_backups
                exit 0
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                echo "错误：未知参数 $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# 主函数
main() {
    local start_time=$(date +%s)

    # 解析参数
    parse_arguments "$@"

    # 检查根权限
    if ! check_root; then
        exit 1
    fi

    # 检查锁文件
    if ! check_lock; then
        exit 1
    fi

    # 创建锁文件
    create_lock

    # 检测目标发行版
    if [[ -z "$target_distribution" ]]; then
        target_distribution=$(detect_distribution)
    fi

    if [[ -z "$target_distribution" || "$target_distribution" == "unknown" ]]; then
        log_error "无法检测发行版或发行版不受支持"
        cleanup_lock
        exit 1
    fi

    log_info "开始源恢复操作..."
    log_info "目标发行版: $target_distribution"
    log_info "恢复策略: $restore_strategy"

    # 创建必需目录
    create_dir "$LOG_DIR"
    create_dir "$BACKUP_DIR"

    local restore_success=false

    # 执行相应的恢复策略
    case "$restore_strategy" in
        "auto")
            if execute_auto_restore "$target_distribution"; then
                restore_success=true
            fi
            ;;
        "backup")
            if execute_backup_restore "$target_distribution" "$backup_file"; then
                restore_success=true
            fi
            ;;
        "original")
            if restore_default_sources "$target_distribution"; then
                restore_success=true
            fi
            ;;
        "custom")
            if execute_custom_restore "$custom_config_file"; then
                restore_success=true
            fi
            ;;
        *)
            log_error "不支持的恢复策略: $restore_strategy"
            ;;
    esac

    # 如果恢复成功，可以更新包索引
    if [[ "$restore_success" == "true" ]]; then
        update_package_index
        verify_restore_result "$target_distribution"

        log_success "源恢复操作完成！"
    else
        log_error "源恢复操作失败！"
        cleanup_lock
        exit 1
    fi

    local end_time=$(date +%s)
    log_debug "操作完成，耗时: $((end_time - start_time))秒"

    cleanup_lock
    exit 0
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi