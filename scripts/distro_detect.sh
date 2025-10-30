#!/usr/bin/env bash
# Project Sentinel: 发行版检测脚本
# 实现系统信息检测和发行版识别功能
#
# 宪法原则遵循：
# ✅ 幂等性：支持重复检测，结果一致
# ✅ 安全性：只读取系统信息，不修改系统
# ✅ 最小权限：无需特殊权限
# ✅ 可观测性：详细记录检测过程

set -Eeuo pipefail

# === 脚本配置 ===

# 默认配置文件路径
readonly DEFAULT_OS_RELEASE_FILE="/etc/os-release"
readonly DEFAULT_MACHINE_ID_FILE="/etc/machine-id"

# 支持的发行版映射
declare -A DISTRIBUTION_MAPPINGS=(
    ["deepin"]="deepin"
    ["uos"]="uos"
    ["kylin"]="kylin"
    ["neokylin"]="neokylin"
    ["ubuntu"]="ubuntu"
    ["debian"]="debian"
    ["centos"]="centos"
    ["rhel"]="rhel"
    ["rocky"]="rocky"
    ["almalinux"]="almalinux"
    ["alma"]="almalinux"
    ["fedora"]="fedora"
    ["opensuse"]="opensuse"
    ["opensuse-leap"]="opensuse-leap"
    ["suse"]="suse"
    ["sles"]="suse"
    ["arch"]="arch"
    ["gentoo"]="gentoo"
    ["linuxmint"]="linuxmint"
)

# 包管理器映射
declare -A PACKAGE_MANAGER_MAPPINGS=(
    ["deepin"]="apt"
    ["ubuntu"]="apt"
    ["debian"]="apt"
    ["uos"]="apt"
    ["kylin"]="apt"
    ["linuxmint"]="apt"
    ["centos"]="yum"
    ["rocky"]="dnf"
    ["almalinux"]="dnf"
    ["alma"]="dnf"
    ["rhel"]="dnf"
    ["neokylin"]="yum"
    ["opensuse"]="zypper"
    ["opensuse-leap"]="zypper"
    ["suse"]="zypper"
    ["sles"]="zypper"
    ["fedora"]="dnf"
    ["arch"]="pacman"
    ["gentoo"]="emerge"
)

# 架构映射
declare -A ARCHITECTURE_MAPPINGS=(
    ["x86_64"]="x86_64"
    ["amd64"]="x86_64"
    ["aarch64"]="arm64"
    ["arm64"]="arm64"
    ["i386"]="i386"
    ["i686"]="i686"
)

# === 全局变量 ===
declare -g os_release_file=""
declare -g machine_id_file=""
declare -g output_format="text"
declare -g output_file=""
declare -Ag OS_DATA=()

# === 工具函数 ===

# 打印帮助信息
show_help() {
    cat << 'EOF'
发行版检测脚本

Usage: distro_detect.sh [OPTIONS]

功能：检测和识别Linux发行版信息，包括发行版名称、版本、包管理器和架构。

OPTIONS:
  --format FORMAT       输出格式 (text|json)，默认为text
  --os-release FILE     指定os-release文件路径（用于测试）
  --machine-id FILE     指定machine-id文件路径
  --output FILE         输出到文件
  --help               显示此帮助信息

FORMAT选项：
  text  - 人类可读的文本格式
  json  - 机器可读的JSON格式

示例:
  ./distro_detect.sh                    # 基本检测
  ./distro_detect.sh --format json      # JSON格式输出
  ./distro_detect.sh --output info.json # 输出到文件

EOF
}

# JSON编码函数
json_escape() {
    local string="$1"
    echo "$string" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\t/\\t/g; s/\n/\\n/g; s/\r/\\r/g'
}

# 格式化JSON输出
format_json_output() {
    local distribution="$1"
    local version="$2"
    local codename="$3"
    local package_manager="$4"
    local architecture="$5"
    local kernel_version="$6"
    local detected_at="$7"
    local machine_id="$8"

    local escaped_distribution=$(json_escape "$distribution")
    local escaped_version=$(json_escape "$version")
    local escaped_codename=$(json_escape "$codename")
    local escaped_package_manager=$(json_escape "$package_manager")
    local escaped_architecture=$(json_escape "$architecture")
    local escaped_kernel_version=$(json_escape "$kernel_version")
    local escaped_machine_id=$(json_escape "$machine_id")

    cat << EOF
{
  "id": "$escaped_machine_id",
  "distribution": "$escaped_distribution",
  "version": "$escaped_version",
  "codename": "$escaped_codename",
  "package_manager": "$escaped_package_manager",
  "architecture": "$escaped_architecture",
  "kernel_version": "$escaped_kernel_version",
  "detected_at": "$detected_at"
}
EOF
}

# 格式化文本输出
format_text_output() {
    local distribution="$1"
    local version="$2"
    local codename="$3"
    local package_manager="$4"
    local architecture="$5"
    local kernel_version="$6"
    local machine_id="$7"

    cat << EOF
发行版信息:
  发行版: ${distribution}
  版本: ${version}
  代号: ${codename}
  包管理器: ${package_manager}
  架构: ${architecture}
  内核版本: ${kernel_version}
  机器ID: ${machine_id}
EOF
}

# === 核心检测函数 ===

trim_whitespace() {
    local value="${1:-}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    echo "$value"
}

strip_inline_comment() {
    local value="${1:-}"
    if [[ "$value" == *"#"* ]]; then
        value="${value%%#*}"
    fi
    echo "$value"
}

strip_enclosing_quotes() {
    local value="${1:-}"
    if [[ ${#value} -ge 2 ]]; then
        if [[ "${value:0:1}" == '"' && "${value: -1}" == '"' ]]; then
            value="${value:1:-1}"
        elif [[ "${value:0:1}" == "'" && "${value: -1}" == "'" ]]; then
            value="${value:1:-1}"
        fi
    fi
    echo "$value"
}

sanitize_field() {
    local value="${1:-}"
    value=$(strip_inline_comment "$value")
    value=$(trim_whitespace "$value")
    value=$(strip_enclosing_quotes "$value")
    value=$(trim_whitespace "$value")
    echo "$value"
}

normalize_token() {
    local value
    value=$(sanitize_field "${1:-}")
    echo "${value,,}"
}

slugify() {
    local value
    value=$(normalize_token "${1:-}")
    value=${value// /-}
    value=${value//(/}
    value=${value//)/}
    value=${value//,/}
    value=${value//\//-}
    echo "$value"
}

load_os_release_data() {
    local file_path="$1"
    OS_DATA=()

    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        [[ -z "$key" ]] && continue
        if [[ "${key:0:1}" == "#" ]]; then
            continue
        fi
        key=$(trim_whitespace "$key")
        value=$(sanitize_field "$value")
        OS_DATA["$key"]="$value"
    done < "$file_path"
}

extract_version_from_string() {
    local input="${1:-}"
    if [[ -z "$input" ]]; then
        echo ""
        return 0
    fi

    local version
    version=$(printf '%s\n' "$input" | grep -oE '[0-9]+([.][0-9A-Za-z]+)*' | head -n 1 || true)
    echo "$version"
}

# 标准化发行版名称
normalize_distribution() {
    local id="$(normalize_token "${1:-}")"
    local id_like_raw="${2:-}"
    local fallback_name="${3:-}"

    if [[ -n "$id" ]] && [[ -n "${DISTRIBUTION_MAPPINGS[$id]:-}" ]]; then
        echo "${DISTRIBUTION_MAPPINGS[$id]}"
        return 0
    fi

    if [[ -n "$id" ]]; then
        echo "$id"
        return 0
    fi

    if [[ -n "$id_like_raw" ]]; then
        for distro in $id_like_raw; do
            local normalized_token
            normalized_token=$(normalize_token "$distro")
            if [[ -n "${DISTRIBUTION_MAPPINGS[$normalized_token]:-}" ]]; then
                echo "${DISTRIBUTION_MAPPINGS[$normalized_token]}"
                return 0
            fi
        done
    fi

    if [[ -n "$fallback_name" ]]; then
        echo "$(slugify "$fallback_name")"
        return 0
    fi

    echo "unknown"
}

# 获取包管理器
get_package_manager_for_distribution() {
    local distribution="$(normalize_token "${1:-}")"
    local id_like_raw="${2:-}"

    if [[ -n "${PACKAGE_MANAGER_MAPPINGS[$distribution]:-}" ]]; then
        echo "${PACKAGE_MANAGER_MAPPINGS[$distribution]}"
        return 0
    fi

    if [[ -n "$id_like_raw" ]]; then
        for candidate in $id_like_raw; do
            local normalized_candidate
            normalized_candidate=$(normalize_token "$candidate")
            if [[ -n "${PACKAGE_MANAGER_MAPPINGS[$normalized_candidate]:-}" ]]; then
                echo "${PACKAGE_MANAGER_MAPPINGS[$normalized_candidate]}"
                return 0
            fi
        done
    fi

    for manager in apt dnf yum zypper pacman; do
        if command -v "$manager" >/dev/null 2>&1; then
            echo "$manager"
            return 0
        fi
    done

    echo "unknown"
}

# 获取系统架构
get_system_architecture() {
    local uname_arch=$(uname -m)

    echo "${ARCHITECTURE_MAPPINGS[$uname_arch]:-$uname_arch}"
}

# 获取内核版本
get_kernel_version() {
    uname -r
}

# 生成检测时间戳
get_detection_timestamp() {
    date --iso-8601=seconds
}

# 生成机器唯一标识
generate_machine_id() {
    local file_path="${1:-$DEFAULT_MACHINE_ID_FILE}"

    if [[ -f "$file_path" ]]; then
        cat "$file_path" 2>/dev/null || echo "unknown"
    else
        # 如果没有machine-id文件，使用主机名和内核信息生成唯一标识
        echo "$(hostname)-$(uname -r)-$(uname -m)" | md5sum | cut -d' ' -f1
    fi
}

# === 主检测流程 ===

# 执行系统检测
perform_system_detection() {
    local os_release_file="${1:-$DEFAULT_OS_RELEASE_FILE}"

    if [[ ! -f "$os_release_file" ]]; then
        echo "错误：无法读取os-release文件: $os_release_file" >&2
        return 1
    fi

    load_os_release_data "$os_release_file"

    local name="${OS_DATA[NAME]:-}"
    local version="${OS_DATA[VERSION]:-}"
    local id="${OS_DATA[ID]:-}"
    local id_like="${OS_DATA[ID_LIKE]:-}"
    local version_id="${OS_DATA[VERSION_ID]:-}"
    local version_codename="${OS_DATA[VERSION_CODENAME]:-}"
    local pretty_name="${OS_DATA[PRETTY_NAME]:-}"

    local distribution
    distribution=$(normalize_distribution "$id" "$id_like" "${pretty_name:-$name}")

    local final_version="$version_id"
    if [[ -z "$final_version" ]]; then
        final_version=$(extract_version_from_string "$version")
    fi
    if [[ -z "$final_version" ]]; then
        final_version=$(extract_version_from_string "$pretty_name")
    fi
    if [[ -z "$final_version" && -n "$version" ]]; then
        final_version="$version"
    fi

    local final_codename=""
    if [[ -n "$version_codename" ]]; then
        final_codename=$(sanitize_field "$version_codename")
    fi

    local package_manager
    package_manager=$(get_package_manager_for_distribution "$distribution" "$id_like")

    local architecture
    architecture=$(get_system_architecture)

    local kernel_version
    kernel_version=$(get_kernel_version)

    local detected_at
    detected_at=$(get_detection_timestamp)

    local machine_id
    machine_id=$(generate_machine_id "$machine_id_file")

    if [[ "$output_format" == "json" ]]; then
        format_json_output "$distribution" "$final_version" "$final_codename" \
            "$package_manager" "$architecture" "$kernel_version" "$detected_at" "$machine_id"
    else
        format_text_output "$distribution" "$final_version" "$final_codename" \
            "$package_manager" "$architecture" "$kernel_version" "$machine_id"
    fi

    if [[ -n "$output_file" ]]; then
        if [[ "$output_format" == "json" ]]; then
            format_json_output "$distribution" "$final_version" "$final_codename" \
                "$package_manager" "$architecture" "$kernel_version" "$detected_at" "$machine_id" \
                > "$output_file"
        else
            format_text_output "$distribution" "$final_version" "$final_codename" \
                "$package_manager" "$architecture" "$kernel_version" "$machine_id" \
                > "$output_file"
        fi
    fi

    return 0
}

# === 验证和错误处理 ===

# 验证输入参数
validate_inputs() {
    # 验证输出格式
    if [[ "$output_format" != "text" ]] && [[ "$output_format" != "json" ]]; then
        echo "错误：无效的输出格式 '$output_format'。支持的格式: text, json" >&2
        return 1
    fi

    # 如果指定了输出文件，确保目录可写
    if [[ -n "$output_file" ]]; then
        local output_dir
        output_dir=$(dirname "$output_file")

        if [[ ! -d "$output_dir" ]]; then
            echo "错误：输出目录不存在: $output_dir" >&2
            return 1
        fi

        if [[ ! -w "$output_dir" ]]; then
            echo "错误：输出目录不可写: $output_dir" >&2
            return 1
        fi
    fi

    return 0
}

# 检查依赖
check_dependencies() {
    local missing_deps=()

    # 检查基本工具
    if ! command -v uname >/dev/null 2>&1; then
        missing_deps+=("uname")
    fi

    if [[ "$output_format" == "json" ]] && ! command -v md5sum >/dev/null 2>&1; then
        missing_deps+=("md5sum")
    fi

    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        echo "错误：缺少必需的依赖：${missing_deps[*]}" >&2
        return 1
    fi

    return 0
}

# === 主函数 ===

# 初始化脚本
initialize_script() {
    # 设置默认值
    os_release_file="${OS_RELEASE_FILE:-$DEFAULT_OS_RELEASE_FILE}"
    machine_id_file="${MACHINE_ID_FILE:-$DEFAULT_MACHINE_ID_FILE}"
    output_format="${DISTRO_DETECT_FORMAT:-text}"
    output_file=""
}

# 解析命令行参数
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --format)
                output_format="$2"
                shift 2
                ;;
            --os-release)
                os_release_file="$2"
                shift 2
                ;;
            --machine-id)
                machine_id_file="$2"
                shift 2
                ;;
            --output)
                output_file="$2"
                shift 2
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                echo "错误：未知参数 '$1'" >&2
                show_help
                exit 1
                ;;
        esac
    done
}

# 主函数
main() {
    # 初始化
    initialize_script

    # 解析参数
    parse_arguments "$@"

    # 验证输入
    if ! validate_inputs; then
        exit 1
    fi

    # 检查依赖
    if ! check_dependencies; then
        exit 1
    fi

    # 执行检测
    if ! perform_system_detection "$os_release_file"; then
        exit 1
    fi

    exit 0
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
