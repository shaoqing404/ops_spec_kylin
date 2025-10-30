#!/usr/bin/env bash
# Project Sentinel: 错误处理框架
# 提供统一的错误处理、重试机制和故障恢复功能
#
# 宪法原则遵循：
# ✅ 幂等性：支持失败重试和状态恢复
# ✅ 安全性：防止错误导致的系统不稳定
# ✅ 最小权限：错误处理不提升权限
# ✅ 可观测性：详细记录错误信息和处理过程

set -Eeuo pipefail

# === 错误处理配置 ===

# 错误重试配置
readonly MAX_RETRY_ATTEMPTS=3
readonly RETRY_DELAY=2

# 错误级别定义
readonly ERROR_FATAL=1     # 致命错误，立即退出
readonly ERROR_RECOVERABLE=2  # 可恢复错误，支持重试
readonly ERROR_WARNING=3     # 警告错误，继续但记录

# 错误码定义
readonly ERROR_SUCCESS=0
readonly ERROR_GENERIC=1
readonly ERROR_NETWORK=2
readonly ERROR_FILE_ACCESS=3
readonly ERROR_PERMISSION=4
readonly ERROR_DEPENDENCY=5
readonly ERROR_VALIDATION=6
readonly ERROR_TIMEOUT=7

# === 全局变量 ===
declare -g error_log_file=""
declare -g recovery_enabled=true
declare -g error_count=0
declare -g last_error_code=0
declare -g last_error_message=""

# === 错误处理核心函数 ===

# 设置错误处理陷阱
setup_error_handling() {
    # 捕获ERR信号（任何命令失败）
    trap 'handle_script_error $LINENO $?' ERR

    # 捕获EXIT信号（脚本退出）
    trap 'handle_script_exit $?' EXIT

    # 捕获INT和TERM信号（中断和终止）
    trap 'handle_script_interrupt' INT TERM

    # 创建错误日志文件
    init_error_log
}

# 初始化错误日志
init_error_log() {
    local log_dir="${REPO_ROOT:-.}/logs"
    mkdir -p "$log_dir" || {
        echo "无法创建日志目录: $log_dir" >&2
        return 1
    }

    local timestamp=$(date +"%Y%m%d_%H%M%S")
    error_log_file="${log_dir}/error_${timestamp}.log"

    # 写入日志头信息
    log_error_header
}

# 写入错误日志头信息
log_error_header() {
    cat > "$error_log_file" << EOF
# Project Sentinel 错误日志
# 生成时间: $(date --iso-8601=seconds)
# 脚本: $SCRIPT_NAME
# PID: $$
# 用户: $(whoami)
# 主机: $(hostname)

EOF
}

# 处理脚本错误（ERR陷阱）
handle_script_error() {
    local line_number="$1"
    local exit_code="$2"
    local script_name="${BASH_SOURCE[1]##*/}"
    local function_name="${FUNCNAME[1]}"

    # 获取错误上下文
    local error_context=$(get_error_context)

    # 记录错误
    log_error_entry "$line_number" "$exit_code" "$script_name" "$function_name" "$error_context"

    # 更新全局错误计数
    ((error_count++))

    # 保存最后错误信息
    last_error_code=$exit_code
    last_error_message="第$line_number行执行失败 (退出码: $exit_code)"

    # 判断是否需要终止脚本
    if [[ $exit_code -ge 100 ]] || [[ $exit_code -eq $ERROR_FATAL ]]; then
        log_fatal_error "$line_number" "$exit_code" "$error_context"
        cleanup_and_exit $exit_code
    fi

    # 对于可恢复错误，根据配置决定处理方式
    if is_error_recoverable "$exit_code"; then
        log_warning "检测到可恢复错误，继续执行..."
    else
        log_error "不可恢复错误，脚本可能继续但功能受限"
    fi
}

# 处理脚本退出（EXIT陷阱）
handle_script_exit() {
    local exit_code="$1"

    # 记录脚本退出信息
    log_exit_entry $exit_code

    # 如果有错误但脚本正常退出，发出警告
    if [[ $error_count -gt 0 ]] && [[ $exit_code -eq 0 ]]; then
        log_warning "脚本执行完成，但过程中有$error_count个错误"
        echo "警告：执行过程中遇到$error_count个错误，详细信息请查看: $error_log_file"
    fi
}

# 处理脚本中断（INT/TERM陷阱）
handle_script_interrupt() {
    echo ""
    log_warning "检测到脚本中断信号"

    # 记录中断信息
    echo "中断信号: $1" >> "$error_log_file"

    # 执行清理操作
    cleanup_temp

    # 安全退出
    exit 130
}

# 获取错误上下文信息
get_error_context() {
    local context=""

    # 添加环境信息
    context+="当前目录: $(pwd)\\n"
    context+="执行用户: $(whoami)\\n"
    context+="系统时间: $(date)\\n"

    # 添加最后执行的命令
    if [[ -n "${BASH_COMMAND:-}" ]]; then
        context+="最后命令: $BASH_COMMAND\\n"
    fi

    # 添加变量状态
    context+="错误计数: $error_count\\n"
    context+="恢复模式: $recovery_enabled\\n"

    echo -e "$context"
}

# 记录错误条目
log_error_entry() {
    local line_number="$1"
    local exit_code="$2"
    local script_name="$3"
    local function_name="$4"
    local error_context="$5"

    local timestamp=$(date --iso-8601=seconds)

    cat >> "$error_log_file" << EOF
[$timestamp] ERROR
脚本: $script_name
函数: ${function_name:-main}
行号: $line_number
退出码: $exit_code
上下文:
$error_context

EOF
}

# 记录退出条目
log_exit_entry() {
    local exit_code="$1"
    local timestamp=$(date --iso-8601=seconds)

    cat >> "$error_log_file" << EOF
[$timestamp] EXIT
退出码: $exit_code
总错误数: $error_count
最后错误: $last_error_message

EOF
}

# 记录致命错误
log_fatal_error() {
    local line_number="$1"
    local exit_code="$2"
    local error_context="$3"

    local timestamp=$(date --iso-8601=seconds)

    cat >> "$error_log_file" << EOF
[$timestamp] FATAL ERROR
行号: $line_number
退出码: $exit_code
错误类型: 致命错误
处理: 立即终止脚本
上下文:
$error_context

EOF

    echo ""
    echo "❌ 致命错误！脚本无法继续执行"
    echo "错误详情已记录到: $error_log_file"
    echo "请联系技术支持或检查日志文件"
    echo ""
}

# 检查错误是否可恢复
is_error_recoverable() {
    local exit_code="$1"

    # 这些错误码被认为是可恢复的
    case $exit_code in
        $ERROR_NETWORK|$ERROR_TIMEOUT)
            return 0
            ;;
        $ERROR_WARNING)
            return 0
            ;;
        *)
            # 其他错误默认为不可恢复
            return 1
            ;;
    esac
}

# === 重试机制函数 ===

# 带重试的命令执行
retry_command() {
    local max_attempts="${1:-$MAX_RETRY_ATTEMPTS}"
    local delay="${2:-$RETRY_DELAY}"
    local command="$3"
    shift 3
    local args=("$@")

    local attempt=1
    local exit_code=0

    while (( attempt <= max_attempts )); do
        echo -n "尝试 $attempt/$max_attempts: "
        if "$command" "${args[@]}" 2>/dev/null; then
            echo "成功"
            return 0
        else
            exit_code=$?
            echo "失败 (退出码: $exit_code)"

            if (( attempt < max_attempts )); then
                echo -n "等待 $delay 秒后重试..."
                sleep "$delay"
                echo ""
            fi
        fi

        ((attempt++))
    done

    echo "所有重试尝试失败"
    return $exit_code
}

# 网络操作重试
retry_network_operation() {
    local url="$1"
    local max_attempts="${2:-3}"
    local timeout="${3:-10}"

    local attempt=1
    local curl_exit_code=0

    while (( attempt <= max_attempts )); do
        echo -n "网络请求尝试 $attempt/$max_attempts: "
        if curl -s -o /dev/null --connect-timeout "$timeout" --max-time "$timeout" "$url" 2>/dev/null; then
            echo "成功"
            return 0
        else
            curl_exit_code=$?
            echo "失败 (curl退出码: $curl_exit_code)"

            if (( attempt < max_attempts )); then
                sleep 3
            fi
        fi

        ((attempt++))
    done

    echo "网络请求失败"
    return $curl_exit_code
}

# === 错误报告函数 ===

# 生成错误报告
generate_error_report() {
    local report_file="${1:-error_report.txt}"

    cat > "$report_file" << EOF
Project Sentinel 错误报告

=== 基本信息 ===
生成时间: $(date --iso-8601=seconds)
脚本名称: $SCRIPT_NAME
脚本版本: ${SCRIPT_VERSION:-unknown}
执行用户: $(whoami)
执行主机: $(hostname)

=== 错误统计 ===
总错误数: $error_count
最后错误: $last_error_message
错误日志: $error_log_file

=== 错误详情 ===
EOF

    # 附加最近的错误条目
    if [[ -f "$error_log_file" ]]; then
        echo "" >> "$report_file"
        echo "最近错误条目:" >> "$report_file"
        tail -50 "$error_log_file" >> "$report_file"
    fi

    echo "错误报告已生成: $report_file"
}

# 显示错误摘要
show_error_summary() {
    if [[ $error_count -gt 0 ]]; then
        echo ""
        echo "📊 错误执行摘要"
        echo "=================="
        echo "总错误数: $error_count"
        echo "最后错误: $last_error_message"
        echo "错误日志: $error_log_file"
        echo ""

        # 显示最近的错误
        if [[ -f "$error_log_file" ]]; then
            echo "最近错误:"
            tail -10 "$error_log_file" | grep -E "ERROR|FATAL" || echo "无详细错误信息"
        fi
        echo ""
    else
        echo "✅ 无错误执行"
    fi
}

# === 错误码管理函数 ===

# 设置自定义错误码
set_custom_error() {
    local error_code="$1"
    local error_message="$2"

    last_error_code=$error_code
    last_error_message="$error_message"

    echo "$error_message" >&2
    return $error_code
}

# 验证错误码
validate_error_code() {
    local error_code="$1"

    case $error_code in
        [0-9]|1[0-9]|2[0-9]|3[0-9]|4[0-9]|5[0-9]|6[0-9]|7[0-9]|8[0-9]|9[0-9]|1[0-9][0-9]|2[0-9][0-9]|3[0-9][0-9]|4[0-9][0-9]|5[0-9][0-9])
            return 0
            ;;
        *)
            echo "无效的错误码: $error_code" >&2
            return 1
            ;;
    esac
}

# === 恢复和备份函数 ===

# 启用/禁用恢复模式
set_recovery_mode() {
    local enabled="$1"

    if [[ "$enabled" == "true" ]] || [[ "$enabled" == "1" ]]; then
        recovery_enabled=true
        echo "恢复模式已启用"
    else
        recovery_enabled=false
        echo "恢复模式已禁用"
    fi
}

# 执行恢复操作
execute_recovery() {
    local recovery_type="${1:-auto}"

    if [[ "$recovery_enabled" != "true" ]]; then
        echo "错误：恢复模式已禁用"
        return 1
    fi

    case $recovery_type in
        auto)
            log_info "尝试自动恢复..."
            return auto_recovery
            ;;
        manual)
            log_info "需要手动恢复操作"
            return manual_recovery
            ;;
        backup)
            log_info "从备份恢复..."
            return restore_from_backup
            ;;
        *)
            echo "未知的恢复类型: $recovery_type"
            return 1
            ;;
    esac
}

# 自动恢复
auto_recovery() {
    log_info "执行自动恢复流程..."

    # 检查是否可以重试最后的操作
    if [[ $last_error_code -eq $ERROR_NETWORK ]]; then
        log_info "网络错误，尝试重试..."
        sleep 2
        return 0
    elif [[ $last_error_code -eq $ERROR_TIMEOUT ]]; then
        log_info "超时错误，降低超时设置..."
        return 0
    else
        return 1
    fi
}

# 手动恢复
manual_recovery() {
    echo ""
    echo "⚠️  需要手动干预"
    echo "最后错误: $last_error_message"
    echo "错误详情: $error_log_file"
    echo ""
    echo "按回车键继续或 Ctrl+C 退出..."

    read -r
    return 0
}

# 从备份恢复
restore_from_backup() {
    local backup_dir="${CONFIGS_DIR:-./configs}/backup"

    if [[ -d "$backup_dir" ]]; then
        log_info "从备份目录恢复: $backup_dir"
        # 实际的恢复逻辑将在backup_manager.sh中实现
        return 0
    else
        log_error "备份目录不存在: $backup_dir"
        return 1
    fi
}

# === 调试和诊断函数 ===

# 启用调试模式
enable_debug_mode() {
    set -x
    echo "调试模式已启用"
}

# 禁用调试模式
disable_debug_mode() {
    set +x
    echo "调试模式已禁用"
}

# 获取系统诊断信息
get_system_diagnostic() {
    local diagnostic_info=""

    diagnostic_info+="=== 系统信息 ===\\n"
    diagnostic_info+="OS: $(get_distribution_info)\\n"
    diagnostic_info+="Kernel: $(uname -r)\\n"
    diagnostic_info+="Architecture: $(get_architecture)\\n"
    diagnostic_info+="Uptime: $(uptime)\\n"
    diagnostic_info+="Memory: $(free -h | grep '^Mem:')\\n"
    diagnostic_info+="Disk: $(df -h / | tail -1)\\n\\n"

    diagnostic_info+="=== 网络信息 ===\\n"
    diagnostic_info+="Hostname: $(hostname)\\n"
    diagnostic_info+="Network: $(ip route get 8.8.8.8 2>/dev/null | head -1)\\n"
    diagnostic_info+="Ping: $(ping -c 1 8.8.8.8 >/dev/null 2>&1 && echo 'OK' || echo 'FAIL')\\n\\n"

    diagnostic_info+="=== 脚本信息 ===\\n"
    diagnostic_info+="Script: $SCRIPT_NAME\\n"
    diagnostic_info+="PID: $$\\n"
    diagnostic_info+="当前目录: $(pwd)\\n"
    diagnostic_info+="错误计数: $error_count\\n"
    diagnostic_info+="恢复模式: $recovery_enabled\\n"

    echo -e "$diagnostic_info"
}

# 输出调试信息
debug_info() {
    local level="${1:-info}"
    shift
    local message="$*"

    local timestamp=$(date --iso-8601=seconds)

    case $level in
        error)
            echo "[$timestamp] ERROR: $message" >&2
            ;;
        warn)
            echo "[$timestamp] WARN: $message" >&2
            ;;
        info|debug)
            echo "[$timestamp] INFO: $message"
            ;;
        *)
            echo "[$timestamp] $level: $message"
            ;;
    esac
}

# === 兼容性函数 ===

# 安全的环境清理
cleanup_and_exit() {
    local exit_code="${1:-$last_error_code}"

    # 执行清理操作
    cleanup_temp

    # 如果有错误日志，确保其完整性
    if [[ -f "$error_log_file" ]]; then
        echo "清理完成" >> "$error_log_file"
    fi

    # 退出
    exit $exit_code
}

# 兼容性包装函数
safe_exit() {
    local exit_code="$1"
    local message="${2:-}"

    if [[ -n "$message" ]]; then
        if [[ $exit_code -eq 0 ]]; then
            echo "✅ $message"
        else
            echo "❌ $message"
            echo "详细错误请查看: $error_log_file"
        fi
    fi

    cleanup_and_exit $exit_code
}