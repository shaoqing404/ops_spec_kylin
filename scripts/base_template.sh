#!/usr/bin/env bash
# Base Script Template - Project Sentinel
# 基础脚本模板和错误处理框架
# 所有脚本都应该以此为模板开始

set -Eeuo pipefail

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_debug() {
    if [[ "${DEBUG:-false}" == "true" ]]; then
        echo -e "${BLUE}[DEBUG]${NC} $1"
    fi
}

# 错误处理函数
error_exit() {
    log_error "$1"
    exit 1
}

# trap 错误处理
trap 'error_exit "命令执行失败，退出码: $?"' ERR

# 调试模式
if [[ "${DEBUG:-false}" == "true" ]]; then
    set -x
fi

# 检查是否以root权限运行（如果需要）
check_root() {
    if [[ $EUID -ne 0 ]]; then
        error_exit "此脚本需要root权限运行，请使用sudo执行"
    fi
}

# 检查命令是否存在
check_command() {
    local cmd="$1"
    if ! command -v "$cmd" &> /dev/null; then
        error_exit "命令 '$cmd' 未找到，请先安装"
    fi
}

# 创建目录（如果不存在）
create_dir() {
    local dir="$1"
    if [[ ! -d "$dir" ]]; then
        mkdir -p "$dir" || error_exit "无法创建目录: $dir"
        log_info "创建目录: $dir"
    fi
}

# 备份文件
backup_file() {
    local file="$1"
    if [[ -f "$file" ]]; then
        local backup
        backup="${file}.backup.$(date +%Y%m%d_%H%M%S)"
        cp "$file" "$backup" || error_exit "无法备份文件: $file"
        log_info "文件已备份到: $backup"
        echo "$backup"
    fi
    return 0
}

# 验证参数
require_param() {
    local param="$1"
    local name="$2"
    if [[ -z "$param" ]]; then
        error_exit "缺少必需参数: $name"
    fi
}

# 显示用法
usage() {
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help     显示此帮助信息"
    echo "  -v, --version  显示版本信息"
    echo ""
}

# 显示版本
version() {
    echo "Project Sentinel Base Template v1.0.0"
}

# 主函数占位符
main() {
    log_info "基础模板脚本运行成功"
    log_info "所有基础函数已加载"
}

# 检测是否被source（只有直接执行时才进行参数解析）
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 参数解析
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                usage
                exit 0
                ;;
            -v|--version)
                version
                exit 0
                ;;
            *)
                error_exit "未知参数: $1"
                ;;
        esac
    done

    # 执行主函数
    main "$@"
fi