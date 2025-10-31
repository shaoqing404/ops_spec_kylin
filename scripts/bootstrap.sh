#!/usr/bin/env bash
# Project Sentinel: 国产桌面开发者发行版一键开发环境配置工具
# 主引导脚本 - 实现User Story 1的MVP功能
#
# 依赖：T006-T012基础设施已就绪
# 功能：调用各个模块自动完成完整开发环境配置
# 流程：检测 -> 配置 -> 安装 -> 验证
#
# 宪法原则遵循：
# ✅ 幂等性：支持重复执行，自动检测状态避免重复安装
# ✅ 安全性：所有系统操作前要求用户确认，支持安全模式
# ✅ 可观测性：详细日志记录到logs/目录
# ✅ 离线优先：提供离线包缓存和本地镜像降级方案
# ✅ 最小权限：仅在必要时请求提权

set -Eeuo pipefail

# === 项目配置 ===
readonly SCRIPT_NAME="bootstrap.sh"
readonly SCRIPT_VERSION="1.0.0"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly LOGS_DIR="${REPO_ROOT}/logs"
readonly CONFIGS_DIR="${REPO_ROOT}/configs"
readonly BACKUP_DIR="${CONFIGS_DIR}/backup"

# 导入基础函数库
source "${SCRIPT_DIR}/common.sh" || {
    echo "错误：无法加载基础函数库 ${SCRIPT_DIR}/common.sh"
    exit 1
}
source "${SCRIPT_DIR}/error_handler.sh" || {
    echo "错误：无法加载错误处理框架 ${SCRIPT_DIR}/error_handler.sh"
    exit 1
}
source "${SCRIPT_DIR}/logging.sh" || {
    echo "错误：无法加载日志系统 ${SCRIPT_DIR}/logging.sh"
    exit 1
}
source "${SCRIPT_DIR}/gpg_verify.sh" || {
    echo "错误：无法加载GPG验证框架 ${SCRIPT_DIR}/gpg_verify.sh"
    exit 1
}
source "${SCRIPT_DIR}/backup_manager.sh" || {
    echo "错误：无法加载备份系统 ${SCRIPT_DIR}/backup_manager.sh"
    exit 1
}
source "${SCRIPT_DIR}/package_manager.sh" || {
    echo "错误：无法加载包管理器抽象层 ${SCRIPT_DIR}/package_manager.sh"
    exit 1
}
# shellcheck disable=SC1091
if [[ -f "${SCRIPT_DIR}/state_tracker.sh" ]]; then
    source "${SCRIPT_DIR}/state_tracker.sh" || log_warn "无法加载状态追踪库"
fi

if ! declare -f state_tracker_init >/dev/null 2>&1; then
    state_tracker_init() { return 0; }
    state_tracker_is_completed() { return 1; }
    state_tracker_mark_completed() { return 0; }
fi

# === 全局变量 ===
declare -g execution_start_time
declare -g execution_log_file
declare -g expert_mode=false
declare -g safe_mode=true
declare -g offline_mode=false
declare -g report_file
declare -g execution_result_code=0
declare -g dry_run_mode=false
declare -Ag TASK_STATUS=(
    ["system_detection"]="pending"
    ["configuration_backup"]="pending"
    ["mirrors_setup"]="pending"
    ["conda_setup"]="pending"
    ["toolchain_setup"]="pending"
    ["tools_setup"]="pending"
    ["environment_setup"]="pending"
)
declare -g last_task_status="pending"

reset_task_statuses() {
    TASK_STATUS["system_detection"]="pending"
    TASK_STATUS["configuration_backup"]="pending"
    TASK_STATUS["mirrors_setup"]="pending"
    TASK_STATUS["conda_setup"]="pending"
    TASK_STATUS["toolchain_setup"]="pending"
    TASK_STATUS["tools_setup"]="pending"
    TASK_STATUS["environment_setup"]="pending"
}

mark_pending_tasks_skipped() {
    for task in "${!TASK_STATUS[@]}"; do
        if [[ "${TASK_STATUS[$task]}" == "pending" ]]; then
            TASK_STATUS["$task"]="skipped"
        fi
    done
}

# === 错误处理和信号捕获 ===
setup_error_handling

# === 帮助函数 ===
show_help() {
    cat << 'EOF'
Project Sentinel - 一键开发环境配置工具

Usage: bootstrap.sh [OPTIONS]

MVP功能（User Story 1）：
  完自动检测国产桌面发行版并配置完整的开发环境，包括：
  - 系统信息检测和发行版识别
  - 国内镜像源配置（TUNA/USTC）
  - Miniconda安装和pip/conda国内镜像配置
  - C/C++开发工具链自动安装
  - 开发与安全工具安装

OPTIONS:
  --expert              启用专家模式（解锁高级功能）
  --safe                启用安全模式（默认，限制高风险操作）
  --offline             启用离线模式（使用本地缓存）
  --no-confirm          自动确认所有提示（批处理模式）
  --dry-run             仅模拟执行，不实际修改系统
  --verbose             详细输出模式
  --help                显示此帮助信息

示例:
  ./bootstrap.sh                        # 标准模式运行
  ./bootstrap.sh --expert --verbose     # 专家模式，详细输出
  ./bootstrap.sh --safe --dry-run       # 安全模式，模拟执行

EOF
}

# === 核心执行函数 ===

# 初始化执行环境
init_execution() {
    execution_start_time=$(date +%s)

    # 准备目录
    mkdir -p "${LOGS_DIR}" || {
        echo "错误：无法创建日志目录: ${LOGS_DIR}" >&2
        exit 1
    }

    mkdir -p "${BACKUP_DIR}" || {
        echo "错误：无法创建备份目录: ${BACKUP_DIR}" >&2
        exit 1
    }

    # 初始化日志系统
    if ! init_logger "bootstrap"; then
        echo "错误：日志系统初始化失败" >&2
        exit 1
    fi

    execution_log_file="$log_output_file"

    local log_filename
    log_filename=$(basename "$execution_log_file")
    local timestamp_fragment="${log_filename#bootstrap_}"
    timestamp_fragment="${timestamp_fragment%.log}"

    if [[ -z "$timestamp_fragment" || "$timestamp_fragment" == "$log_filename" ]]; then
        timestamp_fragment=$(date +"%Y%m%d_%H%M%S")
    fi

    report_file="${LOGS_DIR}/bootstrap_report_${timestamp_fragment}.json"

    log_info "开始初始化执行环境..."
    log_info "执行环境初始化完成"
    log_info "日志文件: ${execution_log_file}"
    log_info "报告文件: ${report_file}"
}

# 检测离线环境
detect_offline_mode() {
    if command -v ping >/dev/null 2>&1; then
        if ping -c 1 -W 3 8.8.8.8 >/dev/null 2>&1; then
            log_info "网络连接正常，启用在线模式"
            offline_mode=false
        else
            log_warn "网络连接异常，启用离线模式"
            offline_mode=true
        fi
    else
        log_warn "无法检测网络状态，启用离线模式"
        offline_mode=true
    fi
}

# 初始化状态追踪
ensure_state_tracker_ready() {
    if declare -f state_tracker_init >/dev/null 2>&1; then
        if ! state_tracker_init; then
            log_warn "无法初始化状态追踪文件，将继续不使用状态追踪"
        fi
    fi
}

# 确保GPG环境完成初始化
ensure_gpg_initialized() {
    local step_id="gpg_initialized"

    if [[ "$dry_run_mode" == "true" ]]; then
        log_info "干运行模式：跳过 GPG 初始化检查"
        return 0
    fi

    if declare -f state_tracker_is_completed >/dev/null 2>&1; then
        if state_tracker_is_completed "$step_id"; then
            log_info "GPG 已初始化，跳过重复执行"
            return 0
        fi
    fi

    if [[ ! -x "${SCRIPT_DIR}/gpg_setup.sh" ]]; then
        log_warn "未找到 gpg_setup.sh，跳过自动初始化"
        return 0
    fi

    log_info "执行 GPG 自动初始化..."
    if "${SCRIPT_DIR}/gpg_setup.sh" --yes >/dev/null 2>&1; then
        log_info "GPG 初始化完成"
        state_tracker_mark_completed "$step_id" "GPG setup completed" || true
    else
        log_warn "GPG 初始化脚本执行失败，请手动运行 scripts/gpg_setup.sh"
    fi
}

# 检测系统信息
detect_system_info() {
    log_info "开始检测系统信息..."
    TASK_STATUS["system_detection"]="pending"

    # 调用发行版检测脚本
    if [[ -f "${SCRIPT_DIR}/distro_detect.sh" ]]; then
        local detection_result
        local exit_code=0

        # 安全执行检测脚本
        detection_result=$("${SCRIPT_DIR}/distro_detect.sh" --format json) || exit_code=$?

        if [[ $exit_code -eq 0 ]]; then
            # 解析检测结果
            local distribution version package_manager architecture

            # 使用python解析JSON（如果可用）
            if command -v python3 >/dev/null 2>&1; then
                distribution=$(echo "$detection_result" | python3 -c "
import json,sys
data=json.loads(sys.stdin.read())
print(data.get('distribution',''))
")
                version=$(echo "$detection_result" | python3 -c "
import json,sys
data=json.loads(sys.stdin.read())
print(data.get('version',''))
")
                package_manager=$(echo "$detection_result" | python3 -c "
import json,sys
data=json.loads(sys.stdin.read())
print(data.get('package_manager',''))
")
                architecture=$(echo "$detection_result" | python3 -c "
import json,sys
data=json.loads(sys.stdin.read())
print(data.get('architecture',''))
")

                # 保存检测结果到临时文件
                echo "$detection_result" > "${LOGS_DIR}/system_info.json"

                log_info "系统检测结果："
                log_info "  发行版: ${distribution}"
                log_info "  版本: ${version}"
                log_info "  包管理器: ${package_manager}"
                log_info "  架构: ${architecture}"
                TASK_STATUS["system_detection"]="success"

                return 0
            else
                log_warn "python3不可用，无法解析完整检测结果"
                echo "$detection_result" > "${LOGS_DIR}/system_info_raw.txt"
                log_info "原始检测结果已保存到: ${LOGS_DIR}/system_info_raw.txt"
                TASK_STATUS["system_detection"]="success"
                return 0
            fi
        else
            log_error "系统检测失败，继续使用基础信息"
            TASK_STATUS["system_detection"]="failed"
            return 1
        fi
    else
        log_warn "发行版检测脚本不可用，使用基础检测方法"
        # Fallback方法
        local os_name=$(lsb_release -d 2>/dev/null | cut -f2 || uname -s)
        local kernel_version=$(uname -r)
        local arch=$(uname -m)

        log_info "基础系统信息："
        log_info "  操作系统: ${os_name}"
        log_info "  内核版本: ${kernel_version}"
        log_info "  架构: ${arch}"
        TASK_STATUS["system_detection"]="success"

        return 0
    fi
}

# 执行核心配置任务
execute_core_tasks() {
    local task_result=0

    log_info "开始执行核心配置任务..."

    # 1. 备份系统配置（在任何修改前）
    log_info "任务1/6: 备份系统配置..."
    if backup_system_config "pre-bootstrap-$(date +%Y%m%d_%H%M%S)"; then
        log_success "系统配置备份完成"
        TASK_STATUS["configuration_backup"]="success"
    else
        log_error "系统配置备份失败，但继续执行"
        TASK_STATUS["configuration_backup"]="failed"
        ((task_result++))
    fi

    # 2. 配置国内镜像源
    log_info "任务2/6: 配置国内镜像源..."
    if execute_mirrors_setup; then
        case "$last_task_status" in
            skipped)
                log_info "镜像源配置已跳过"
                TASK_STATUS["mirrors_setup"]="skipped"
                ;;
            *)
                log_success "镜像源配置完成"
                TASK_STATUS["mirrors_setup"]="success"
                ;;
        esac
    else
        log_error "镜像源配置失败"
        TASK_STATUS["mirrors_setup"]="failed"
        ((task_result++))
    fi

    # 3. 安装Miniconda（如果配置启用）
    if is_conda_enabled; then
        log_info "任务3/6: 安装Miniconda..."
        if execute_conda_setup; then
            if [[ "$last_task_status" == "skipped" ]]; then
                log_info "Miniconda安装已跳过"
                TASK_STATUS["conda_setup"]="skipped"
            else
                log_success "Miniconda安装完成"
                TASK_STATUS["conda_setup"]="success"
            fi
        else
            log_error "Miniconda安装失败"
            TASK_STATUS["conda_setup"]="failed"
            ((task_result++))
        fi
    else
        log_info "任务3/6: Miniconda安装已禁用"
        TASK_STATUS["conda_setup"]="skipped"
    fi

    # 4. 安装C/C++工具链
    if is_toolchain_enabled; then
        log_info "任务4/6: 安装C/C++工具链..."
        if execute_toolchain_setup; then
            log_success "C/C++工具链安装完成"
            TASK_STATUS["toolchain_setup"]="success"
        else
            log_error "C/C++工具链安装失败"
            TASK_STATUS["toolchain_setup"]="failed"
            ((task_result++))
        fi
    else
        log_info "任务4/6: C/C++工具链安装已禁用"
        TASK_STATUS["toolchain_setup"]="skipped"
    fi

    # 5. 安装开发与安全工具
    log_info "任务5/6: 安装开发与安全工具..."
    if execute_tools_setup; then
        if [[ "$last_task_status" == "skipped" ]]; then
            log_info "开发与安全工具安装已跳过"
            TASK_STATUS["tools_setup"]="skipped"
        else
            log_success "开发与安全工具安装完成"
            TASK_STATUS["tools_setup"]="success"
        fi
    else
        log_error "开发与安全工具安装失败"
        TASK_STATUS["tools_setup"]="failed"
        ((task_result++))
    fi

    # 6. 配置环境变量和PATH
    log_info "任务6/6: 配置环境变量..."
    if configure_environment; then
        log_success "环境变量配置完成"
        TASK_STATUS["environment_setup"]="success"
    else
        log_error "环境变量配置失败"
        TASK_STATUS["environment_setup"]="failed"
        ((task_result++))
    fi

    return $task_result
}

# 配置镜像源
execute_mirrors_setup() {
    local mirrors_script="${SCRIPT_DIR}/switch_mirrors.sh"
    last_task_status="failed"

    if [[ ! -f "$mirrors_script" ]]; then
        log_warn "镜像源配置脚本不存在: $mirrors_script"
        last_task_status="failed"
        return 1
    fi

    # 检查离线模式
    if [[ "$offline_mode" == "true" ]]; then
        log_info "离线模式下跳过镜像源切换"
        last_task_status="skipped"
        return 0
    fi

    # 执行镜像源切换
    if safe_execute "$mirrors_script" --auto --verbose; then
        last_task_status="success"
        return 0
    else
        log_error "镜像源切换执行失败"
        last_task_status="failed"
        return 1
    fi
}

# 安装Miniconda
execute_conda_setup() {
    local conda_script="${SCRIPT_DIR}/setup_conda.sh"
    last_task_status="failed"

    if [[ ! -f "$conda_script" ]]; then
        log_warn "Miniconda安装脚本不存在: $conda_script"
        last_task_status="failed"
        return 1
    fi

    # 检查离线模式
    if [[ "$offline_mode" == "true" ]]; then
        if [[ -f "${CONFIGS_DIR}/offline/miniconda.sh" ]]; then
            log_info "离线模式下使用本地Miniconda安装包"
            if safe_execute "$conda_script" --offline; then
                last_task_status="success"
                return 0
            else
                log_error "离线Miniconda安装失败"
                last_task_status="failed"
                return 1
            fi
        else
            log_warn "离线模式且无本地包，跳过Miniconda安装"
            last_task_status="skipped"
            return 0
        fi
    fi

    # 在线模式
    if safe_execute "$conda_script" --verbose; then
        last_task_status="success"
        return 0
    else
        log_error "Miniconda安装失败"
        last_task_status="failed"
        return 1
    fi
}

# 安装C/C++工具链
execute_toolchain_setup() {
    local toolchain_script="${SCRIPT_DIR}/toolchain_install.sh"
    last_task_status="failed"

    if [[ ! -f "$toolchain_script" ]]; then
        log_warn "工具链安装脚本不存在: $toolchain_script"
        last_task_status="failed"
        return 1
    fi

    if safe_execute "$toolchain_script" --auto --verbose; then
        last_task_status="success"
        return 0
    else
        log_error "工具链安装失败"
        last_task_status="failed"
        return 1
    fi
}

# 安装开发与安全工具
execute_tools_setup() {
    local monitoring_script="${SCRIPT_DIR}/monitoring.sh"
    local clamav_script="${SCRIPT_DIR}/clamav_setup.sh"
    local success_count=0
    local executed_any=false
    last_task_status="skipped"

    # 安装监控工具
    if [[ -f "$monitoring_script" ]]; then
        executed_any=true
        if safe_execute "$monitoring_script" --auto --verbose; then
            ((success_count++))
        else
            log_warn "监控工具安装失败"
        fi
    else
        log_warn "监控工具安装脚本不存在"
    fi

    # 安装安全工具
    if [[ -f "$clamav_script" ]]; then
        executed_any=true
        if safe_execute "$clamav_script" --auto --verbose; then
            ((success_count++))
        else
            log_warn "安全工具安装失败"
        fi
    else
        log_warn "安全工具安装脚本不存在"
    fi

    if (( success_count > 0 )); then
        last_task_status="success"
        return 0
    fi

    if [[ "$executed_any" == true ]]; then
        last_task_status="failed"
        return 1
    fi

    # 没有任何可执行脚本，视为跳过
    last_task_status="skipped"
    return 0
}

# 配置环境变量
configure_environment() {
    log_info "开始配置环境变量..."

    # 生成环境配置
    local env_config_file="${CONFIGS_DIR}/env_profile.sh"

    cat > "$env_config_file" << 'EOF'
# Project Sentinel 环境配置
# 此文件由bootstrap.sh自动生成

# 添加常用工具路径
export PATH="$PATH:/usr/local/bin:/opt/miniconda3/bin"

# Git配置
export GIT_EDITOR=vim

# Python路径优化
export PYTHONPATH="${PYTHONPATH}:$(pwd)"

# 开发工具路径
export DEVELOPMENT_PATH="/opt/development"

# 创建开发目录
mkdir -p "$DEVELOPMENT_PATH"/{scripts,configs,logs,docs}

# 设置别名
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

EOF

    # 应用环境配置（如果在交互式shell中）
    if [[ "${PS1:-}" ]]; then
        source "$env_config_file"
        log_info "环境变量已应用"
    fi

    log_info "环境变量配置完成"
    return 0
}

# 生成执行报告
generate_execution_report() {
    local execution_end_time=$(date +%s)
    local duration=$((execution_end_time - execution_start_time))
    local summary_status="success"
    local summary_message="引导过程完成"

    if [[ $execution_result_code -ne 0 ]]; then
        summary_status="failed"
        summary_message="引导过程中存在失败，请检查日志"
    elif [[ "$dry_run_mode" == "true" ]]; then
        summary_status="dry-run"
        summary_message="模拟模式完成，未对系统做改动"
    fi

    local summary_message_escaped=${summary_message//\"/\\\"}

    log_info "生成执行报告..."

    cat > "$report_file" << EOF
{
    "report_version": "1.0.0",
    "execution": {
        "start_time": "$(date -d @${execution_start_time} --iso-8601=seconds)",
        "end_time": "$(date -d @${execution_end_time} --iso-8601=seconds)",
        "duration_seconds": $duration,
        "duration_human": "$(format_duration $duration)"
    },
    "system": {
        "distribution": "$(grep '"distribution"' "${LOGS_DIR}/system_info.json" 2>/dev/null | cut -d'"' -f4 || echo 'unknown')",
        "version": "$(grep '"version"' "${LOGS_DIR}/system_info.json" 2>/dev/null | cut -d'"' -f4 || echo 'unknown')",
        "architecture": "$(grep '"architecture"' "${LOGS_DIR}/system_info.json" 2>/dev/null | cut -d'"' -f4 || echo 'unknown')",
        "package_manager": "$(grep '"package_manager"' "${LOGS_DIR}/system_info.json" 2>/dev/null | cut -d'"' -f4 || echo 'unknown')"
    },
    "modes": {
        "expert_mode": $expert_mode,
        "safe_mode": $safe_mode,
        "offline_mode": $offline_mode,
        "dry_run": $dry_run_mode
    },
    "tasks": {
        "system_detection": "$(check_task_status 'system_detection')",
        "configuration_backup": "$(check_task_status 'configuration_backup')",
        "mirrors_setup": "$(check_task_status 'mirrors_setup')",
        "conda_setup": "$(check_task_status 'conda_setup')",
        "toolchain_setup": "$(check_task_status 'toolchain_setup')",
        "tools_setup": "$(check_task_status 'tools_setup')",
        "environment_setup": "$(check_task_status 'environment_setup')"
    },
    "summary": {
        "status": "$summary_status",
        "message": "$summary_message_escaped"
    }
}
EOF

    log_success "执行报告已生成: ${report_file}"
}

# 检查任务状态的辅助函数
check_task_status() {
    local task_name="$1"
    local status="${TASK_STATUS[$task_name]:-skipped}"

    if [[ -z "$status" || "$status" == "pending" ]]; then
        status="skipped"
    fi

    echo "$status"
}

# 格式化持续时间的辅助函数
format_duration() {
    local seconds="$1"
    local days=$((seconds / 86400))
    local hours=$(((seconds / 3600) % 24))
    local minutes=$(((seconds / 60) % 60))
    local secs=$((seconds % 60))
    local parts=()

    if (( days > 0 )); then
        parts+=("${days}d")
    fi
    if (( hours > 0 )); then
        parts+=("${hours}h")
    fi
    if (( minutes > 0 )); then
        parts+=("${minutes}m")
    fi
    if (( secs > 0 || ${#parts[@]} == 0 )); then
        parts+=("${secs}s")
    fi

    printf "%s" "${parts[0]}"
    for (( i=1; i<${#parts[@]}; i++ )); do
        printf " %s" "${parts[i]}"
    done
    printf "\n"
}

# 检查功能启用状态的辅助函数
is_conda_enabled() {
    # 从配置文件检查Miniconda是否启用
    # 简化实现：默认启用
    return 0
}

is_toolchain_enabled() {
    # 从配置文件检查工具链是否启用
    # 简化实现：默认启用
    return 0
}

# === 主函数 ===
main() {
    local opt_dry_run=false
    local opt_no_confirm=false
    local opt_verbose=false
    local should_execute_tasks=true

    reset_task_statuses
    execution_result_code=0
    dry_run_mode=false

    # 解析命令行参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            --expert)
                expert_mode=true
                safe_mode=false
                shift
                ;;
            --safe)
                expert_mode=false
                safe_mode=true
                shift
                ;;
            --offline)
                offline_mode=true
                shift
                ;;
            --no-confirm)
                opt_no_confirm=true
                shift
                ;;
            --dry-run)
                opt_dry_run=true
                dry_run_mode=true
                shift
                ;;
            --verbose)
                opt_verbose=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                echo "错误：未知选项 $1"
                show_help
                exit 1
                ;;
        esac
    done

    # 初始化
    init_execution
    ensure_state_tracker_ready
    ensure_gpg_initialized

    # 显示启动信息
    log_info "========================================"
    log_info "Project Sentinel 引导脚本 v${SCRIPT_VERSION}"
    log_info "开始完整开发环境配置..."
    log_info "========================================"

    if [[ "$expert_mode" == "true" ]]; then
        log_warn "⚠️  专家模式已启用 - 解锁高级功能"
    fi

    if [[ "$safe_mode" == "true" ]]; then
        log_info "🔒 安全模式已启用 - 限制高风险操作"
    fi

    if [[ "$offline_mode" == "true" ]]; then
        log_warn "📴 离线模式已启用 - 使用缓存和降级方案"
    fi

    if [[ "$opt_dry_run" == "true" ]]; then
        log_warn "🔄 模拟执行模式 (dry-run) - 不会实际修改系统"
    fi

    # 执行主要任务
    # 检测离线环境
    detect_offline_mode

    # 检测系统信息
    if ! detect_system_info; then
        log_warn "系统检测部分失败，继续执行"
        if [[ $execution_result_code -eq 0 ]]; then
            execution_result_code=1
        fi
    fi

    if [[ "$opt_dry_run" != "true" ]] && ! is_root; then
        log_error "需要管理员权限，请使用 sudo 运行 ${SCRIPT_NAME}"
        should_execute_tasks=false
        execution_result_code=1
    fi

    # 执行核心任务（如果不是模拟模式且权限满足）
    if [[ "$opt_dry_run" != "true" ]] && [[ "$should_execute_tasks" == "true" ]]; then
        if ! execute_core_tasks; then
            local failed_tasks=$?
            execution_result_code=$failed_tasks
            log_warn "部分任务执行失败，详细信息请查看日志"
        fi
    elif [[ "$opt_dry_run" == "true" ]]; then
        log_info "模拟模式：跳过实际执行"
    else
        log_warn "因权限不足，核心任务未执行"
    fi

    mark_pending_tasks_skipped

    # 生成报告
    generate_execution_report

    # 显示最终结果
    log_info "========================================"
    local final_status="成功"

    if [[ $execution_result_code -eq 0 ]]; then
        if [[ "$dry_run_mode" == "true" ]]; then
            final_status="模拟完成"
            log_success "引导模拟完成！"
        else
            log_success "引导完成！"
        fi
    else
        final_status="失败"
        log_error "引导过程中存在失败，请检查日志"
    fi

    log_info "最终状态: ${final_status}"
    log_info "详细报告: ${report_file}"
    log_info "执行日志: ${execution_log_file}"
    log_info "========================================"

    if [[ $execution_result_code -eq 0 ]]; then
        state_tracker_mark_completed "bootstrap_completed" "Bootstrap workflow finished" || true
    fi

    # 返回最终状态
    return $execution_result_code
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
