#!/usr/bin/env bash
# Package Manager Abstraction Layer - Project Sentinel
# 包管理器抽象层
# 提供跨发行版的统一包管理接口，支持apt、dnf、zypper等

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 支持的包管理器列表
SUPPORTED_PACKAGE_MANAGERS=("apt" "dnf" "yum" "zypper" "pacman")

# 当前系统检测到的包管理器
DETECTED_PACKAGE_MANAGER=""
PACKAGE_MANAGER_VERSION=""

# 包管理器配置
PACKAGE_CACHE_DIR="${PACKAGE_CACHE_DIR:-$HOME/.ops_spec_kylin/packages}"
PACKAGE_LOG_DIR="${PACKAGE_LOG_DIR:-$HOME/.ops_spec_kylin/packages/logs}"
DEFAULT_INSTALL_TIMEOUT="${DEFAULT_INSTALL_TIMEOUT:-300}"

# 映射表：操作 -> 包管理器命令
declare -A APT_COMMANDS=(
    ["update"]="/usr/bin/apt update"
    ["upgrade"]="/usr/bin/apt upgrade -y"
    ["install"]="/usr/bin/apt install -y"
    ["remove"]="/usr/bin/apt remove -y"
    ["purge"]="/usr/bin/apt purge -y"
    ["search"]="/usr/bin/apt search"
    ["list_installed"]="/usr/bin/dpkg -l"
    ["list_upgradable"]="/usr/bin/apt list --upgradable"
    ["clean"]="/usr/bin/apt clean"
    ["autoclean"]="/usr/bin/apt autoclean"
    ["autoremove"]="/usr/bin/apt autoremove -y"
)

declare -A DNF_COMMANDS=(
    ["update"]="dnf check-update"
    ["upgrade"]="dnf upgrade -y"
    ["install"]="dnf install -y"
    ["remove"]="dnf remove -y"
    ["purge"]="dnf remove -y"
    ["search"]="dnf search"
    ["list_installed"]="dnf list installed"
    ["list_upgradable"]="dnf list updates"
    ["clean"]="dnf clean all"
    ["autoclean"]="dnf clean packages"
    ["autoremove"]="dnf autoremove -y"
)

declare -A YUM_COMMANDS=(
    ["update"]="yum check-update"
    ["upgrade"]="yum upgrade -y"
    ["install"]="yum install -y"
    ["remove"]="yum remove -y"
    ["purge"]="yum remove -y"
    ["search"]="yum search"
    ["list_installed"]="yum list installed"
    ["list_upgradable"]="yum list updates"
    ["clean"]="yum clean all"
    ["autoclean"]="yum clean packages"
    ["autoremove"]="yum autoremove -y"
)

declare -A ZYPPER_COMMANDS=(
    ["update"]="zypper refresh"
    ["upgrade"]="zypper update -y"
    ["install"]="zypper install -y"
    ["remove"]="zypper remove -y"
    ["purge"]="zypper remove -u -y"
    ["search"]="zypper search"
    ["list_installed"]="zypper search -i"
    ["list_upgradable"]="zypper list-updates"
    ["clean"]="zypper clean --all"
    ["autoclean"]="zypper clean --rc"
    ["autoremove"]="zypper packages --orphaned | xargs zypper remove -y"
)

declare -A PACMAN_COMMANDS=(
    ["update"]="pacman -Sy"
    ["upgrade"]="pacman -Su -y"
    ["install"]="pacman -S -y"
    ["remove"]="pacman -R"
    ["purge"]="pacman -Rns"
    ["search"]="pacman -Ss"
    ["list_installed"]="pacman -Q"
    ["list_upgradable"]="pacman -Qu"
    ["clean"]="pacman -Sc"
    ["autoclean"]="pacman -Scc"
    ["autoremove"]="pacman -Rns \$(pacman -Qdtq)"
)

# 初始化包管理器系统
init_package_manager() {
    log_info "初始化包管理器抽象层..."

    # 检测系统包管理器
    for pm in "${SUPPORTED_PACKAGE_MANAGERS[@]}"; do
        if command -v "$pm" &> /dev/null; then
            DETECTED_PACKAGE_MANAGER="$pm"
            log_success "检测到包管理器: $DETECTED_PACKAGE_MANAGER"
            break
        fi
    done

    if [[ -z "$DETECTED_PACKAGE_MANAGER" ]]; then
        log_error "无法检测包管理器"
        return 1
    fi

    # 创建缓存和日志目录
    create_dir "$PACKAGE_CACHE_DIR"
    create_dir "$PACKAGE_LOG_DIR"

    # 验证包管理器命令
    if ! validate_package_manager_commands; then
        log_error "包管理器命令验证失败"
        return 1
    fi

    log_success "包管理器抽象层初始化完成"
    return 0
}

# 检测系统包管理器
detect_system_package_manager() {
    local pm_priority=("apt" "dnf" "yum" "zypper" "pacman")

    for pm in "${pm_priority[@]}"; do
        if command -v "$pm" &> /dev/null; then
            DETECTED_PACKAGE_MANAGER="$pm"
            return 0
        fi
    done

    log_error "未找到支持的包管理器"
    return 1
}

# 验证包管理器命令
validate_package_manager_commands() {
    if [[ -z "$DETECTED_PACKAGE_MANAGER" ]]; then
        log_error "包管理器未检测"
        return 1
    fi

    # 检查基本命令是否存在
    case "$DETECTED_PACKAGE_MANAGER" in
        "apt")
            if ! command -v apt &> /dev/null; then
                log_error "apt 命令未找到"
                return 1
            fi
            ;;
        "dnf")
            if ! command -v dnf &> /dev/null; then
                log_error "dnf 命令未找到"
                return 1
            fi
            ;;
        "yum")
            if ! command -v yum &> /dev/null; then
                log_error "yum 命令未找到"
                return 1
            fi
            ;;
        "zypper")
            if ! command -v zypper &> /dev/null; then
                log_error "zypper 命令未找到"
                return 1
            fi
            ;;
        "pacman")
            if ! command -v pacman &> /dev/null; then
                log_error "pacman 命令未找到"
                return 1
            fi
            ;;
        *)
            log_error "不支持的包管理器: $DETECTED_PACKAGE_MANAGER"
            return 1
            ;;
    esac

    log_debug "包管理器命令验证通过"
    return 0
}

# 获取包管理器命令
get_package_manager_command() {
    local operation="$1"
    local package_manager="${2:-$DETECTED_PACKAGE_MANAGER}"

    require_param "$operation" "操作类型"

    if [[ -z "$package_manager" ]]; then
        log_error "包管理器未指定"
        return 1
    fi

    # 根据包管理器获取相应命令
    local command_array
    case "$package_manager" in
        "apt")
            command_array="${APT_COMMANDS[$operation]:-}"
            ;;
        "dnf")
            command_array="${DNF_COMMANDS[$operation]:-}"
            ;;
        "yum")
            command_array="${YUM_COMMANDS[$operation]:-}"
            ;;
        "zypper")
            command_array="${ZYPPER_COMMANDS[$operation]:-}"
            ;;
        "pacman")
            command_array="${PACMAN_COMMANDS[$operation]:-}"
            ;;
        *)
            log_error "不支持的包管理器: $package_manager"
            return 1
            ;;
    esac

    if [[ -z "$command_array" ]]; then
        log_error "操作 '$operation' 在包管理器 '$package_manager' 中未定义"
        return 1
    fi

    echo "$command_array"
    return 0
}

# 执行包管理器操作
execute_package_operation() {
    local operation="$1"
    local packages="$2"
    local package_manager="${3:-$DETECTED_PACKAGE_MANAGER}"
    local timeout="${4:-$DEFAULT_INSTALL_TIMEOUT}"

    require_param "$operation" "操作类型"
    require_param "$package_manager" "包管理器"

    log_info "执行包管理操作: $operation (包管理器: $package_manager)"

    # 获取操作命令
    local command_str
    command_str=$(get_package_manager_command "$operation" "$package_manager")

    if [[ $? -ne 0 ]]; then
        log_error "无法获取操作命令: $operation"
        return 1
    fi

    # 添加包列表（如果有的话）
    if [[ -n "$packages" ]]; then
        command_str="$command_str $packages"
    fi

    # 记录操作日志
    local log_file="$PACKAGE_LOG_DIR/${operation}_$(date +%Y%m%d_%H%M%S).log"

    # 执行操作
    log_info "执行命令: $command_str"
    timeout "$timeout" bash -c "$command_str" >> "$log_file" 2>&1

    local exit_code=$?

    if [[ $exit_code -eq 0 ]]; then
        log_success "包管理操作成功: $operation"
        log_info "操作日志: $log_file"
        return 0
    elif [[ $exit_code -eq 124 ]]; then
        log_error "包管理操作超时: $operation (超时: ${timeout}s)"
        return 124
    else
        log_error "包管理操作失败: $operation (退出码: $exit_code)"
        log_error "详细日志: $log_file"
        return $exit_code
    fi
}

# 更新包索引
update_package_index() {
    local package_manager="${1:-$DETECTED_PACKAGE_MANAGER}"

    log_info "更新包索引 (包管理器: $package_manager)"

    # 检查是否需要root权限
    if ! check_root_if_needed "$package_manager" "update"; then
        return 1
    fi

    execute_package_operation "update" "" "$package_manager"
    return $?
}

# 升级系统
upgrade_system() {
    local package_manager="${1:-$DETECTED_PACKAGE_MANAGER}"
    local force="${2:-false}"

    log_info "升级系统 (包管理器: $package_manager)"

    # 检查是否需要root权限
    if ! check_root_if_needed "$package_manager" "upgrade"; then
        return 1
    fi

    if [[ "$force" == "true" ]]; then
        # 确认操作
        echo "警告：此操作将升级所有可升级的包！"
        read -p "是否继续？(y/N): " confirm
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            log_info "操作已取消"
            return 1
        fi
    fi

    execute_package_operation "upgrade" "" "$package_manager"
    return $?
}

# 安装包列表
install_packages() {
    local packages="$1"
    local package_manager="${2:-$DETECTED_PACKAGE_MANAGER}"
    local confirm_install="${3:-true}"

    require_param "$packages" "包列表"

    log_info "安装包: $packages (包管理器: $package_manager)"

    # 检查是否需要root权限
    if ! check_root_if_needed "$package_manager" "install"; then
        return 1
    fi

    if [[ "$confirm_install" == "true" ]]; then
        # 显示将要安装的包
        log_info "将安装以下包: $packages"
        read -p "确认安装？(y/N): " confirm
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            log_info "安装已取消"
            return 1
        fi
    fi

    execute_package_operation "install" "$packages" "$package_manager"
    return $?
}

# 删除包
remove_packages() {
    local packages="$1"
    local package_manager="${2:-$DETECTED_PACKAGE_MANAGER}"
    local purge="${3:-false}"

    require_param "$packages" "包列表"

    log_info "删除包: $packages (包管理器: $package_manager)"

    # 检查是否需要root权限
    if ! check_root_if_needed "$package_manager" "remove"; then
        return 1
    fi

    local operation="remove"
    if [[ "$purge" == "true" ]]; then
        operation="purge"
    fi

    execute_package_operation "$operation" "$packages" "$package_manager"
    return $?
}

# 搜索包
search_packages() {
    local pattern="$1"
    local package_manager="${2:-$DETECTED_PACKAGE_MANAGER}"

    require_param "$pattern" "搜索模式"

    log_info "搜索包: $pattern"

    execute_package_operation "search" "$pattern" "$package_manager"
    return $?
}

# 列出已安装的包
list_installed_packages() {
    local package_manager="${1:-$DETECTED_PACKAGE_MANAGER}"

    log_info "列出已安装的包 (包管理器: $package_manager)"

    execute_package_operation "list_installed" "" "$package_manager"
    return $?
}

# 列出可升级的包
list_upgradable_packages() {
    local package_manager="${1:-$DETECTED_PACKAGE_MANAGER}"

    log_info "列出可升级的包 (包管理器: $package_manager)"

    execute_package_operation "list_upgradable" "" "$package_manager"
    return $?
}

# 清理包缓存
cleanup_package_cache() {
    local package_manager="${1:-$DETECTED_PACKAGE_MANAGER}"
    local aggressive="${2:-false}"

    log_info "清理包缓存 (包管理器: $package_manager)"

    # 检查是否需要root权限
    if ! check_root_if_needed "$package_manager" "clean"; then
        return 1
    fi

    if [[ "$aggressive" == "true" ]]; then
        execute_package_operation "autoclean" "" "$package_manager"
        return $?
    else
        execute_package_operation "clean" "" "$package_manager"
        return $?
    fi
}

# 自动移除无用包
autoremove_packages() {
    local package_manager="${1:-$DETECTED_PACKAGE_MANAGER}"

    log_info "自动移除无用包 (包管理器: $package_manager)"

    # 检查是否需要root权限
    if ! check_root_if_needed "$package_manager" "autoremove"; then
        return 1
    fi

    execute_package_operation "autoremove" "" "$package_manager"
    return $?
}

# 检查是否需要root权限
check_root_if_needed() {
    local package_manager="$1"
    local operation="$2"

    # 需要root权限的操作
    local root_operations=("install" "remove" "purge" "upgrade" "update" "clean" "autoclean" "autoremove")

    for op in "${root_operations[@]}"; do
        if [[ "$operation" == "$op" ]]; then
            if [[ $EUID -ne 0 ]]; then
                log_warning "操作 '$operation' 需要root权限，请使用sudo重新执行或在具备权限的环境运行"
                return 1
            fi
            break
        fi
    done

    return 0
}

# 创建包安装配置模板
create_package_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "apt-config")
            template_content='{
  "package_manager": "apt",
  "repositories": [
    "deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ focal main restricted universe multiverse",
    "deb https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ focal-updates main restricted universe multiverse"
  ],
  "preferences": {
    "update_index": true,
    "upgrade_system": false,
    "install_recommends": true,
    "install_suggests": false
  },
  "mirrors": {
    "primary": "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/",
    "backup": "https://mirrors.aliyun.com/ubuntu/"
  }
}'
            ;;
        "dnf-config")
            template_content='{
  "package_manager": "dnf",
  "repositories": [
    "BaseOS",
    "AppStream",
    "extras"
  ],
  "preferences": {
    "check_update": true,
    "gpgcheck": true,
    "timeout": 30
  },
  "mirrors": {
    "primary": "https://mirrors.tuna.tsinghua.edu.cn/fedora/",
    "backup": "https://mirrors.aliyun.com/fedora/"
  }
}'
            ;;
        "package-list")
            template_content='{
  "packages": {
    "essential": [
      "curl",
      "wget",
      "git",
      "vim",
      "tmux"
    ],
    "development": [
      "build-essential",
      "gcc",
      "g++",
      "make",
      "cmake"
    ],
    "security": [
      "fail2ban",
      "ufw",
      "rkhunter"
    ]
  },
  "categories": [
    "essential",
    "development",
    "security"
  ]
}'
            ;;
        *)
            log_error "未知的模板类型: $template_type"
            return 1
            ;;
    esac

    # 写入模板
    echo "$template_content" > "$output_path"
    log_success "配置模板创建成功: $output_path"
    return 0
}

# 批量安装包
install_package_batch() {
    local config_file="$1"
    local category="${2:-all}"

    require_param "$config_file" "配置文件路径"

    if [[ ! -f "$config_file" ]]; then
        log_error "配置文件不存在: $config_file"
        return 1
    fi

    log_info "批量安装包 (配置文件: $config_file, 分类: $category)"

    # 检查是否需要root权限
    check_root_if_needed "$DETECTED_PACKAGE_MANAGER" "install"

    # 从配置文件中提取包列表
    local package_list
    if command -v jq &> /dev/null; then
        if [[ "$category" == "all" ]]; then
            package_list=$(jq -r '.packages | to_entries[] | .value[]' "$config_file" | grep -v "null" | tr '\n' ' ')
        else
            package_list=$(jq -r ".packages.$category[]" "$config_file" | grep -v "null" | tr '\n' ' ')
        fi
    else
        log_error "需要 jq 工具来解析配置文件"
        return 1
    fi

    if [[ -z "$package_list" ]]; then
        log_error "配置文件中没有找到有效的包列表"
        return 1
    fi

    log_info "将安装以下包: $package_list"
    install_packages "$package_list" "$DETECTED_PACKAGE_MANAGER" "false"
    return $?
}

# 构建支持的包管理器JSON数组
build_supported_package_json() {
    local result="["
    local first="true"

    for pm in "${SUPPORTED_PACKAGE_MANAGERS[@]}"; do
        if [[ "$first" == "true" ]]; then
            result+="\"$pm\""
            first="false"
        else
            result+=", \"$pm\""
        fi
    done

    result+="]"
    echo "$result"
}

# 生成包管理报告
generate_package_report() {
    local report_file="${1:-$PACKAGE_LOG_DIR/package_report_$(date +%Y%m%d_%H%M%S).json}"

    log_info "生成包管理报告..."

    create_dir "$(dirname "$report_file")"

    if [[ -z "$DETECTED_PACKAGE_MANAGER" ]]; then
        detect_system_package_manager >/dev/null 2>&1 || true
    fi

    local detected_pm="${DETECTED_PACKAGE_MANAGER:-unknown}"
    local pm_version
    pm_version=$(get_package_manager_version)
    if [[ -z "$pm_version" ]]; then
        pm_version="unknown"
    fi

    local supported_json
    supported_json=$(build_supported_package_json)

    local package_count="unknown"
    local upgradable_count="unknown"

    local package_count_json="\"$package_count\""
    local upgradable_count_json="\"$upgradable_count\""

    local report_content
    report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "package_manager": {
      "detected": "$detected_pm",
      "version": "$pm_version",
      "supported": $supported_json
    },
    "system_status": {
      "total_packages": $package_count_json,
      "upgradable_packages": $upgradable_count_json,
      "cache_location": "$PACKAGE_CACHE_DIR",
      "log_location": "$PACKAGE_LOG_DIR"
    },
    "recent_operations": []
  }
}
EOF
)

    # 保存报告
    echo "$report_content" > "$report_file"
    log_success "包管理报告生成成功: $report_file"

    # 输出格式化报告（如果有jq）
    if command -v jq &> /dev/null; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 获取包管理器版本
get_package_manager_version() {
    if [[ -z "$DETECTED_PACKAGE_MANAGER" ]]; then
        echo "unknown"
        return 0
    fi

    case "$DETECTED_PACKAGE_MANAGER" in
        "apt")
            PACKAGE_MANAGER_VERSION=$(apt --version 2>/dev/null | head -1 | cut -d' ' -f2)
            ;;
        "dnf")
            PACKAGE_MANAGER_VERSION=$(dnf --version 2>/dev/null | head -1)
            ;;
        "yum")
            PACKAGE_MANAGER_VERSION=$(yum --version 2>/dev/null | head -1)
            ;;
        "zypper")
            PACKAGE_MANAGER_VERSION=$(zypper --version 2>/dev/null | head -1 | cut -d' ' -f2)
            ;;
        "pacman")
            PACKAGE_MANAGER_VERSION=$(pacman --version 2>/dev/null | head -1 | cut -d' ' -f3)
            ;;
        *)
            PACKAGE_MANAGER_VERSION="unknown"
            ;;
    esac

    if [[ -z "$PACKAGE_MANAGER_VERSION" ]]; then
        PACKAGE_MANAGER_VERSION="unknown"
    fi

    echo "$PACKAGE_MANAGER_VERSION"
}

# 主函数 - 显示包管理器信息
main() {
    echo "包管理器抽象层初始化完成"
    echo "当前检测到的包管理器: $DETECTED_PACKAGE_MANAGER"
    echo "支持的操作:"
    echo "  update          - 更新包索引"
    echo "  upgrade         - 升级系统"
    echo "  install         - 安装包"
    echo "  remove          - 删除包"
    echo "  purge           - 彻底删除包"
    echo "  search          - 搜索包"
    echo "  list-installed  - 列出已安装包"
    echo "  list-upgradable - 列出可升级包"
    echo "  clean           - 清理缓存"
    echo "  autoremove      - 自动移除无用包"
}

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
    return 0
fi

init_package_manager || exit $?

if [[ $# -eq 0 ]]; then
    main
    exit 0
fi

while [[ $# -gt 0 ]]; do
    case $1 in
        -p|--package-manager)
            require_param "${2:-}" "包管理器名称"
            DETECTED_PACKAGE_MANAGER="$2"
            shift 2
            ;;
        update)
            update_package_index "$DETECTED_PACKAGE_MANAGER"
            exit $?
            ;;
        upgrade)
            upgrade_system "$DETECTED_PACKAGE_MANAGER" "false"
            exit $?
            ;;
        install)
            require_param "${2:-}" "包列表"
            install_packages "$2" "$DETECTED_PACKAGE_MANAGER" "true"
            exit $?
            ;;
        remove)
            require_param "${2:-}" "包列表"
            remove_packages "$2" "$DETECTED_PACKAGE_MANAGER" "false"
            exit $?
            ;;
        purge)
            require_param "${2:-}" "包列表"
            remove_packages "$2" "$DETECTED_PACKAGE_MANAGER" "true"
            exit $?
            ;;
        search)
            require_param "${2:-}" "搜索模式"
            search_packages "$2" "$DETECTED_PACKAGE_MANAGER"
            exit $?
            ;;
        list-installed)
            list_installed_packages "$DETECTED_PACKAGE_MANAGER"
            exit $?
            ;;
        list-upgradable)
            list_upgradable_packages "$DETECTED_PACKAGE_MANAGER"
            exit $?
            ;;
        clean)
            cleanup_package_cache "$DETECTED_PACKAGE_MANAGER" "false"
            exit $?
            ;;
        autoremove)
            autoremove_packages "$DETECTED_PACKAGE_MANAGER"
            exit $?
            ;;
        --report)
            require_param "${2:-}" "报告文件路径"
            generate_package_report "$2"
            exit $?
            ;;
        --template)
            require_param "${2:-}" "模板类型"
            require_param "${3:-}" "输出路径"
            create_package_config_template "$2" "$3"
            exit $?
            ;;
        -h|--help)
            echo "用法: $0 [选项] [命令]"
            echo "选项:"
            echo "  -p, --package-manager NAME  指定包管理器"
            echo ""
            echo "命令:"
            echo "  update                    更新包索引"
            echo "  upgrade                   升级系统"
            echo "  install PACKAGES          安装包"
            echo "  remove PACKAGES           删除包"
            echo "  purge PACKAGES            彻底删除包"
            echo "  search PATTERN            搜索包"
            echo "  list-installed            列出已安装包"
            echo "  list-upgradable           列出可升级包"
            echo "  clean                     清理缓存"
            echo "  autoremove                自动移除无用包"
            echo "  --report FILE             生成包管理报告"
            echo "  --template TYPE PATH      创建配置模板"
            echo "  -h, --help                显示帮助"
            exit 0
            ;;
        *)
            error_exit "未知参数: $1"
            ;;
    esac
done

main
exit 0
