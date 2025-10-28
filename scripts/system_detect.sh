#!/usr/bin/env bash
# System Detection Library - Project Sentinel
# 系统信息检测核心函数库
# 提供发行版、版本、包管理器等系统信息检测功能

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 检测发行版信息
detect_distribution() {
    local os_release="/etc/os-release"
    local lsb_release="/usr/bin/lsb_release"

    # 优先使用 /etc/os-release
    if [[ -f "$os_release" ]]; then
        log_info "使用 /etc/os-release 检测系统信息"
        local pretty_name
        local os_type
        local version_id
        pretty_name=$(grep "PRETTY_NAME" "$os_release" | cut -d'"' -f2 2>/dev/null || echo "Unknown")
        os_type=$(grep "^ID=" "$os_release" | cut -d'=' -f2 2>/dev/null || echo "unknown")
        version_id=$(grep "^VERSION_ID=" "$os_release" | cut -d'"' -f2 2>/dev/null || echo "unknown")

        echo "PRETTY_NAME=$pretty_name"
        echo "OS_TYPE=$os_type"
        echo "VERSION_ID=$version_id"
        return 0
    fi

    # 回退到 lsb_release
    if [[ -x "$lsb_release" ]]; then
        log_info "回退到 lsb_release 检测"
        local pretty_name
        local os_type
        local version_id
        pretty_name=$($lsb_release -d | cut -f2)
        os_type=$($lsb_release -i | cut -f2 | tr '[:upper:]' '[:lower:]')
        version_id=$($lsb_release -r | cut -f2)

        echo "PRETTY_NAME=$pretty_name"
        echo "OS_TYPE=$os_type"
        echo "VERSION_ID=$version_id"
        return 0
    fi

    # 最后回退到 uname
    log_warning "回退到 uname 检测"
    local pretty_name="Generic Linux"
    local os_type="generic"
    local version_id="unknown"

    echo "PRETTY_NAME=$pretty_name"
    echo "OS_TYPE=$os_type"
    echo "VERSION_ID=$version_id"
    return 0
}

# 检测包管理器
detect_package_manager() {
    # 检测 apt (Debian/Ubuntu/deepin等)
    if command -v apt &> /dev/null; then
        echo "apt"
        return 0
    fi

    # 检测 dnf (Fedora/RHEL/CentOS等)
    if command -v dnf &> /dev/null; then
        echo "dnf"
        return 0
    fi

    # 检测 yum (旧版RHEL/CentOS)
    if command -v yum &> /dev/null; then
        echo "yum"
        return 0
    fi

    # 检测 zypper (SUSE/openSUSE)
    if command -v zypper &> /dev/null; then
        echo "zypper"
        return 0
    fi

    # 检测 pacman (Arch Linux)
    if command -v pacman &> /dev/null; then
        echo "pacman"
        return 0
    fi

    # 未检测到支持的包管理器
    echo "unsupported"
    return 1
}

# 检测系统架构
detect_architecture() {
    local arch
    arch=$(uname -m)

    case "$arch" in
        x86_64|x86_64:x86_64)
            echo "x86_64"
            ;;
        aarch64|arm64)
            echo "arm64"
            ;;
        i386|i686)
            echo "x86"
            ;;
        *)
            echo "unknown"
            ;;
    esac
}

# 检测网络状态
detect_network_status() {
    # 测试网络连接
    if ping -q -c 1 -W 3 8.8.8.8 &>/dev/null; then
        echo "online"
    else
        echo "offline"
    fi
}

# 检测磁盘空间
detect_disk_space() {
    local root_usage
    local available_gb
    root_usage=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')
    available_gb=$(df -BG / | tail -1 | awk '{print $4}' | sed 's/G//')

    echo "ROOT_USAGE=$root_usage"
    echo "AVAILABLE_GB=$available_gb"
}

# 获取完整的系统信息
get_system_info() {
    local quiet="${1:-false}"

    if [[ "$quiet" != "true" ]]; then
        log_info "收集系统信息..."
    fi

    # 检测基本信息
    local detection_output
    local pretty_name
    local os_type
    local version_id
    local package_manager
    local architecture
    local network_status
    local disk_info
    local disk_usage
    local available_gb

    detection_output=$(detect_distribution)
    pretty_name=$(echo "$detection_output" | grep "^PRETTY_NAME=" | cut -d'=' -f2)
    os_type=$(echo "$detection_output" | grep "^OS_TYPE=" | cut -d'=' -f2)
    version_id=$(echo "$detection_output" | grep "^VERSION_ID=" | cut -d'=' -f2)

    package_manager=$(detect_package_manager)
    architecture=$(detect_architecture)
    network_status=$(detect_network_status)
    disk_info=$(detect_disk_space)
    disk_usage=$(echo "$disk_info" | grep "^ROOT_USAGE=" | cut -d'=' -f2)
    available_gb=$(echo "$disk_info" | grep "^AVAILABLE_GB=" | cut -d'=' -f2)

    # 构建JSON输出
    local json_output
    json_output=$(cat <<EOF
{
  "osType": "$os_type",
  "osVersion": "$version_id",
  "prettyName": "$pretty_name",
  "packageManager": "$package_manager",
  "arch": "$architecture",
  "networkStatus": "$network_status",
  "diskSpace": {
    "rootUsage": $disk_usage,
    "availableGB": $available_gb
  },
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
)

    echo "$json_output"
    return 0
}

# 检测是否为国产发行版
is_chinese_distribution() {
    local os_type="$1"

    case "$os_type" in
        deepin|uos|kylin|neokylin|uniontech)
            return 0  # 是国产发行版
            ;;
        *)
            return 1  # 不是国产发行版
            ;;
    esac
}

# 验证系统兼容性
validate_compatibility() {
    local os_type="$1"
    local package_manager="$2"

    # 检查是否支持的发行版
    if [[ "$os_type" == "unknown" ]] || [[ "$package_manager" == "unsupported" ]]; then
        error_exit "当前系统不被支持"
    fi

    log_info "系统兼容性验证通过: OS=$os_type, PM=$package_manager"
    return 0
}

# 主函数 - 显示系统信息
main() {
    log_info "系统检测库初始化完成"

    # 获取并显示系统信息
    local system_info
    system_info=$(get_system_info)

    log_success "系统信息检测完成："
    echo "$system_info" | jq .

    # 保存到日志文件
    local log_file
    log_file="/mnt/e/element_workspace/ops_spec_kylin/logs/system_info_$(date +%Y%m%d_%H%M%S).json"
    create_dir "$(dirname "$log_file")"
    echo "$system_info" > "$log_file"
    log_info "系统信息已保存到: $log_file"
}

# 参数解析
while [[ $# -gt 0 ]]; do
    case $1 in
        -j|--json)
            # 仅输出JSON格式（静默模式）
            get_system_info "true"
            exit 0
            ;;
        -r|--raw)
            # 原始检测输出
            detect_distribution
            echo "Package Manager: $(detect_package_manager)"
            echo "Architecture: $(detect_architecture)"
            echo "Network Status: $(detect_network_status)"
            exit 0
            ;;
        -h|--help)
            echo "用法: $0 [选项]"
            echo "选项:"
            echo "  -j, --json  仅输出JSON格式"
            echo "  -r, --raw   原始检测输出"
            echo "  -h, --help  显示此帮助"
            exit 0
            ;;
        *)
            error_exit "未知参数: $1"
            ;;
    esac
    shift
done

# 执行主函数
main "$@"