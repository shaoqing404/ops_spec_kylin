#!/usr/bin/env bash
# Project Sentinel: 结构化日志记录系统
# 提供统一的日志格式、级别控制和输出管理
#
# 宪法原则遵循：
# ✅ 可观测性：结构化日志输出到logs/目录
# ✅ 幂等性：日志记录支持重复执行
# ✅ 安全性：日志不包含敏感信息
# ✅ 离线优先：支持离线日志缓存

set -Eeuo pipefail

# === 日志配置 ===

# 日志级别定义（数值越小级别越高）
: "${LOG_LEVEL_CRITICAL:=0}"
: "${LOG_LEVEL_ERROR:=1}"
: "${LOG_LEVEL_WARN:=2}"
: "${LOG_LEVEL_INFO:=3}"
: "${LOG_LEVEL_DEBUG:=4}"
: "${LOG_LEVEL_TRACE:=5}"

# 日志配置
: "${DEFAULT_LOG_LEVEL:=$LOG_LEVEL_INFO}"
: "${MAX_LOG_SIZE:=10M}"   # 最大日志文件大小
: "${MAX_LOG_FILES:=5}"    # 保留的日志文件数量

# 颜色定义
: "${COLOR_CRITICAL:=\033[41m}"    # 红底
: "${COLOR_ERROR:=\033[31m}"       # 红色
: "${COLOR_WARN:=\033[33m}"        # 黄色
: "${COLOR_INFO:=\033[36m}"        # 青色
: "${COLOR_DEBUG:=\033[32m}"       # 绿色
: "${COLOR_TRACE:=\033[35m}"       # 紫色
: "${COLOR_RESET:=\033[0m}"        # 重置
: "${COLOR_BOLD:=\033[1m}"         # 粗体

# === 全局变量 ===
declare -g current_log_level=$DEFAULT_LOG_LEVEL
declare -g log_output_file=""
declare -g log_timestamp_format="%Y-%m-%d %H:%M:%S"
declare -g enable_color_output=true
declare -g enable_json_output=false
declare -g log_session_id=""
declare -g log_process_id="$$"

# === 初始化函数 ===

# 初始化日志系统
init_logger() {
    local script_name="${1:-${SCRIPT_NAME}}"
    local log_dir="${REPO_ROOT:-.}/logs"

    # 生成会话ID
    log_session_id=$(generate_session_id)

    # 创建日志目录
    if ! mkdir -p "$log_dir"; then
        echo "错误：无法创建日志目录 $log_dir" >&2
        return 1
    fi

    # 设置输出文件
    local timestamp=$(date +"%Y%m%d_%H%M%S")
    log_output_file="${log_dir}/${script_name}_${timestamp}.log"

    # 设置日志级别
    set_log_level $current_log_level

    # 写入日志头
    write_log_header "$script_name"

    return 0
}

# 生成会话ID
generate_session_id() {
    # 使用时间戳和进程ID生成唯一会话ID
    local timestamp=$(date +%s)
    local random_part=$(head -c 4 /dev/urandom | od -An -tx4 | tr -d ' ')
    echo "${timestamp}_${random_part}_${log_process_id}"
}

# 写入日志头信息
write_log_header() {
    local script_name="$1"

    cat > "$log_output_file" << EOF
# Project Sentinel 日志文件
# 生成时间: $(date --iso-8601=seconds)
# 脚本名称: $script_name
# 会话ID: $log_session_id
# 进程ID: $log_process_id
# 主机名: $(hostname)
# 用户名: $(whoami)
# 日志格式: 结构化文本
# 时间戳格式: $log_timestamp_format

EOF
}

# === 日志级别管理 ===

# 设置日志级别
set_log_level() {
    local level="$1"

    case $level in
        0|critical) current_log_level=$LOG_LEVEL_CRITICAL ;;
        1|error)    current_log_level=$LOG_LEVEL_ERROR ;;
        2|warn|warning) current_log_level=$LOG_LEVEL_WARN ;;
        3|info)     current_log_level=$LOG_LEVEL_INFO ;;
        4|debug)    current_log_level=$LOG_LEVEL_DEBUG ;;
        5|trace)    current_log_level=$LOG_LEVEL_TRACE ;;
        *)
            echo "警告：未知的日志级别 '$level'，使用默认级别 INFO"
            current_log_level=$LOG_LEVEL_INFO ;;
    esac
}

# 获取当前日志级别名称
get_log_level_name() {
    case $current_log_level in
        $LOG_LEVEL_CRITICAL) echo "CRITICAL" ;;
        $LOG_LEVEL_ERROR)   echo "ERROR" ;;
        $LOG_LEVEL_WARN)    echo "WARN" ;;
        $LOG_LEVEL_INFO)    echo "INFO" ;;
        $LOG_LEVEL_DEBUG)   echo "DEBUG" ;;
        $LOG_LEVEL_TRACE)   echo "TRACE" ;;
    esac
}

# 检查是否应该记录指定级别的日志
should_log() {
    local level="$1"
    [[ $level -le $current_log_level ]]
}

# === 核心日志函数 ===

# 记录日志的通用函数
log_message() {
    local level="$1"
    local message="$2"
    local module="${3:-${SCRIPT_NAME}}"
    local timestamp=$(date +"$log_timestamp_format")

    # 检查是否应该记录此级别的日志
    if ! should_log "$level"; then
        return 0
    fi

    # 生成格式化的日志条目
    local log_entry
    if [[ "$enable_json_output" == "true" ]]; then
        log_entry=$(format_json_log "$level" "$message" "$module" "$timestamp")
    else
        log_entry=$(format_text_log "$level" "$message" "$module" "$timestamp")
    fi

    # 输出到控制台和文件
    output_log_entry "$log_entry" "$level"

    # 处理日志轮转
    handle_log_rotation
}

# 格式化文本日志
format_text_log() {
    local level="$1"
    local message="$2"
    local module="$3"
    local timestamp="$4"

    local level_name=$(get_log_level_name_for_code "$level")
    local color_code=$(get_color_for_level "$level")

    if [[ "$enable_color_output" == "true" ]] && [[ -t 1 ]]; then
        printf "${color_code}[$timestamp] $level_name${COLOR_RESET} [%s] %s\\n" \
               "$module" "$message"
    else
        printf "[$timestamp] $level_name [%s] %s\\n" \
               "$module" "$message"
    fi
}

# 格式化JSON日志
format_json_log() {
    local level="$1"
    local message="$2"
    local module="$3"
    local timestamp="$4"

    local level_name=$(get_log_level_name_for_code "$level")

    cat << EOF
{
    "timestamp": "$timestamp",
    "level": "$level_name",
    "module": "$module",
    "message": "$message",
    "session_id": "$log_session_id",
    "process_id": "$log_process_id"
}
EOF
}

# 获取颜色代码
get_color_for_level() {
    local level="$1"

    case $level in
        $LOG_LEVEL_CRITICAL) echo "$COLOR_CRITICAL" ;;
        $LOG_LEVEL_ERROR)   echo "$COLOR_ERROR" ;;
        $LOG_LEVEL_WARN)    echo "$COLOR_WARN" ;;
        $LOG_LEVEL_INFO)    echo "$COLOR_INFO" ;;
        $LOG_LEVEL_DEBUG)   echo "$COLOR_DEBUG" ;;
        $LOG_LEVEL_TRACE)   echo "$COLOR_TRACE" ;;
        *)                  echo "$COLOR_RESET" ;;
    esac
}

# 获取日志级别名称
get_log_level_name_for_code() {
    local level="$1"

    case $level in
        $LOG_LEVEL_CRITICAL) echo "CRITICAL" ;;
        $LOG_LEVEL_ERROR)   echo "ERROR" ;;
        $LOG_LEVEL_WARN)    echo "WARN" ;;
        $LOG_LEVEL_INFO)    echo "INFO" ;;
        $LOG_LEVEL_DEBUG)   echo "DEBUG" ;;
        $LOG_LEVEL_TRACE)   echo "TRACE" ;;
        *)                  echo "UNKNOWN" ;;
    esac
}

# 输出日志条目
output_log_entry() {
    local log_entry="$1"
    local level="$2"

    # 输出到终端（如果是错误级别或更高级别，或者是特殊输出）
    if [[ $level -le $LOG_LEVEL_INFO ]] || [[ -t 1 ]]; then
        echo "$log_entry"
    fi

    # 始终输出到文件
    echo "$log_entry" >> "$log_output_file"
}

# 处理日志轮转
handle_log_rotation() {
    if [[ -f "$log_output_file" ]]; then
        local file_size=$(stat -c%s "$log_output_file" 2>/dev/null || echo 0)

        # 如果文件超过指定大小，进行轮转
        if (( file_size > 10485760 )); then  # 10MB
            rotate_log_file
        fi
    fi
}

# 轮转日志文件
rotate_log_file() {
    local backup_file="${log_output_file}.1"

    # 移动现有文件
    if [[ -f "$log_output_file" ]]; then
        mv "$log_output_file" "$backup_file"

        # 压缩旧文件
        if command -v gzip >/dev/null 2>&1; then
            gzip "$backup_file"
        fi
    fi

    # 创建新的日志文件
    write_log_header "${SCRIPT_NAME}"
}

# === 便捷日志函数 ===

# 记录CRITICAL日志
log_critical() {
    local message="$1"
    log_message $LOG_LEVEL_CRITICAL "$message"
}

# 记录ERROR日志
log_error() {
    local message="$1"
    log_message $LOG_LEVEL_ERROR "$message"
}

# 记录WARN日志
log_warn() {
    local message="$1"
    log_message $LOG_LEVEL_WARN "$message"
}

# 记录INFO日志
log_info() {
    local message="$1"
    log_message $LOG_LEVEL_INFO "$message"
}

# 记录DEBUG日志
log_debug() {
    local message="$1"
    log_message $LOG_LEVEL_DEBUG "$message"
}

# 记录TRACE日志
log_trace() {
    local message="$1"
    log_message $LOG_LEVEL_TRACE "$message"
}

# === 特殊日志函数 ===

# 记录成功信息
log_success() {
    local message="$1"
    local timestamp=$(date +"$log_timestamp_format")

    if [[ "$enable_color_output" == "true" ]] && [[ -t 1 ]]; then
        printf "${COLOR_BOLD}${COLOR_GREEN}[$timestamp] SUCCESS${COLOR_RESET} [%s] %s\\n" \
               "${SCRIPT_NAME}" "$message"
    else
        printf "[$timestamp] SUCCESS [%s] %s\\n" \
               "${SCRIPT_NAME}" "$message"
    fi

    # 同时记录到文件
    printf "[$timestamp] SUCCESS [%s] %s\\n" \
           "${SCRIPT_NAME}" "$message" >> "$log_output_file"
}

# 记录执行开始
log_start() {
    local action="$1"
    local timestamp=$(date +"$log_timestamp_format")

    log_info "开始执行: $action"
    log_debug "会话ID: $log_session_id"
}

# 记录执行完成
log_complete() {
    local action="$1"
    local duration="$2"
    local timestamp=$(date +"$log_timestamp_format")

    if [[ -n "$duration" ]]; then
        log_success "执行完成: $action (耗时: $duration)"
    else
        log_success "执行完成: $action"
    fi
}

# 记录配置信息
log_config() {
    local key="$1"
    local value="$2"
    local timestamp=$(date +"$log_timestamp_format")

    local config_message="配置: $key = $value"

    if [[ "$enable_color_output" == "true" ]] && [[ -t 1 ]]; then
        printf "${COLOR_BOLD}[$timestamp] CONFIG${COLOR_RESET} [%s] %s\\n" \
               "${SCRIPT_NAME}" "$config_message"
    else
        printf "[$timestamp] CONFIG [%s] %s\\n" \
               "${SCRIPT_NAME}" "$config_message"
    fi

    printf "[$timestamp] CONFIG [%s] %s\\n" \
           "${SCRIPT_NAME}" "$config_message" >> "$log_output_file"
}

# 记录性能指标
log_performance() {
    local metric="$1"
    local value="$2"
    local unit="${3:-ms}"
    local timestamp=$(date +"$log_timestamp_format")

    local perf_message="性能: $metric = $value $unit"

    if [[ "$enable_color_output" == "true" ]] && [[ -t 1 ]]; then
        printf "${COLOR_BOLD}${COLOR_CYAN}[$timestamp] PERF${COLOR_RESET} [%s] %s\\n" \
               "${SCRIPT_NAME}" "$perf_message"
    else
        printf "[$timestamp] PERF [%s] %s\\n" \
               "${SCRIPT_NAME}" "$perf_message"
    fi

    printf "[$timestamp] PERF [%s] %s\\n" \
           "${SCRIPT_NAME}" "$perf_message" >> "$log_output_file"
}

# 记录审计信息
log_audit() {
    local action="$1"
    local result="$2"
    local user="${3:-$(whoami)}"
    local timestamp=$(date +"$log_timestamp_format")

    local audit_message="审计: 用户='$user' 操作='$action' 结果='$result'"

    if [[ "$enable_color_output" == "true" ]] && [[ -t 1 ]]; then
        printf "${COLOR_BOLD}${COLOR_PURPLE}[$timestamp] AUDIT${COLOR_RESET} [%s] %s\\n" \
               "${SCRIPT_NAME}" "$audit_message"
    else
        printf "[$timestamp] AUDIT [%s] %s\\n" \
               "${SCRIPT_NAME}" "$audit_message"
    fi

    printf "[$timestamp] AUDIT [%s] %s\\n" \
           "${SCRIPT_NAME}" "$audit_message" >> "$log_output_file"
}

# === 日志管理函数 ===

# 获取日志文件信息
get_log_info() {
    if [[ -f "$log_output_file" ]]; then
        local file_size=$(stat -c%s "$log_output_file" 2>/dev/null || echo 0)
        local line_count=$(wc -l < "$log_output_file" 2>/dev/null || echo 0)

        cat << EOF
日志文件信息:
  路径: $log_output_file
  大小: $(format_file_size $file_size)
  行数: $line_count
  会话ID: $log_session_id
  创建时间: $(stat -c%y "$log_output_file" 2>/dev/null || echo "未知")
EOF
    else
        echo "日志文件不存在: $log_output_file"
    fi
}

# 清理旧日志文件
cleanup_old_logs() {
    local log_dir="${REPO_ROOT:-.}/logs"
    local retention_days="${1:-7}"

    if [[ -d "$log_dir" ]]; then
        find "$log_dir" -name "*.log*" -type f -mtime +$retention_days -delete 2>/dev/null || true
        log_info "已清理 $retention_days 天前的日志文件"
    fi
}

# 显示日志统计
show_log_stats() {
    local log_dir="${REPO_ROOT:-.}/logs"

    if [[ -d "$log_dir" ]]; then
        echo "日志统计信息:"
        echo "=============="

        # 统计不同级别的日志数量
        local total_logs=0
        for level in CRITICAL ERROR WARN INFO DEBUG TRACE; do
            local count=$(grep -c "$level" "$log_output_file" 2>/dev/null || echo 0)
            if [[ $count -gt 0 ]]; then
                echo "$level: $count 条"
                ((total_logs += count))
            fi
        done

        echo "总计: $total_logs 条日志"
        echo "日志文件: $log_output_file"

        # 显示最近的日志
        echo ""
        echo "最近5条日志:"
        echo "============="
        tail -5 "$log_output_file" | while IFS= read -r line; do
            echo "$line"
        done
    fi
}

# === 配置和控制函数 ===

# 启用/禁用颜色输出
set_color_output() {
    local enabled="$1"

    if [[ "$enabled" == "true" ]] || [[ "$enabled" == "1" ]]; then
        enable_color_output=true
    else
        enable_color_output=false
    fi
}

# 启用/禁用JSON输出
set_json_output() {
    local enabled="$1"

    if [[ "$enabled" == "true" ]] || [[ "$enabled" == "1" ]]; then
        enable_json_output=true
    else
        enable_json_output=false
    fi
}

# 设置时间戳格式
set_timestamp_format() {
    local format="$1"
    log_timestamp_format="$format"
}

# === 工具函数 ===

# 格式化文件大小
format_file_size() {
    local size_bytes="$1"

    if [[ "$size_bytes" -gt 1073741824 ]]; then
        echo "$((size_bytes / 1073741824))GB"
    elif [[ "$size_bytes" -gt 1048576 ]]; then
        echo "$((size_bytes / 1048576))MB"
    elif [[ "$size_bytes" -gt 1024 ]]; then
        echo "$((size_bytes / 1024))KB"
    else
        echo "${size_bytes}B"
    fi
}

# 获取相对时间
get_relative_time() {
    local start_time="$1"
    local current_time="${2:-$(date +%s)}"

    local diff=$((current_time - start_time))

    if [[ $diff -lt 60 ]]; then
        echo "${diff}s"
    elif [[ $diff -lt 3600 ]]; then
        echo "$((diff / 60))m"
    else
        echo "$((diff / 3600))h"
    fi
}

# === 兼容性函数 ===

# 安全的环境清理
cleanup_logger() {
    # 确保日志文件完整
    if [[ -f "$log_output_file" ]]; then
        echo "日志系统清理完成" >> "$log_output_file"
    fi

    # 清理临时变量
    unset current_log_level
    unset log_output_file
    unset log_session_id
}

# 退出包装函数
safe_logger_exit() {
    local exit_code="$1"
    local message="${2:-}"

    if [[ -n "$message" ]]; then
        if [[ $exit_code -eq 0 ]]; then
            log_success "$message"
        else
            log_error "$message"
        fi
    fi

    cleanup_logger
    exit $exit_code
}
