#!/usr/bin/env bash
# Structured Logging System - Project Sentinel
# 结构化日志记录系统
# 提供统一的日志格式、级别控制、输出管理和审计追踪功能

# 引用基础模板和JSON配置库
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# 日志级别定义
readonly LOG_LEVEL_DEBUG=10
readonly LOG_LEVEL_VERBOSE=20
readonly LOG_LEVEL_INFO=30
readonly LOG_LEVEL_SUCCESS=40
readonly LOG_LEVEL_WARNING=50
readonly LOG_LEVEL_ERROR=60
readonly LOG_LEVEL_CRITICAL=70

# 默认日志级别
LOG_LEVEL_DEFAULT=${LOG_LEVEL_DEFAULT:-$LOG_LEVEL_INFO}
LOG_LEVEL_CURRENT=${LOG_LEVEL:-$LOG_LEVEL_DEFAULT}

# 日志输出格式
LOG_FORMAT_DEFAULT="structured"  # structured, json, simple
LOG_OUTPUT_DEFAULT="console"     # console, file, both
LOG_TIMESTAMP_FORMAT="%Y-%m-%d %H:%M:%S"

# 日志文件配置
LOG_FILE_PATH="logs/operations.log"
LOG_ROTATION_ENABLED=true
LOG_MAX_SIZE="100M"
LOG_KEEP_DAYS=7

# 初始化日志系统
init_logging() {
    local config_file="${1:-configs/logging.json}"

    # 确保日志目录存在
    create_dir "$(dirname "$LOG_FILE_PATH")"

    # 加载配置（如果存在）
    if [[ -f "$config_file" ]]; then
        load_log_config "$config_file"
    fi

    log_debug "日志系统初始化完成 [level=$LOG_LEVEL_CURRENT, format=$LOG_FORMAT_DEFAULT]"
}

# 加载日志配置
load_log_config() {
    local config_file="$1"

    if [[ ! -f "$config_file" ]]; then
        log_warning "配置文件不存在: $config_file，使用默认配置"
        return 1
    fi

    # 一次性读取所有日志配置（性能优化）
    local config_json
    if ! config_json=$(jq -r '.logging' "$config_file" 2>/dev/null); then
        log_warning "配置文件格式错误: $config_file"
        return 1
    fi

    # 解析日志级别
    local level_config
    level_config=$(echo "$config_json" | jq -r '.level // empty' 2>/dev/null)
    if [[ -n "$level_config" ]]; then
        case "$level_config" in
            "debug") LOG_LEVEL_CURRENT=$LOG_LEVEL_DEBUG ;;
            "verbose") LOG_LEVEL_CURRENT=$LOG_LEVEL_VERBOSE ;;
            "info") LOG_LEVEL_CURRENT=$LOG_LEVEL_INFO ;;
            "success") LOG_LEVEL_CURRENT=$LOG_LEVEL_SUCCESS ;;
            "warning") LOG_LEVEL_CURRENT=$LOG_LEVEL_WARNING ;;
            "error") LOG_LEVEL_CURRENT=$LOG_LEVEL_ERROR ;;
            "critical") LOG_LEVEL_CURRENT=$LOG_LEVEL_CRITICAL ;;
            *) log_warning "无效的日志级别: $level_config，使用默认级别" ;;
        esac
    fi

    # 读取其他配置项
    local format_value
    local output_value
    local file_path_value

    format_value=$(echo "$config_json" | jq -r '.format // empty' 2>/dev/null)
    [[ -n "$format_value" ]] && LOG_FORMAT_DEFAULT="$format_value"

    output_value=$(echo "$config_json" | jq -r '.output // empty' 2>/dev/null)
    [[ -n "$output_value" ]] && LOG_OUTPUT_DEFAULT="$output_value"

    file_path_value=$(echo "$config_json" | jq -r '.file_path // empty' 2>/dev/null)
    [[ -n "$file_path_value" ]] && LOG_FILE_PATH="$file_path_value"

    log_debug "配置加载完成: $config_file"
}

# 检查日志级别是否应该输出
should_log() {
    local level="$1"
    [[ $level -ge $LOG_LEVEL_CURRENT ]]
}

# 获取当前时间戳
get_timestamp() {
    date "+$LOG_TIMESTAMP_FORMAT"
}

# 格式化日志消息
format_log_message() {
    local level="$1"
    local message="$2"
    local module="${3:-$(basename "${BASH_SOURCE[1]}")}"
    local line="${4:-${BASH_LINENO[0]}}"

    case "$LOG_FORMAT_DEFAULT" in
        "json")
            cat <<EOF
{
  "timestamp": "$(get_timestamp)",
  "level": "$(get_level_name "$level")",
  "module": "$module",
  "line": $line,
  "message": "$message",
  "hostname": "$(hostname)",
  "pid": $$,
  "uid": $UID
}
EOF
            ;;
        "structured")
            local timestamp=$(get_timestamp)
            local level_name=$(get_level_name "$level")
            local color=$(get_level_color "$level")
            local reset_color='\033[0m'

            printf "${color}[%s] [%s] [%s:%d]${reset_color} %s\n" \
                "$timestamp" "$level_name" "$module" "$line" "$message"
            ;;
        "simple")
            printf "[%s] [%s] %s\n" "$(get_timestamp)" "$(get_level_name "$level")" "$message"
            ;;
        *)
            echo "$message"
            ;;
    esac
}

# 获取日志级别名称
get_level_name() {
    local level="$1"
    case "$level" in
        $LOG_LEVEL_DEBUG) echo "DEBUG" ;;
        $LOG_LEVEL_VERBOSE) echo "VERBOSE" ;;
        $LOG_LEVEL_INFO) echo "INFO" ;;
        $LOG_LEVEL_SUCCESS) echo "SUCCESS" ;;
        $LOG_LEVEL_WARNING) echo "WARNING" ;;
        $LOG_LEVEL_ERROR) echo "ERROR" ;;
        $LOG_LEVEL_CRITICAL) echo "CRITICAL" ;;
        *) echo "UNKNOWN" ;;
    esac
}

# 获取日志级别颜色
get_level_color() {
    local level="$1"
    case "$level" in
        $LOG_LEVEL_DEBUG) echo '\033[0;36m' ;;     # Cyan
        $LOG_LEVEL_VERBOSE) echo '\033[0;32m' ;;   # Green
        $LOG_LEVEL_INFO) echo '\033[0;34m' ;;      # Blue
        $LOG_LEVEL_SUCCESS) echo '\033[1;32m' ;;   # Bright Green
        $LOG_LEVEL_WARNING) echo '\033[1;33m' ;;   # Yellow
        $LOG_LEVEL_ERROR) echo '\033[0;31m' ;;     # Red
        $LOG_LEVEL_CRITICAL) echo '\033[1;31m' ;;  # Bright Red
        *) echo '\033[0m' ;;                       # No Color
    esac
}

# 输出到文件
log_to_file() {
    local message="$1"

    # 确保日志文件目录存在
    create_dir "$(dirname "$LOG_FILE_PATH")"

    # 写入日志文件
    echo "$message" >> "$LOG_FILE_PATH"

    # 检查日志轮转
    if [[ "$LOG_ROTATION_ENABLED" == "true" ]]; then
        rotate_log_file
    fi
}

# 日志轮转
rotate_log_file() {
    local log_size
    log_size=$(stat -f%z "$LOG_FILE_PATH" 2>/dev/null || stat -c%s "$LOG_FILE_PATH" 2>/dev/null)

    # 检查是否超过最大大小
    local max_size_bytes
    case "$LOG_MAX_SIZE" in
        *M) max_size_bytes=$(( ${LOG_MAX_SIZE%M} * 1024 * 1024 )) ;;
        *K) max_size_bytes=$(( ${LOG_MAX_SIZE%K} * 1024 )) ;;
        *) max_size_bytes=$(( LOG_MAX_SIZE )) ;;
    esac

    if [[ $log_size -gt $max_size_bytes ]]; then
        local backup_file="$LOG_FILE_PATH.$(date +%Y%m%d_%H%M%S)"
        mv "$LOG_FILE_PATH" "$backup_file"
        log_info "日志文件已轮转: $backup_file"

        # 清理旧日志文件
        cleanup_old_logs
    fi
}

# 清理旧日志文件
cleanup_old_logs() {
    if [[ $LOG_KEEP_DAYS -gt 0 ]]; then
        find "$(dirname "$LOG_FILE_PATH")" -name "$(basename "$LOG_FILE_PATH").*" \
            -type f -mtime +$LOG_KEEP_DAYS -delete 2>/dev/null || true
    fi
}

# 通用日志函数
log_message() {
    local level="$1"
    local message="$2"
    local module="${3:-$(basename "${BASH_SOURCE[1]}")}"
    local line="${4:-${BASH_LINENO[0]}}"

    # 检查是否应该记录此级别的日志
    if ! should_log "$level"; then
        return 0
    fi

    # 格式化消息
    local formatted_message
    formatted_message=$(format_log_message "$level" "$message" "$module" "$line")

    # 输出到不同目标
    case "$LOG_OUTPUT_DEFAULT" in
        "console")
            echo -e "$formatted_message"
            ;;
        "file")
            log_to_file "$formatted_message"
            ;;
        "both")
            echo -e "$formatted_message"
            log_to_file "$formatted_message"
            ;;
        *)
            echo -e "$formatted_message"
            ;;
    esac
}

# 特定级别的日志函数
log_debug() {
    log_message $LOG_LEVEL_DEBUG "$1"
}

log_verbose() {
    log_message $LOG_LEVEL_VERBOSE "$1"
}

log_info() {
    log_message $LOG_LEVEL_INFO "$1"
}

log_success() {
    log_message $LOG_LEVEL_SUCCESS "$1"
}

log_warning() {
    log_message $LOG_LEVEL_WARNING "$1"
}

log_error() {
    log_message $LOG_LEVEL_ERROR "$1"
}

log_critical() {
    log_message $LOG_LEVEL_CRITICAL "$1"
}

# 审计日志函数
log_audit() {
    local action="$1"
    local target="$2"
    local status="${3:-success}"
    local details="${4:-}"

    local audit_message
    audit_message=$(format_log_message $LOG_LEVEL_INFO "AUDIT: action=$action target=$target status=$status details=$details")

    # 审计日志总是输出到文件
    log_to_file "$audit_message"
    echo -e "$audit_message"
}

# 性能日志函数
log_performance() {
    local operation="$1"
    local duration="$2"
    local status="${3:-success}"
    local details="${4:-}"

    log_message $LOG_LEVEL_INFO "PERF: operation=$operation duration=${duration}ms status=$status details=$details"
}

# 上下文日志函数
begin_context() {
    local context="$1"
    local id="${2:-$RANDOM}"

    log_verbose "BEGIN: $context [id=$id]"
    echo "$id"
}

end_context() {
    local context="$1"
    local id="$2"
    local duration="${3:-unknown}"

    log_verbose "END: $context [id=$id duration=$duration]"
}

# 错误处理包装器
log_on_error() {
    local command="$*"
    local description="${2:-$command}"

    if ! eval "$command"; then
        log_error "命令执行失败: $description"
        return 1
    fi
    return 0
}

# 创建日志聚合报告
generate_log_report() {
    local since="${1:-1 hour ago}"
    local output_file="${2:-logs/report_$(date +%Y%m%d_%H%M%S).json}"

    if [[ ! -f "$LOG_FILE_PATH" ]]; then
        log_warning "日志文件不存在: $LOG_FILE_PATH"
        return 1
    fi

    # 生成聚合报告
    local report_content
    report_content=$(cat <<EOF
{
  "generated_at": "$(get_timestamp)",
  "period": "since $since",
  "summary": {
    "total_entries": $(grep -c "^\[" "$LOG_FILE_PATH" || echo "0"),
    "by_level": {
      "debug": $(grep -c "\[DEBUG\]" "$LOG_FILE_PATH" || echo "0"),
      "info": $(grep -c "\[INFO\]" "$LOG_FILE_PATH" || echo "0"),
      "warning": $(grep -c "\[WARNING\]" "$LOG_FILE_PATH" || echo "0"),
      "error": $(grep -c "\[ERROR\]" "$LOG_FILE_PATH" || echo "0"),
      "critical": $(grep -c "\[CRITICAL\]" "$LOG_FILE_PATH" || echo "0")
    },
    "recent_entries": $(tail -20 "$LOG_FILE_PATH" | grep "^\[" || echo "")
  }
}
EOF
)

    # 保存报告
    echo "$report_content" > "$output_file"
    log_success "日志报告已生成: $output_file"
}

# 主函数 - 显示日志系统信息
main() {
    echo "结构化日志系统初始化完成"
    echo "当前配置:"
    echo "  日志级别: $(get_level_name $LOG_LEVEL_CURRENT)"
    echo "  输出格式: $LOG_FORMAT_DEFAULT"
    echo "  输出目标: $LOG_OUTPUT_DEFAULT"
    echo "  日志文件: $LOG_FILE_PATH"
}

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 参数解析（主要用于测试和调试）
    while [[ $# -gt 0 ]]; do
        case $1 in
            -l|--level)
                case "$2" in
                    debug) LOG_LEVEL_CURRENT=$LOG_LEVEL_DEBUG ;;
                    verbose) LOG_LEVEL_CURRENT=$LOG_LEVEL_VERBOSE ;;
                    info) LOG_LEVEL_CURRENT=$LOG_LEVEL_INFO ;;
                    success) LOG_LEVEL_CURRENT=$LOG_LEVEL_SUCCESS ;;
                    warning) LOG_LEVEL_CURRENT=$LOG_LEVEL_WARNING ;;
                    error) LOG_LEVEL_CURRENT=$LOG_LEVEL_ERROR ;;
                    critical) LOG_LEVEL_CURRENT=$LOG_LEVEL_CRITICAL ;;
                    *) echo "无效的日志级别: $2" ;;
                esac
                shift 2
                ;;
            -f|--format)
                case "$2" in
                    json|structured|simple)
                        LOG_FORMAT_DEFAULT="$2"
                        ;;
                    *) echo "无效的格式: $2" ;;
                esac
                shift 2
                ;;
            -o|--output)
                case "$2" in
                    console|file|both)
                        LOG_OUTPUT_DEFAULT="$2"
                        ;;
                    *) echo "无效的输出目标: $2" ;;
                esac
                shift 2
                ;;
            --report)
                generate_log_report
                shift
                ;;
            -h|--help)
                echo "用法: $0 [选项]"
                echo "选项:"
                echo "  -l, --level LEVEL     设置日志级别 (debug,verbose,info,success,warning,error,critical)"
                echo "  -f, --format FORMAT   设置输出格式 (json,structured,simple)"
                echo "  -o, --output TARGET   设置输出目标 (console,file,both)"
                echo "  --report              生成日志报告"
                echo "  -h, --help            显示帮助"
                exit 0
                ;;
            *)
                error_exit "未知参数: $1"
                ;;
        esac
    done

    init_logging
    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi