#!/usr/bin/env bash
# Error Recovery Guide Generator - Project Sentinel
# 功能：根据错误类型生成定制化的错误恢复指导文档，支持可选的系统分析

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly DEFAULT_WORK_DIR="${REPO_ROOT}/configs"
readonly LOG_DIR="${REPO_ROOT}/logs"
readonly BACKUP_DIR="${REPO_ROOT}/configs/backup"

# 错误模板配置（纯文本模板，不包含即时命令执行）
declare -A ERROR_TEMPLATES=(
    ["mirror_switch_failed"]="# 镜像源切换失败恢复指南

## 问题描述
镜像源切换过程中出现错误，可能导致包管理器无法正常工作。

## 恢复步骤

### 1. 检查备份文件
自动备份文件位置：\`{{BACKUP_LOCATION}}\`

### 2. 手动恢复源配置
\`\`\`bash
# 备份文件示例：
ls -la {{BACKUP_LOCATION}}

# 选择最近的备份文件进行恢复
# cp /path/to/backup/file /etc/apt/sources.list
\`\`\`

### 3. 验证网络连接
\`\`\`bash
ping -c 3 mirrors.tuna.tsinghua.edu.cn
curl -I https://mirrors.tuna.tsinghua.edu.cn
\`\`\`

### 4. 重新生成源配置
\`\`\`bash
# 使用内置工具重新生成
{{SCRIPT_DIR}}/switch_mirrors.sh --help
\`\`\`

## 预防措施
- 切换前确保网络连接正常
- 保持备份文件的完整性
- 建议在测试环境先验证配置

---
*此文档由Project Sentinel自动生成，仅供参考*"
    ["package_manager_failed"]="# 包管理器错误恢复指南

## 问题描述
包管理器（apt/dnf/zypper）在执行过程中出现错误。

## 常见错误及解决方案

### 1. 依赖关系错误
\`\`\`bash
# 修复依赖关系
apt --fix-broken install
apt-get install -f
\`\`\`

### 2. 缓存损坏
\`\`\`bash
# 清理包缓存
apt clean
apt autoclean
apt-get clean
\`\`\`

### 3. 锁文件冲突
\`\`\`bash
# 检查并清理锁文件
lsof /var/lib/dpkg/lock
rm -f /var/lib/dpkg/lock
dpkg --configure -a
\`\`\`

### 4. 权限错误
\`\`\`bash
# 确保使用root权限
sudo {{SCRIPT_DIR}}/package_manager.sh [操作]
\`\`\`

## 高级故障排除

### 1. 检查系统日志
\`\`\`bash
# 查看系统日志
journalctl -xe
tail -f /var/log/apt/term.log
\`\`\`

### 2. 重新初始化包管理器
\`\`\`bash
# 重新初始化包管理器抽象层
source {{SCRIPT_DIR}}/package_manager.sh
init_package_manager
\`\`\`

## 支持资源
- 官方文档：\`man apt\`
- 社区支持：\`https://askubuntu.com\`
- 项目文档：\`{{REPO_ROOT}}/docs/\`

---
*此文档由Project Sentinel自动生成，仅供参考*"
    ["python_env_failed"]="# Python环境配置错误恢复指南

## 问题描述
Python/Conda环境配置过程中出现错误。

## 恢复步骤

### 1. 检查Miniconda安装
\`\`\`bash
# 验证Miniconda安装状态
which conda
conda --version
\`\`\`

### 2. 修复环境变量
\`\`\`bash
# 检查.bashrc配置
grep -n \"conda\" ~/.bashrc

# 重新初始化conda
conda init
source ~/.bashrc
\`\`\`

### 3. 重置pip配置
\`\`\`bash
# 备份现有配置
cp ~/.pip/pip.conf ~/.pip/pip.conf.backup

# 恢复默认配置
rm -f ~/.pip/pip.conf
\`\`\`

### 4. 重新配置国内镜像
\`\`\`bash
# 重新运行Python环境脚本
{{SCRIPT_DIR}}/python_env.sh --help
\`\`\`

## 常见问题

### pip安装超时
\`\`\`bash
# 使用国内镜像
pip config set global.index-url https://pypi.tuna.tsinghua.edu.cn/simple
\`\`\`

### conda环境损坏
\`\`\`bash
# 清理conda缓存
conda clean --all
\`\`\`

### 环境变量冲突
\`\`\`bash
# 检查环境变量
echo \$PATH | tr ':' '\n'
\`\`\`

---
*此文档由Project Sentinel自动生成，仅供参考*"
    ["system_init_failed"]="# 系统初始化失败恢复指南

## 问题描述
系统初始化脚本执行过程中出现错误。

## 紧急恢复

### 1. 检查引导日志
\`\`\`bash
# 查看初始化日志
ls -la {{LOG_DIR}}/
tail -f {{LOG_DIR}}/bootstrap_*.log
\`\`\`

### 2. 验证基础环境
\`\`\`bash
# 检查网络连接
ping -c 3 mirrors.tuna.tsinghua.edu.cn

# 检查磁盘空间
df -h
\`\`\`

### 3. 重新初始化基础组件
\`\`\`bash
# 重新初始化包管理器
source {{SCRIPT_DIR}}/package_manager.sh
init_package_manager

# 重新初始化日志系统
source {{SCRIPT_DIR}}/logging.sh
init_logging
\`\`\`

### 4. 逐个组件恢复
\`\`\`bash
# 发行版检测
{{SCRIPT_DIR}}/distro_detect.sh

# 镜像源探测
{{SCRIPT_DIR}}/mirror_probe.sh --test-all
\`\`\`

## 完整重置
\`\`\`bash
# 备份当前配置
cp -r {{DEFAULT_WORK_DIR}} {{DEFAULT_WORK_DIR}}.backup.\$(date +%Y%m%d_%H%M%S)

# 恢复默认配置
cp {{REPO_ROOT}}/configs/default-config.json {{DEFAULT_WORK_DIR}}/
\`\`\`

## 联系支持
- 查看项目文档：\`{{REPO_ROOT}}/docs/\`
- 检查issue：https://github.com/your-repo/issues
- 社区论坛：https://discourse.example.com

---
*此文档由Project Sentinel自动生成，仅供参考*"
    ["network_connectivity"]="# 网络连接问题恢复指南

## 问题描述
网络连接异常，影响软件包下载和镜像源访问。

## 诊断步骤

### 1. 基本连接测试
\`\`\`bash
# 测试基本网络连接
ping -c 3 8.8.8.8
ping -c 3 mirrors.tuna.tsinghua.edu.cn
\`\`\`

### 2. DNS解析测试
\`\`\`bash
# 测试DNS解析
nslookup mirrors.tuna.tsinghua.edu.cn
dig mirrors.tuna.tsinghua.edu.cn
\`\`\`

### 3. HTTP连接测试
\`\`\`bash
# 测试HTTP连接
curl -I https://mirrors.tuna.tsinghua.edu.cn
wget --spider https://mirrors.tuna.tsinghua.edu.cn
\`\`\`

## 解决方案

### 1. 修复DNS配置
\`\`\`bash
# 备份现有配置
cp /etc/resolv.conf /etc/resolv.conf.backup

# 使用公共DNS
echo \"nameserver 8.8.8.8\" > /etc/resolv.conf
echo \"nameserver 1.1.1.1\" >> /etc/resolv.conf
\`\`\`

### 2. 配置代理（如需要）
\`\`\`bash
# 设置环境变量
export http_proxy=\"http://proxy.example.com:8080\"
export https_proxy=\"http://proxy.example.com:8080\"
\`\`\`

### 3. 离线模式
\`\`\`bash
# 使用离线安装包
# 将预下载的安装包放在 {{REPO_ROOT}}/offline_packages/
\`\`\`

## 预防措施
- 定期测试网络连接
- 配置多个DNS服务器
- 保持离线安装包备份

---
*此文档由Project Sentinel自动生成，仅供参考*"
)

# === 全局变量 ===
declare -g work_dir="${DEFAULT_WORK_DIR}"
declare -g output_file=""
declare -g verbose_mode=false
declare -g error_type=""
declare -g analyze_system=false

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

# 显示帮助信息
show_help() {
    cat << 'EOF'
错误恢复指南生成器

Usage: error_recovery_guide.sh [OPTIONS]

功能：根据错误类型生成定制化的错误恢复指导文档，包含详细的解决步骤和预防措施。

OPTIONS:
  --error-type TYPE       错误类型 (mirror_switch_failed, package_manager_failed, python_env_failed, system_init_failed, network_connectivity)
  --work-dir DIR          工作目录路径 (默认: ./configs)
  --output FILE           输出文件路径
  --analyze               可选：分析系统状态并填充实时信息（需要网络连接）
  --verbose               详细输出模式
  --help                  显示此帮助信息

错误类型说明:
  mirror_switch_failed    镜像源切换失败
  package_manager_failed  包管理器错误
  python_env_failed       Python环境配置错误
  system_init_failed      系统初始化失败
  network_connectivity    网络连接问题

示例:
  ./error_recovery_guide.sh --error-type mirror_switch_failed
  ./error_recovery_guide.sh --error-type package_manager_failed --output recovery_guide.md
  ./error_recovery_guide.sh --error-type network_connectivity --analyze --verbose

EOF
}

# 创建工作目录
create_work_dir() {
    if [[ ! -d "$work_dir" ]]; then
        mkdir -p "$work_dir"
        log_info "创建工作目录: $work_dir"
    fi
}

# 生成时间戳
generate_timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

# 安全检测系统信息（仅在 --analyze 模式下执行）
safe_detect_system_info() {
    local system_info=""

    # 检测发行版
    if [[ -f "/etc/os-release" ]]; then
        local distro=$(grep "^PRETTY_NAME=" /etc/os-release | cut -d'"' -f2 2>/dev/null || echo "Unknown")
        system_info="${system_info}发行版: $distro\n"
    else
        system_info="${system_info}发行版: 无法检测\n"
    fi

    # 检测内核版本
    local kernel=$(uname -r 2>/dev/null || echo "Unknown")
    system_info="${system_info}内核版本: $kernel\n"

    # 检测架构
    local arch=$(uname -m 2>/dev/null || echo "Unknown")
    system_info="${system_info}系统架构: $arch\n"

    echo -e "$system_info"
}

# 安全检测网络状态（仅在 --analyze 模式下执行）
safe_detect_network_status() {
    local network_status=""

    # 测试基础连接
    if ping -c 1 -W 3 8.8.8.8 >/dev/null 2>&1; then
        network_status="${network_status}网络连接: 正常\n"
    else
        network_status="${network_status}网络连接: 异常\n"
    fi

    # 测试镜像源连接
    if curl -s --connect-timeout 3 --max-time 5 -o /dev/null https://mirrors.tuna.tsinghua.edu.cn >/dev/null 2>&1; then
        network_status="${network_status}镜像源连接: 正常\n"
    else
        network_status="${network_status}镜像源连接: 异常\n"
    fi

    echo -e "$network_status"
}

# 安全检测包管理器状态（仅在 --analyze 模式下执行）
safe_detect_package_manager_status() {
    local pm_status=""
    local script_path="${SCRIPT_DIR}/package_manager.sh"

    if [[ -f "$script_path" && -x "$script_path" ]]; then
        # 检测包管理器（源文件时不执行初始化）
        if source "$script_path" 2>/dev/null; then
            if [[ -n "${DETECTED_PACKAGE_MANAGER:-}" ]]; then
                pm_status="${pm_status}包管理器: $DETECTED_PACKAGE_MANAGER\n"
            else
                pm_status="${pm_status}包管理器: 未检测到\n"
            fi
        else
            pm_status="${pm_status}包管理器: 脚本加载失败\n"
        fi
    else
        pm_status="${pm_status}包管理器: 脚本不可用\n"
    fi

    echo -e "$pm_status"
}

# 安全检测备份状态（仅在 --analyze 模式下执行）
safe_detect_backup_status() {
    local backup_status=""

    if [[ -d "$BACKUP_DIR" ]]; then
        local backup_count=$(find "$BACKUP_DIR" -type f 2>/dev/null | wc -l)
        backup_status="${backup_status}备份文件数量: $backup_count\n"

        if [[ $backup_count -gt 0 ]]; then
            local latest_backup=$(ls -t "$BACKUP_DIR" 2>/dev/null | head -1 || echo "Unknown")
            backup_status="${backup_status}最新备份: $latest_backup\n"
        fi
    else
        backup_status="${backup_status}备份状态: 无备份目录\n"
    fi

    echo -e "$backup_status"
}

# 获取错误上下文信息（可选分析）
gather_error_context() {
    local context="## 系统上下文信息\n"

    # 添加时间戳
    context="${context}\`生成时间\`: $(generate_timestamp)\n\n"

    # 只有在分析模式下才执行系统检测
    if [[ "$analyze_system" == "true" ]]; then
        log_info "正在收集系统上下文信息..."

        # 添加系统信息
        context="${context}\`系统信息\`:\n$(safe_detect_system_info)\n"

        # 添加网络状态
        context="${context}\`网络状态\`:\n$(safe_detect_network_status)\n"

        # 添加包管理器状态
        context="${context}\`包管理器状态\`:\n$(safe_detect_package_manager_status)\n"

        # 添加备份状态
        context="${context}\`备份状态\`:\n$(safe_detect_backup_status)\n"
    else
        context="${context}\`系统信息\`: 已禁用实时分析（使用 --analyze 启用）\n\n"
    fi

    context="${context}\n---\n"

    echo "$context"
}

# 验证错误类型
validate_error_type() {
    local type="$1"

    if [[ -z "${ERROR_TEMPLATES[$type]:-}" ]]; then
        log_error "不支持的错误类型: $type"
        log_info "支持的错误类型: ${!ERROR_TEMPLATES[*]}"
        return 1
    fi
    return 0
}

# 替换模板变量
replace_template_variables() {
    local template="$1"
    local replaced="$template"

    # 基本变量替换
    replaced="${replaced//\{\{SCRIPT_DIR\}\}/${SCRIPT_DIR}}"
    replaced="${replaced//\{\{REPO_ROOT\}\}/${REPO_ROOT}}"
    replaced="${replaced//\{\{DEFAULT_WORK_DIR\}\}/${DEFAULT_WORK_DIR}}"
    replaced="${replaced//\{\{LOG_DIR\}\}/${LOG_DIR}}"
    replaced="${replaced//\{\{BACKUP_LOCATION\}\}/${BACKUP_DIR}}"

    echo "$replaced"
}

# 生成基础恢复文档
generate_base_recovery_doc() {
    local error_type="$1"

    # 获取错误模板
    local template="${ERROR_TEMPLATES[$error_type]}"

    # 替换模板变量
    local processed_template
    processed_template=$(replace_template_variables "$template")

    # 添加系统上下文
    local context
    context=$(gather_error_context)

    # 组合完整文档
    local recovery_doc="---\ntitle: Project Sentinel 错误恢复指南\nerror_type: $error_type\ngenerated_at: $(generate_timestamp)\n---\n\n"
    recovery_doc="${recovery_doc}${context}\n${processed_template}"

    echo "$recovery_doc"
}

# 生成高级恢复文档（包含智能建议）
generate_advanced_recovery_doc() {
    local error_type="$1"
    local base_doc
    base_doc=$(generate_base_recovery_doc "$error_type")

    # 添加智能建议部分
    local suggestions="\n## 智能建议\n\n"

    case "$error_type" in
        "mirror_switch_failed")
            suggestions="${suggestions}### 推荐解决方案\n"
            suggestions="${suggestions}1. 运行镜像源探测: \`./mirror_probe.sh --test-all\`\n"
            suggestions="${suggestions}2. 检查网络连接状态\n"
            suggestions="${suggestions}3. 验证备份文件完整性\n\n"
            ;;
        "package_manager_failed")
            suggestions="${suggestions}### 推荐解决方案\n"
            suggestions="${suggestions}1. 清理包缓存: \`apt clean && apt autoclean\`\n"
            suggestions="${suggestions}2. 修复依赖关系: \`apt --fix-broken install\`\n"
            suggestions="${suggestions}3. 重新初始化包管理器\n\n"
            ;;
        "python_env_failed")
            suggestions="${suggestions}### 推荐解决方案\n"
            suggestions="${suggestions}1. 验证conda安装: \`conda --version\`\n"
            suggestions="${suggestions}2. 重新初始化环境: \`conda init && source ~/.bashrc\`\n"
            suggestions="${suggestions}3. 检查环境变量配置\n\n"
            ;;
        "system_init_failed")
            suggestions="${suggestions}### 推荐解决方案\n"
            suggestions="${suggestions}1. 查看详细日志: \`tail -f logs/bootstrap_*.log\`\n"
            suggestions="${suggestions}2. 逐个组件测试\n"
            suggestions="${suggestions}3. 考虑完整重置\n\n"
            ;;
        "network_connectivity")
            suggestions="${suggestions}### 推荐解决方案\n"
            suggestions="${suggestions}1. 测试DNS解析\n"
            suggestions="${suggestions}2. 检查防火墙设置\n"
            suggestions="${suggestions}3. 尝试离线模式\n\n"
            ;;
    esac

    # 添加快速参考
    suggestions="${suggestions}## 快速参考命令\n\`\`\`bash\n"
    suggestions="${suggestions}# 系统信息检测\n${SCRIPT_DIR}/distro_detect.sh\n\n"
    suggestions="${suggestions}# 镜像源探测\n${SCRIPT_DIR}/mirror_probe.sh --test-all\n\n"
    suggestions="${suggestions}# 包管理器诊断\nsource ${SCRIPT_DIR}/package_manager.sh && init_package_manager\n\`\`\`\n"

    # 组合完整文档
    base_doc="${base_doc}${suggestions}"

    echo "$base_doc"
}

# 列出所有可用模板
list_templates() {
    echo "可用的错误恢复模板："
    echo
    for template in "${!ERROR_TEMPLATES[@]}"; do
        echo "  - $template"
    done
    echo
    echo "使用方法：./error_recovery_guide.sh --error-type <模板名称>"
}

# 生成统计信息
generate_statistics() {
    local stats_file="${LOG_DIR}/recovery_stats.json"
    mkdir -p "${LOG_DIR}"

    # 获取当前统计信息
    local total_generated=0
    if [[ -f "$stats_file" ]]; then
        total_generated=$(jq -r '.total_generated // 0' "$stats_file" 2>/dev/null || echo "0")
    fi

    # 更新统计
    total_generated=$((total_generated + 1))

    # 生成统计报告
    local stats_content=$(cat << EOF
{
  "total_generated": $total_generated,
  "last_generated": "$(generate_timestamp)",
  "error_types": [$(printf '"%s",' "${!ERROR_TEMPLATES[@]}" | sed 's/,$//')],
  "analyze_mode": ${analyze_system:-false}
}
EOF
)

    echo "$stats_content" > "$stats_file"
    log_debug "更新统计信息: $stats_file"
}

# 保存恢复文档
save_recovery_document() {
    local content="$1"
    local output_path="$2"

    # 如果没有指定输出文件，使用默认命名
    if [[ -z "$output_path" ]]; then
        output_path="${work_dir}/recovery_guide_${error_type}_$(date +%Y%m%d_%H%M%S).md"
    fi

    # 确保目录存在
    create_dir "$(dirname "$output_path")"

    # 保存文档
    echo "$content" > "$output_path"

    log_success "错误恢复指南已生成: $output_path"
    return 0
}

# 创建目录（安全版本）
create_dir() {
    local dir="$1"
    if [[ ! -d "$dir" ]]; then
        mkdir -p "$dir"
    fi
}

# === 主函数 ===

# 解析参数
parse_arguments() {
    local args=()
    while [[ $# -gt 0 ]]; do
        case $1 in
            --error-type)
                error_type="$2"
                shift 2
                ;;
            --work-dir)
                work_dir="$2"
                shift 2
                ;;
            --output)
                output_file="$2"
                shift 2
                ;;
            --analyze)
                analyze_system=true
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
    # 解析参数
    parse_arguments "$@"

    # 验证必需参数
    if [[ -z "$error_type" ]]; then
        log_error "必须指定错误类型"
        show_help
        exit 1
    fi

    # 验证错误类型
    if ! validate_error_type "$error_type"; then
        exit 1
    fi

    # 创建工作目录
    create_work_dir

    # 生成高级恢复文档
    local recovery_content
    recovery_content=$(generate_advanced_recovery_doc "$error_type")

    # 保存文档
    save_recovery_document "$recovery_content" "$output_file"

    # 更新统计信息
    generate_statistics

    # 显示成功信息
    log_success "错误恢复指南生成完成！"
    log_info "错误类型: $error_type"
    log_info "工作目录: $work_dir"
    log_info "分析模式: $analyze_system"

    if [[ -n "$output_file" ]]; then
        log_info "输出文件: $output_file"
    else
        log_info "默认输出位置: ${work_dir}/recovery_guide_${error_type}_*.md"
    fi
}

# === 脚本入口点 ===
# 如果被 source，则不执行主函数
# 如果作为独立脚本运行，则执行主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi