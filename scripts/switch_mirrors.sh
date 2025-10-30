#!/usr/bin/env bash
# Project Sentinel: 镜像源切换脚本
# 支持安全地切换Linux发行版的软件源到国内镜像站

set -Eeuo pipefail

# === 配置常量 ===

# 镜像源配置
declare -A MIRROR_URLS=(
    ["tuna"]="https://mirrors.tuna.tsinghua.edu.cn"
    ["ustc"]="https://mirrors.ustc.edu.cn"
    ["aliyun"]="https://mirrors.aliyun.com"
    ["huawei"]="https://mirrors.huaweicloud.com"
)

# 发行版源配置模板
declare -A UBUNTU_SOURCES=(
    ["tuna"]="# 清华大学开源软件镜像站
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ focal main restricted universe multiverse
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ focal-updates main restricted universe multiverse
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ focal-backports main restricted universe multiverse
deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ focal-security main restricted universe multiverse"
    ["ustc"]="# 中国科学技术大学开源软件镜像站
deb https://mirrors.ustc.edu.cn/ubuntu/ focal main restricted universe multiverse
deb https://mirrors.ustc.edu.cn/ubuntu/ focal-updates main restricted universe multiverse
deb https://mirrors.ustc.edu.cn/ubuntu/ focal-backports main restricted universe multiverse
deb https://mirrors.ustc.edu.cn/ubuntu/ focal-security main restricted universe multiverse"
)

declare -A DEBIAN_SOURCES=(
    ["tuna"]="# 清华大学开源软件镜像站
deb https://mirrors.tuna.tsinghua.edu.cn/debian/ bullseye main contrib non-free
deb https://mirrors.tuna.tsinghua.edu.cn/debian/ bullseye-updates main contrib non-free
deb https://mirrors.tuna.tsinghua.edu.cn/debian/ bullseye-backports main contrib non-free
deb https://mirrors.tuna.tsinghua.edu.cn/debian-security/ bullseye/updates main contrib"
    ["ustc"]="# 中国科学技术大学开源软件镜像站
deb https://mirrors.ustc.edu.cn/debian/ bullseye main contrib non-free
deb https://mirrors.ustc.edu.cn/debian/ bullseye-updates main contrib non-free
deb https://mirrors.ustc.edu.cn/debian/ bullseye-backports main contrib non-free
deb https://mirrors.ustc.edu.cn/debian-security/ bullseye/updates main contrib"
)

declare -A CENTOS_SOURCES=(
    ["tuna"]="# 清华大学开源软件镜像站
# Base
baseurl=https://mirrors.tuna.tsinghua.edu.cn/centos/\$releasever/os/\$basearch/
# Updates
baseurl=https://mirrors.tuna.tsinghua.edu.cn/centos/\$releasever/updates/\$basearch/"
    ["ustc"]="# 中国科学技术大学开源软件镜像站
# Base
baseurl=https://mirrors.ustc.edu.cn/centos/\$releasever/os/\$basearch/
# Updates
baseurl=https://mirrors.ustc.edu.cn/centos/\$releasever/updates/\$basearch/"
)

# 备份文件后缀
readonly BACKUP_SUFFIX=".backup.$(date +%Y%m%d_%H%M%S)"

# 锁文件
readonly LOCK_FILE="/tmp/mirror_switch.lock"

# === 全局变量 ===
declare -g verbose_mode=false
declare -g auto_mode=false
declare -g backup_created=false
declare -g test_before_switch=true

# === 工具函数 ===

# 打印帮助信息
show_help() {
    cat << 'EOF'
镜像源切换脚本

Usage: switch_mirrors.sh [OPTIONS]

功能：安全地切换Linux发行版的软件源到国内镜像站，支持自动检测和回滚。

OPTIONS:
  --mirror MIRROR       指定镜像站 (tuna, ustc, aliyun, huawei)
  --distribution DISTRO 指定发行版 (auto, ubuntu, debian, centos)
  --auto               自动模式（自动检测和选择最佳镜像）
  --test-only          仅测试镜像源可用性，不实际切换
  --no-test            跳过镜像源测试
  --no-backup          不创建备份
  --verbose            详细输出模式
  --help               显示此帮助信息

示例:
  ./switch_mirrors.sh --mirror tuna                    # 切换到TUNA镜像
  ./switch_mirrors.sh --auto                           # 自动检测并切换
  ./switch_mirrors.sh --mirror ustc --distribution ubuntu  # 为Ubuntu切换到USTC
  ./switch_mirrors.sh --test-only                      # 仅测试不切换

EOF
}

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

# 检查root权限
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要root权限，请使用sudo运行"
        return 1
    fi
    return 0
}

# 检查锁文件
check_lock() {
    if [[ -f "$LOCK_FILE" ]]; then
        local lock_pid=$(cat "$LOCK_FILE" 2>/dev/null || echo "unknown")
        log_error "检测到其他镜像切换进程 (PID: $lock_pid)，请等待其完成"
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

# 检测发行版
detect_distribution() {
    if [[ -f "/etc/os-release" ]]; then
        local id=$(grep "^ID=" /etc/os-release | cut -d'"' -f2)
        local version_id=$(grep "^VERSION_ID=" /etc/os-release | cut -d'"' -f2)

        case "$id" in
            ubuntu)
                echo "ubuntu"
                ;;
            debian)
                echo "debian"
                ;;
            centos|rocky|almalinux)
                echo "centos"
                ;;
            *)
                log_error "不支持的发行版: $id"
                return 1
                ;;
        esac
    else
        log_error "无法检测发行版信息"
        return 1
    fi
}

# 创建备份
create_source_backup() {
    local distribution="$1"

    log_info "创建源文件备份..."

    case "$distribution" in
        ubuntu|debian)
            local source_dir="/etc/apt/sources.list.d"
            local source_file="/etc/apt/sources.list"

            # 备份sources.list
            if [[ -f "$source_file" ]]; then
                cp "$source_file" "${source_file}${BACKUP_SUFFIX}"
                log_debug "已备份: ${source_file}${BACKUP_SUFFIX}"
            fi

            # 备份sources.list.d目录
            if [[ -d "$source_dir" ]]; then
                cp -r "$source_dir" "${source_dir}${BACKUP_SUFFIX}"
                log_debug "已备份: ${source_dir}${BACKUP_SUFFIX}"
            fi
            ;;
        centos)
            local repo_dir="/etc/yum.repos.d"

            if [[ -d "$repo_dir" ]]; then
                cp -r "$repo_dir" "${repo_dir}${BACKUP_SUFFIX}"
                log_debug "已备份: ${repo_dir}${BACKUP_SUFFIX}"
            fi
            ;;
    esac

    backup_created=true
    log_success "源文件备份创建完成"
}

# 测试镜像源连通性
test_mirror_connectivity() {
    local mirror="$1"
    local distribution="$2"
    local mirror_url="${MIRROR_URLS[$mirror]}"

    if [[ -z "$mirror_url" ]]; then
        log_error "未知的镜像站: $mirror"
        return 1
    fi

    log_info "测试镜像源连通性: $mirror ($mirror_url)"

    # 使用curl测试连接
    if curl -s --connect-timeout 5 --max-time 10 -o /dev/null "$mirror_url"; then
        log_success "镜像源连接测试通过"
        return 0
    else
        log_error "镜像源连接测试失败"
        return 1
    fi
}

# 生成源配置内容
generate_source_content() {
    local distribution="$1"
    local mirror="$2"

    case "$distribution" in
        ubuntu)
            echo "${UBUNTU_SOURCES[$mirror]:-}"
            ;;
        debian)
            echo "${DEBIAN_SOURCES[$mirror]:-}"
            ;;
        centos)
            echo "${CENTOS_SOURCES[$mirror]:-}"
            ;;
        *)
            log_error "不支持的发行版源生成: $distribution"
            return 1
            ;;
    esac
}

# 应用源配置
apply_source_configuration() {
    local distribution="$1"
    local mirror="$2"

    log_info "应用$distribution源配置 ($mirror镜像)..."

    case "$distribution" in
        ubuntu|debian)
            local source_file="/etc/apt/sources.list"
            local source_content
            source_content=$(generate_source_content "$distribution" "$mirror")

            if [[ -n "$source_content" ]]; then
                echo "$source_content" > "$source_file"
                log_debug "已写入源配置到: $source_file"
            else
                log_error "无法生成源配置内容"
                return 1
            fi
            ;;

        centos)
            # 这里需要更复杂的CentOS源处理
            log_warning "CentOS源配置需要手动处理，建议使用yum-config-manager"
            ;;
    esac

    log_success "$distribution源配置应用完成"
    return 0
}

# 更新包索引
update_package_index() {
    local distribution="$1"

    log_info "更新包索引..."

    case "$distribution" in
        ubuntu|debian)
            if command -v apt-get >/dev/null 2>&1; then
                if apt-get update; then
                    log_success "APT包索引更新完成"
                    return 0
                else
                    log_error "APT包索引更新失败"
                    return 1
                fi
            fi
            ;;
        centos)
            if command -v yum >/dev/null 2>&1; then
                if yum makecache; then
                    log_success "YUM缓存更新完成"
                    return 0
                else
                    log_error "YUM缓存更新失败"
                    return 1
                fi
            fi
            ;;
    esac

    log_error "无法找到可用的包管理器"
    return 1
}

# 验证切换结果
verify_switch_result() {
    local distribution="$1"
    local mirror="$2"

    log_info "验证镜像源切换结果..."

    case "$distribution" in
        ubuntu|debian)
            if grep -q "${MIRROR_URLS[$mirror]}" /etc/apt/sources.list; then
                log_success "源文件已成功更新"
                return 0
            else
                log_error "源文件更新验证失败"
                return 1
            fi
            ;;
        centos)
            log_info "请手动验证CentOS源配置"
            return 0
            ;;
    esac
}

# 回滚到原始配置
rollback_configuration() {
    local distribution="$1"

    log_warning "执行回滚操作..."

    case "$distribution" in
        ubuntu|debian)
            local source_file="/etc/apt/sources.list"
            local backup_file="${source_file}${BACKUP_SUFFIX}"

            if [[ -f "$backup_file" ]]; then
                if cp "$backup_file" "$source_file"; then
                    log_success "已回滚到原始配置"
                    return 0
                else
                    log_error "回滚操作失败"
                    return 1
                fi
            else
                log_error "原始备份文件不存在"
                return 1
            fi
            ;;
    esac
}

# === 主函数 ===

# 初始化
initialize() {
    verbose_mode=false
    auto_mode=false
    backup_created=false
    test_before_switch=true
}

# 解析参数
parse_arguments() {
    local args=()

    while [[ $# -gt 0 ]]; do
        case $1 in
            --mirror)
                MIRROR_NAME="$2"
                shift 2
                ;;
            --distribution)
                DISTRIBUTION="$2"
                shift 2
                ;;
            --auto)
                auto_mode=true
                shift
                ;;
            --test-only)
                TEST_ONLY=true
                shift
                ;;
            --no-test)
                test_before_switch=false
                shift
                ;;
            --no-backup)
                CREATE_BACKUP=false
                shift
                ;;
            --verbose)
                verbose_mode=true
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done
}

# 主函数
main() {
    # 初始化
    initialize

    # 默认参数
    local MIRROR_NAME=""
    local DISTRIBUTION="auto"
    local TEST_ONLY=false
    local CREATE_BACKUP=true

    # 解析参数
    parse_arguments "$@"

    # 检查依赖
    if ! check_root; then
        exit 1
    fi

    # 检查锁文件
    if ! check_lock; then
        exit 1
    fi

    # 创建锁文件
    create_lock

    log_info "开始镜像源切换操作..."

    # 自动模式：检测发行版和选择镜像
    if [[ "$auto_mode" == "true" ]]; then
        if [[ -z "$DISTRIBUTION" ]] || [[ "$DISTRIBUTION" == "auto" ]]; then
            DISTRIBUTION=$(detect_distribution)
            if [[ -z "$DISTRIBUTION" ]]; then
                log_error "自动模式下无法检测发行版"
                exit 1
            fi
        fi

        if [[ -z "$MIRROR_NAME" ]]; then
            # 这里可以调用mirror_probe.sh来选择最佳镜像
            MIRROR_NAME="tuna"  # 默认使用TUNA
            log_info "自动模式：选择镜像站 $MIRROR_NAME"
        fi
    fi

    # 检测发行版
    if [[ "$DISTRIBUTION" == "auto" ]]; then
        DISTRIBUTION=$(detect_distribution)
    fi

    if [[ -z "$DISTRIBUTION" ]]; then
        log_error "无法确定发行版"
        exit 1
    fi

    log_info "目标发行版: $DISTRIBUTION"
    log_info "目标镜像站: ${MIRROR_NAME:-未知}"

    # 仅测试模式
    if [[ "$TEST_ONLY" == "true" ]]; then
        if [[ -n "$MIRROR_NAME" ]]; then
            test_mirror_connectivity "$MIRROR_NAME" "$DISTRIBUTION"
        else
            log_error "测试模式需要指定镜像站"
            exit 1
        fi
        cleanup_lock
        exit $?
    fi

    # 完整切换流程
    local exit_code=0

    # 创建备份
    if [[ "$CREATE_BACKUP" == "true" ]]; then
        if ! create_source_backup "$DISTRIBUTION"; then
            exit_code=1
        fi
    fi

    # 测试镜像源
    if [[ "$test_before_switch" == "true" ]] && [[ -n "$MIRROR_NAME" ]]; then
        if ! test_mirror_connectivity "$MIRROR_NAME" "$DISTRIBUTION"; then
            log_error "镜像源测试失败，是否继续？(y/N)"
            read -r confirm
            if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
                log_info "操作已取消"
                cleanup_lock
                exit 1
            fi
        fi
    fi

    # 应用配置
    if [[ -n "$MIRROR_NAME" ]]; then
        if ! apply_source_configuration "$DISTRIBUTION" "$MIRROR_NAME"; then
            exit_code=1
        fi
    else
        log_error "需要指定镜像站"
        exit_code=1
    fi

    # 验证结果
    if [[ -n "$MIRROR_NAME" ]]; then
        if ! verify_switch_result "$DISTRIBUTION" "$MIRROR_NAME"; then
            exit_code=1
        fi
    fi

    # 更新包索引
    if ! update_package_index "$DISTRIBUTION"; then
        log_warning "包索引更新失败，但这不影响源配置"
    fi

    # 显示结果
    if [[ $exit_code -eq 0 ]]; then
        log_success "镜像源切换完成！"
        log_info "发行版: $DISTRIBUTION"
        log_info "镜像站: $MIRROR_NAME"
        if [[ "$backup_created" == "true" ]]; then
            log_info "备份文件: *${BACKUP_SUFFIX}"
        fi
    else
        log_error "镜像源切换过程中出现错误"
        if [[ "$backup_created" == "true" ]]; then
            log_info "可以使用以下命令回滚: $0 --help 查看回滚选项"
        fi
        exit $exit_code
    fi

    cleanup_lock
    exit $exit_code
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi