#!/usr/bin/env bash
# Project Sentinel: 基础函数库
# 提供通用的工具函数和常量定义
#
# 宪法原则遵循：
# ✅ 幂等性：函数设计支持重复执行
# ✅ 安全性：包含输入验证和错误处理
# ✅ 可观测性：支持详细日志记录
# ✅ 最小权限：避免不必要的系统调用

set -Eeuo pipefail

# === 常量定义 ===

# 颜色定义
readonly COLOR_RED='\033[0;31m'
readonly COLOR_GREEN='\033[0;32m'
readonly COLOR_YELLOW='\033[0;33m'
readonly COLOR_BLUE='\033[0;34m'
readonly COLOR_PURPLE='\033[0;35m'
readonly COLOR_CYAN='\033[0;36m'
readonly COLOR_RESET='\033[0m'
readonly COLOR_BOLD='\033[1m'

# 日志级别
readonly LOG_LEVEL_DEBUG=0
readonly LOG_LEVEL_INFO=1
readonly LOG_LEVEL_WARN=2
readonly LOG_LEVEL_ERROR=3
readonly LOG_LEVEL_CRITICAL=4

# 脚本元数据
if [[ -z "${SCRIPT_NAME:-}" ]]; then
    declare -g SCRIPT_NAME="${BASH_SOURCE[0]##*/}"
fi

if [[ -z "${SCRIPT_DIR:-}" ]]; then
    declare -g SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -z "${REPO_ROOT:-}" ]]; then
    declare -g REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
fi

# === 通用工具函数 ===

# 检查依赖是否安装
check_dependency() {
    local dependency="$1"
    if command -v "$dependency" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

# 安全执行命令（带错误处理）
safe_execute() {
    local cmd="$1"
    shift
    local args=("$@")

    # 验证命令存在
    if ! check_dependency "$cmd"; then
        echo "错误：命令 '$cmd' 未安装"
        return 1
    fi

    # 执行命令并捕获返回值
    if "$cmd" "${args[@]}"; then
        return 0
    else
        local exit_code=$?
        echo "错误：命令 '$cmd' 执行失败 (退出码: $exit_code)"
        return $exit_code
    fi
}

# 等待用户确认
confirm_action() {
    local prompt="${1:-"是否继续? [y/N]"}"
    local default="${2:-n}"

    echo -n "$prompt "
    read -r response

    case "$response" in
        y|Y|yes|YES|是)
            return 0
            ;;
        n|N|no|NO|否|"")
            return 1
            ;;
        *)
            echo "请输入 y 或 n"
            confirm_action "$prompt" "$default"
            ;;
    esac
}

# 交互式选择
select_option() {
    local prompt="$1"
    shift
    local options=("$@")

    echo "$prompt"
    for i in "${!options[@]}"; do
        echo "$((i+1)). ${options[$i]}"
    done

    while true; do
        echo -n "请选择选项 (1-$(( ${#options[@]} ))): "
        read -r selection

        if [[ "$selection" =~ ^[0-9]+$ ]] && \
           (( selection >= 1 && selection <= ${#options[@]} )); then
            return $((selection - 1))
        else
            echo "无效选择，请输入 1-$(( ${#options[@]} )) 之间的数字"
        fi
    done
}

# 验证文件路径
validate_path() {
    local path="$1"
    local mode="${2:-r}"  # r: 读, w: 写, x: 执行, f: 存在

    if [[ "$mode" == "f" ]] && [[ ! -e "$path" ]]; then
        return 1
    fi

    if [[ "$mode" == "r" ]] && [[ ! -r "$path" ]]; then
        return 1
    fi

    if [[ "$mode" == "w" ]] && [[ ! -w "$path" ]]; then
        return 1
    fi

    if [[ "$mode" == "x" ]] && [[ ! -x "$path" ]]; then
        return 1
    fi

    return 0
}

# 检查网络连接
test_network() {
    local host="${1:-8.8.8.8}"
    local timeout="${2:-3}"

    if ping -c 1 -W "$timeout" "$host" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

# 获取系统架构
get_architecture() {
    local arch=$(uname -m)

    case "$arch" in
        x86_64|amd64)
            echo "x86_64"
            ;;
        aarch64|arm64)
            echo "arm64"
            ;;
        *)
            echo "$arch"
            ;;
    esac
}

# 获取包管理器类型
get_package_manager() {
    if check_dependency "apt"; then
        echo "apt"
    elif check_dependency "dnf"; then
        echo "dnf"
    elif check_dependency "yum"; then
        echo "yum"
    elif check_dependency "zypper"; then
        echo "zypper"
    else
        echo "unknown"
    fi
}

# 检查是否为root权限
is_root() {
    if [[ $EUID -eq 0 ]]; then
        return 0
    else
        return 1
    fi
}

# 提升到root权限执行
run_as_root() {
    if is_root; then
        "$@"
    elif check_dependency "sudo"; then
        sudo "$@"
    else
        echo "错误：需要root权限来执行: $*"
        return 1
    fi
}

# JSON处理辅助函数（如果python可用）
json_get_value() {
    local json_data="$1"
    local key="$2"

    if check_dependency "python3"; then
        python3 -c "
import json,sys
try:
    data=json.loads('''$json_data''')
    print(data.get('''$key''',''))
except:
    print('')
"
    return $?
    else
        echo "错误：python3不可用"
        return 1
    fi
}

# 数组转字符串
array_to_string() {
    local array=("$@")
    local delimiter="${1:- }"
    local result=""

    if [[ ${#array[@]} -gt 0 ]]; then
        result="${array[0]}"
        for ((i=1; i<${#array[@]}; i++)); do
            result="${result}${delimiter}${array[i]}"
        done
    fi

    echo "$result"
}

# 字符串转大写
to_uppercase() {
    local input="$1"
    echo "$input" | tr '[:lower:]' '[:upper:]'
}

# 字符串转小写
to_lowercase() {
    local input="$1"
    echo "$input" | tr '[:upper:]' '[:lower:]'
}

# 检查字符串是否为空
is_empty() {
    local str="$1"
    if [[ -z "$str" || "$str" =~ ^[[:space:]]*$ ]]; then
        return 0
    else
        return 1
    fi
}

# 检查是否为数字
is_number() {
    local input="$1"
    if [[ "$input" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
        return 0
    else
        return 1
    fi
}

# 文件大小格式化
format_file_size() {
    local size_bytes="$1"

    if is_number "$size_bytes"; then
        local size=$size_bytes
        local units=("B" "KB" "MB" "GB" "TB")

        for unit in "${units[@]}"; do
            if (( size < 1024 )); then
                printf "%.1f%s" "$size" "$unit"
                return 0
            fi
            size=$((size / 1024))
        done
    else
        echo "未知大小"
        return 1
    fi
}

# 进度条显示
show_progress() {
    local current="$1"
    local total="$2"
    local label="${3:-进度}"

    local percent=$((current * 100 / total))
    local bar_length=50
    local filled_length=$((current * bar_length / total))

    printf "\r%s: [%*s] %d%% (%d/%d)" \
           "$label" \
           "$bar_length" \
           "$(printf '=%.0s' $(seq 1 $filled_length))" \
           "$percent" \
           "$current" \
           "$total"

    if [[ $current -eq $total ]]; then
        echo ""
    fi
}

# 等待用户输入
wait_for_input() {
    local prompt="${1:-"按回车键继续..."}"
    echo -n "$prompt"
    read -r
}

# 检测发行版信息（简化版）
get_distribution_info() {
    local os_release_file="${1:-/etc/os-release}"

    if [[ -f "$os_release_file" ]]; then
        local name=$(grep "^NAME=" "$os_release_file" 2>/dev/null | cut -d'"' -f2)
        local version=$(grep "^VERSION_ID=" "$os_release_file" 2>/dev/null | cut -d'"' -f2)
        local id=$(grep "^ID=" "$os_release_file" 2>/dev/null | cut -d'"' -f2)

        echo "$name $version ($id)"
    else
        echo "$(uname -s) $(uname -r)"
    fi
}

# 检查是否支持systemd
is_systemd_available() {
    if [[ -d "/run/systemd" ]] && check_dependency "systemctl"; then
        return 0
    else
        return 1
    fi
}

# 获取磁盘使用率
get_disk_usage() {
    local path="${1:-/}"

    if [[ -d "$path" ]]; then
        df -h "$path" | awk 'NR==2 {print $5}' | sed 's/%//'
    else
        echo "0"
    fi
}

# 检查端口是否可用
is_port_available() {
    local port="$1"

    if netstat -tulpn 2>/dev/null | grep -q ":$port "; then
        return 1
    else
        return 0
    fi
}

# 生成随机字符串
generate_random_string() {
    local length="${1:-8}"
    cat /dev/urandom | tr -dc 'a-zA-Z0-9' | fold -w $length | head -n 1
}

# === 时间和日期函数 ===

# 获取当前时间戳
get_timestamp() {
    date +"%Y%m%d_%H%M%S"
}

# 格式化时间戳
format_timestamp() {
    local timestamp="$1"
    date -d "@$timestamp" --iso-8601=seconds
}

# === 环境检查函数 ===

# 检查BASH版本
check_bash_version() {
    local required_version="$1"
    local current_version="$BASH_VERSION"

    # 简单版本比较
    if [[ "$current_version" > "$required_version" ]] || \
       [[ "$current_version" == "$required_version" ]]; then
        return 0
    else
        return 1
    fi
}

# 检查磁盘空间
check_disk_space() {
    local path="${1:-/}"
    local required_gb="$2"
    local available_gb=$(df "$path" | awk 'NR==2 {print int($4/1024/1024)}')

    if (( available_gb >= required_gb )); then
        return 0
    else
        echo "磁盘空间不足：需要 ${required_gb}GB，可用 ${available_gb}GB"
        return 1
    fi
}

# 检查内存
check_memory() {
    local required_mb="$1"
    local available_mb=$(free -m | awk 'NR==2 {print $7}')

    if (( available_mb >= required_mb )); then
        return 0
    else
        echo "内存不足：需要 ${required_mb}MB，可用 ${available_mb}MB"
        return 1
    fi
}

# === 安全函数 ===

# 清理临时文件
cleanup_temp() {
    local temp_dir="${1:-/tmp}"

    # 清理临时目录中的本脚本相关文件
    find "$temp_dir" -name "*${SCRIPT_NAME}*" -type f -delete 2>/dev/null || true
}

# 检查文件权限
check_file_permissions() {
    local file="$1"
    local required_perms="$2"

    if [[ -f "$file" ]]; then
        local perms=$(stat -c "%a" "$file")
        if [[ "$perms" == "$required_perms" ]]; then
            return 0
        else
            echo "文件权限不正确：$file (期望: $required_perms, 实际: $perms)"
            return 1
        fi
    else
        echo "文件不存在: $file"
        return 1
    fi
}

# 退出函数（带清理）
cleanup_and_exit() {
    local exit_code="${1:-0}"

    # 执行清理操作
    cleanup_temp

    # 退出
    exit $exit_code
}

# === 数学函数 ===

# 最大值
max() {
    local max="$1"
    shift
    for num in "$@"; do
        if (( num > max )); then
            max=$num
        fi
    done
    echo $max
}

# 最小值
min() {
    local min="$1"
    shift
    for num in "$@"; do
        if (( num < min )); then
            min=$num
        fi
    done
    echo $min
}

# 计算平均值
average() {
    local sum=0
    local count=0

    for num in "$@"; do
        ((sum += num))
        ((count++))
    done

    if (( count > 0 )); then
        echo $((sum / count))
    else
        echo "0"
    fi
}

# === 兼容性函数 ===

# 安全的rm命令
safe_rm() {
    local force="${1:-false}"
    shift
    local files=("$@")

    for file in "${files[@]}"; do
        if [[ -e "$file" ]]; then
            if [[ "$force" == "true" ]] || confirm_action "删除文件 $file? "; then
                rm -rf "$file"
            fi
        fi
    done
}

# 安全的mkdir
safe_mkdir() {
    local path="$1"
    local mode="${2:-0755}"

    if [[ ! -d "$path" ]]; then
        mkdir -p "$path" && chmod "$mode" "$path"
    fi
}

# === 文本处理函数 ===

# 高亮显示文本
highlight_text() {
    local text="$1"
    local color="${2:-yellow}"
    local reset_color="\033[0m"

    case "$color" in
        red)    echo -e "\033[31m$text$reset_color" ;;
        green)  echo -e "\033[32m$text$reset_color" ;;
        yellow) echo -e "\033[33m$text$reset_color" ;;
        blue)   echo -e "\033[34m$text$reset_color" ;;
        purple) echo -e "\033[35m$text$reset_color" ;;
        cyan)   echo -e "\033[36m$text$reset_color" ;;
        *)      echo "$text" ;;
    esac
}

# 包装文本输出
wrap_text() {
    local text="$1"
    local width="${2:-80}"

    echo "$text" | fold -w "$width" -s
}

# === 错误处理包装函数 ===
setup_error_handling() {
    # 设置错误处理陷阱
    trap 'handle_error $LINENO $?' ERR

    # 设置退出陷阱
    trap 'cleanup_and_exit $?' EXIT
}

# 默认错误处理器
handle_error() {
    local line_number="$1"
    local exit_code="$2"

    echo ""
    echo "错误：脚本执行失败"
    echo "文件：$SCRIPT_NAME"
    echo "行号：$line_number"
    echo "退出码：$exit_code"
    echo "请检查错误日志获取详细信息"
}
