#!/usr/bin/env bash
# Project Sentinel: Python 环境国内镜像配置脚本
# 功能：为 Python 开发环境配置国内镜像源，包括 pip 和 conda

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly CONFIG_DIR="${REPO_ROOT}/configs"
readonly LOG_DIR="${REPO_ROOT}/logs"
readonly BACKUP_DIR="${REPO_ROOT}/configs/backup"
readonly MIRRORS_DIR="${REPO_ROOT}/configs/mirrors"

# 默认配置
DEFAULT_PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"
DEFAULT_PIP_EXTRA_INDEX_URLS=(
    "https://pypi.ustc.edu.cn/simple"
    "https://mirrors.aliyun.com/pypi/simple/"
    "https://mirrors.huaweicloud.com/repository/pypi/simple/"
)
DEFAULT_CONDA_CHANNEL_ALIAS="https://mirrors.tuna.tsinghua.edu.cn/anaconda"
DEFAULT_CONDA_CHANNELS=(
    "https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/main"
    "https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/free"
    "https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/r"
)

# === 全局变量 ===
declare -g verbose_mode=false
declare -g dry_run_mode=false
declare -g force_mode=false
declare -g install_conda=false
declare -g setup_mirrors=true
declare -g backup_enabled=true
declare -g mirror_source="tuna"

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

# 创建目录
create_dir() {
    local dir_path="$1"
    if [[ -z "$dir_path" ]]; then
        error_exit "目录路径不能为空"
    fi

    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 创建目录 $dir_path"
        return 0
    fi

    if [[ ! -d "$dir_path" ]]; then
        mkdir -p "$dir_path" || error_exit "无法创建目录: $dir_path"
    fi
}

# 备份配置文件
backup_config_file() {
    local config_file="$1"
    local backup_suffix="backup.$(date +%Y%m%d_%H%M%S)"

    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 备份 $config_file"
        return 0
    fi

    if [[ -f "$config_file" ]]; then
        cp "$config_file" "${config_file}.${backup_suffix}"
        log_debug "配置文件已备份: ${config_file}.${backup_suffix}"
        return 0
    else
        log_warning "配置文件不存在，跳过备份: $config_file"
        return 0
    fi
}

# 选择镜像源
select_mirror_source() {
    local available_mirrors=("tuna" "ustc" "aliyun" "huawei")
    local selected_mirror="$1"

    if [[ -z "$selected_mirror" ]]; then
        # 自动选择最快的镜像
        log_info "自动检测最佳镜像源..."
        for mirror in "${available_mirrors[@]}"; do
            local mirror_info
            if [[ -f "$MIRRORS_DIR/${mirror}.json" ]]; then
                mirror_info=$(cat "$MIRRORS_DIR/${mirror}.json")
                local response_time
                if response_time=$(echo "$mirror_info" | jq -r '.performance.avg_response_time_ms' 2>/dev/null); then
                    if [[ "$response_time" =~ ^[0-9]+$ && "$response_time" -lt 200 ]]; then
                        mirror_source="$mirror"
                        log_debug "选择镜像源: $mirror (响应时间: ${response_time}ms)"
                        break
                    fi
                fi
            fi
        done
        return 0
    fi

    # 验证指定的镜像源
    for mirror in "${available_mirrors[@]}"; do
        if [[ "$selected_mirror" == "$mirror" ]]; then
            mirror_source="$selected_mirror"
            return 0
        fi
    done

    log_warning "不支持的镜像源: $selected_mirror，使用默认配置"
    mirror_source="tuna"
    return 1
}

# 获取镜像配置
get_mirror_config() {
    local mirror_type="$1"
    local mirror_file="$MIRRORS_DIR/${mirror_source}.json"

    if [[ ! -f "$mirror_file" ]]; then
        log_warning "镜像配置文件不存在: $mirror_file，使用默认配置"
        case "$mirror_type" in
            "pip")
                echo "$DEFAULT_PIP_INDEX_URL"
                ;;
            "conda")
                echo "$DEFAULT_CONDA_CHANNEL_ALIAS"
                ;;
        esac
        return 1
    fi

    case "$mirror_type" in
        "pip")
            cat "$mirror_file" | jq -r '.pip_index_url // env.DEFAULT_PIP_INDEX_URL' 2>/dev/null || echo "$DEFAULT_PIP_INDEX_URL"
            ;;
        "conda")
            cat "$mirror_file" | jq -r '.conda_channel_alias // env.DEFAULT_CONDA_CHANNEL_ALIAS' 2>/dev/null || echo "$DEFAULT_CONDA_CHANNEL_ALIAS"
            ;;
    esac
}

# 配置 pip 国内镜像
configure_pip_mirrors() {
    log_info "配置 pip 国内镜像..."

    # 创建 pip 配置目录
    local pip_config_dir="${HOME}/.pip"
    create_dir "$pip_config_dir"

    # 备份现有配置
    if [[ "$backup_enabled" == "true" ]]; then
        backup_config_file "${pip_config_dir}/pip.conf"
        backup_config_file "$CONFIG_DIR/pip.conf"
    fi

    # 生成 pip 配置内容
    local pip_index_url
    pip_index_url=$(get_mirror_config "pip")

    local pip_conf_content="[global]
timeout = 60
index-url = $pip_index_url
extra-index-url ="
    for extra_url in "${DEFAULT_PIP_EXTRA_INDEX_URLS[@]}"; do
        if [[ "$extra_url" != "$pip_index_url" ]]; then
            pip_conf_content+="\n    $extra_url"
        fi
    done

    pip_conf_content+="
[list]
format = columns

[search]
format = columns

[wheel]
wheel-dir ="

    # 写入 pip 配置文件
    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 写入 pip 配置"
        echo "配置内容:"
        echo "$pip_conf_content"
    else
        echo "$pip_conf_content" > "${pip_config_dir}/pip.conf"
        echo "$pip_conf_content" > "$CONFIG_DIR/pip.conf"
        log_debug "pip 配置已写入: ${pip_config_dir}/pip.conf"
    fi

    log_success "pip 国内镜像配置完成"
    return 0
}

# 配置 conda 国内镜像
configure_conda_mirrors() {
    log_info "配置 conda 国内镜像..."

    # 检查 conda 是否安装
    if ! command -v conda &> /dev/null; then
        if [[ "$install_conda" == "true" ]]; then
            log_info "Conda 未安装，开始安装 Miniconda..."
            install_miniconda
        else
            log_warning "Conda 未安装，请先安装 conda 或使用 --install-conda 选项"
            return 1
        fi
    fi

    # 备份现有配置
    if [[ "$backup_enabled" == "true" ]]; then
        backup_config_file "${HOME}/.conda/condarc"
        backup_config_file "$CONFIG_DIR/condarc"
    fi

    # 生成 conda 配置内容
    local conda_channel_alias
    conda_channel_alias=$(get_mirror_config "conda")

    local conda_conf_content="# Conda 配置文件
# 由 Project Sentinel 生成的国内镜像配置

# 镜像站配置
channel_alias: $conda_channel_alias

# 默认频道
default_channels:
"

    for channel in "${DEFAULT_CONDA_CHANNELS[@]}"; do
        conda_conf_content+="  - $channel
"
    done

    conda_conf_content+="# 网络配置
ssl_verify: true
channel_priority: flexible

# 超时配置
connect_timeout_secs: 60
remote_read_timeout_secs: 90

# 更新配置
update_dependencies: false
auto_update_conda: false
suppress_update_conda: true

# 包管理配置
always_copy: false
always_softlink: false
bzip2: true
always_yes: false
changeps1: true

# 环境配置
create_default_packages:
  - python
  - pip
  - setuptools

# 日志配置
verbosity: 1
show_channel_urls: true"

    # 写入 conda 配置文件
    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 写入 conda 配置"
        echo "配置内容:"
        echo "$conda_conf_content"
    else
        echo "$conda_conf_content" > "${HOME}/.conda/condarc"
        echo "$conda_conf_content" > "$CONFIG_DIR/condarc"
        log_debug "conda 配置已写入: ${HOME}/.conda/condarc"
    fi

    log_success "conda 国内镜像配置完成"
    return 0
}

# 安装 Miniconda
install_miniconda() {
    log_info "开始安装 Miniconda..."

    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 安装 Miniconda"
        echo "下载地址: https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh"
        echo "安装目录: ${HOME}/miniconda3"
        return 0
    fi

    # 下载 Miniconda 安装脚本
    local miniconda_installer="${HOME}/miniconda_installer.sh"
    local miniconda_url="https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh"

    log_info "下载 Miniconda 安装脚本..."
    if curl -s -o "$miniconda_installer" "$miniconda_url"; then
        log_debug "Miniconda 安本下载完成"
    else
        # 尝试国内镜像
        local tuna_url="https://mirrors.tuna.tsinghua.edu.cn/anaconda/miniconda/Miniconda3-latest-Linux-x86_64.sh"
        if curl -s -o "$miniconda_installer" "$tuna_url"; then
            log_debug "从 TUNA 镜像下载 Miniconda 安装脚本"
        else
            error_exit "无法下载 Miniconda 安装脚本，请检查网络连接"
        fi
    fi

    # 执行安装
    log_info "执行 Miniconda 安装..."
    chmod +x "$miniconda_installer"
    "$miniconda_installer" -b -u -p "${HOME}/miniconda3"

    # 清理安装脚本
    rm -f "$miniconda_installer"

    # 初始化 conda
    log_info "初始化 conda..."
    eval "${HOME}/miniconda3/bin/conda init bash"

    log_success "Miniconda 安装和初始化完成"
    return 0
}

# 验证配置
verify_python_mirrors() {
    log_info "验证 Python 镜像配置..."

    local verification_results=()

    # 验证 pip 配置
    if [[ -f "${HOME}/.pip/pip.conf" ]]; then
        local pip_config=$(cat "${HOME}/.pip/pip.conf")
        if echo "$pip_config" | grep -q "pypi.tuna.tsinghua.edu.cn"; then
            verification_results+=("pip: 使用 TUNA 镜像")
        elif echo "$pip_config" | grep -q "pypi.ustc.edu.cn"; then
            verification_results+=("pip: 使用 USTC 镜像")
        else
            verification_results+=("pip: 自定义配置")
        fi
    else
        verification_results+=("pip: 未配置")
    fi

    # 验证 conda 配置
    if [[ -f "${HOME}/.conda/condarc" ]]; then
        local conda_config=$(cat "${HOME}/.conda/condarc")
        if echo "$conda_config" | grep -q "mirrors.tuna.tsinghua.edu.cn"; then
            verification_results+=("conda: 使用 TUNA 镜像")
        elif echo "$conda_config" | grep -q "mirrors.ustc.edu.cn"; then
            verification_results+=("conda: 使用 USTC 镜像")
        else
            verification_results+=("conda: 自定义配置")
        fi
    else
        verification_results+=("conda: 未配置")
    fi

    # 显示验证结果
    log_success "配置验证结果:"
    for result in "${verification_results[@]}"; do
        echo "  $result"
    done

    return 0
}

# 显示配置摘要
show_configuration_summary() {
    echo
    echo "=================================="
    echo "  Python 环境国内镜像配置摘要"
    echo "=================================="
    echo
    echo "配置选项:"
    echo "  - 镜像源: $mirror_source"
    echo "  - pip 配置: $setup_mirrors"
    echo "  - conda 配置: $setup_mirrors"
    echo "  - 安装 conda: $install_conda"
    echo "  - 备份配置: $backup_enabled"
    echo "  - 详细模式: $verbose_mode"
    echo "  - 干运行模式: $dry_run_mode"
    echo
    echo "配置文件位置:"
    echo "  - pip 配置: ~/.pip/pip.conf"
    echo "  - conda 配置: ~/.conda/condarc"
    echo "  - 项目配置: $CONFIG_DIR/pip.conf"
    echo "  - 项目配置: $CONFIG_DIR/condarc"
    echo
    echo "=================================="
}

# === 参数解析与主函数 ===

# 显示帮助信息
show_help() {
    cat << 'EOF'
Python 环境国内镜像配置脚本

Usage: python_mirror_config.sh [OPTIONS]

功能：为 Python 开发环境配置国内镜像源，包括 pip 和 conda，提升包下载速度。

选项:
  --mirror SOURCE       指定镜像源 (auto, tuna, ustc, aliyun, huawei)
  --install-conda       自动安装 Miniconda（如果未安装）
  --no-mirrors          仅配置环境，不修改镜像设置
  --no-backup           不创建配置文件备份
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，显示将要执行的操作而不实际执行
  --help, -h             显示此帮助信息

镜像源说明:
  auto       自动选择响应时间最快的镜像源
  tuna       清华大学开源软件镜像站
  ustc       中国科学技术大学开源软件镜像站
  aliyun     阿里云镜像站
  huawei     华为云镜像站

配置文件:
  pip 配置: ~/.pip/pip.conf
  conda 配置: ~/.conda/condarc
  项目备份: configs/pip.conf, configs/condarc

示例:
  ./python_mirror_config.sh                    # 使用默认配置
  ./python_mirror_config.sh --mirror ustc     # 使用 USTC 镜像
  ./python_mirror_config.sh --install-conda    # 安装并配置 conda
  ./python_mirror_config.sh --dry-run --verbose # 详细干运行模式

EOF
}

# 解析参数
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --mirror)
                select_mirror_source "$2"
                shift 2
                ;;
            --install-conda)
                install_conda=true
                shift
                ;;
            --no-mirrors)
                setup_mirrors=false
                shift
                ;;
            --no-backup)
                backup_enabled=false
                shift
                ;;
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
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

    # 显示配置摘要
    show_configuration_summary

    # 选择镜像源
    select_mirror_source

    # 创建必要目录
    create_dir "$LOG_DIR"
    create_dir "$CONFIG_DIR"
    create_dir "$MIRRORS_DIR"
    create_dir "$BACKUP_DIR"

    # 配置 Python 环境镜像
    if [[ "$setup_mirrors" == "true" ]]; then
        configure_pip_mirrors
        configure_conda_mirrors
    else
        log_info "跳过镜像配置，仅进行环境检查"
    fi

    # 验证配置
    verify_python_mirrors

    local end_time=$(date +%s)
    log_info "Python 环境国内镜像配置完成，耗时: $((end_time - start_time))秒"

    return 0
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi