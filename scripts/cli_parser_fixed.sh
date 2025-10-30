#!/usr/bin/env bash
# CLI 参数解析框架 - Project Sentinel
# 功能：提供统一的命令行参数解析、验证和帮助生成功能，可作为库被其他脚本引入

# === 路径与常量（使用变量而非 readonly）===
SCRIPT_DIR="${SCRIPT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
REPO_ROOT="${REPO_ROOT:-$(cd "${SCRIPT_DIR}/.." && pwd)}"

# 默认配置（使用变量）
DEFAULT_VERBOSE="${DEFAULT_VERBOSE:-false}"
DEFAULT_DRY_RUN="${DEFAULT_DRY_RUN:-false}"
DEFAULT_HELP="${DEFAULT_HELP:-false}"
DEFAULT_FORCE="${DEFAULT_FORCE:-false}"
DEFAULT_TIMEOUT="${DEFAULT_TIMEOUT:-30}"

# 常量
readonly ERROR_INVALID_ARG="${ERROR_INVALID_ARG:-错误：无效的参数}"
readonly ERROR_MISSING_REQUIRED="${ERROR_MISSING_REQUIRED:-错误：缺少必需的参数}"
readonly ERROR_INVALID_VALUE="${ERROR_INVALID_VALUE:-错误：无效的参数值}"
readonly INFO_USAGE="${INFO_USAGE:-用法信息}"
readonly INFO_DESCRIPTION="${INFO_DESCRIPTION:-功能描述}"

# === 全局变量（可被其他脚本修改）===
verbose_mode="${verbose_mode:-$DEFAULT_VERBOSE}"
dry_run_mode="${dry_run_mode:-$DEFAULT_DRY_RUN}"
help_mode="${help_mode:-$DEFAULT_HELP}"
force_mode="${force_mode:-$DEFAULT_FORCE}"
timeout_value="${timeout_value:-$DEFAULT_TIMEOUT}"
command_name="${command_name:-}"
subcommand="${subcommand:-}"

# 命令行参数存储
declare -gA ARGUMENTS_MAP=()

# === 工具函数 ===

# 日志函数（支持被其他脚本调用）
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

# 显示错误并退出（可被覆盖）
error_exit() {
    local error_msg="$1"
    local exit_code="${2:-1}"
    log_error "$error_msg"
    exit "$exit_code"
}

# 显示使用说明
show_usage() {
    local script_name="${0##*/}"
    cat << EOF
${INFO_USAGE}:
  $script_name [OPTIONS] [COMMAND]

${INFO_DESCRIPTION}:
  Project Sentinel的统一CLI参数解析框架，提供标准化的命令行接口。

选项:
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，显示将要执行的操作而不实际执行
  --help, -h            显示帮助信息
  --force, -f           强制模式，跳过确认提示
  --timeout SECONDS     设置超时时间（默认: $DEFAULT_TIMEOUT）

命令:
  parse                 解析参数示例
  validate              验证参数示例
  generate-help         生成帮助文档示例

示例:
  $script_name --verbose --timeout 60 parse --input file.txt
  $script_name --dry-run validate --config config.json
  $script_name generate-help --output help.md

EOF
}

# 生成标准帮助文档
generate_standard_help() {
    local script_name="${1:-${0##*/}}"
    local description="${2:-"CLI参数解析框架"}"
    local usage="${3:-"$script_name [OPTIONS] [COMMAND]"}"

    cat << EOF
---
title: $script_name 帮助文档
generated_at: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
---

# $script_name

$description

## 使用方法

$usage

## 可用选项

### 全局选项

| 选项 | 简写 | 描述 | 默认值 |
|------|------|------|--------|
| --verbose | -v | 启用详细输出模式 | $DEFAULT_VERBOSE |
| --dry-run | -n | 干运行模式，不执行实际操作 | $DEFAULT_DRY_RUN |
| --help | -h | 显示帮助信息 | - |
| --force | -f | 强制模式，跳过确认 | $DEFAULT_FORCE |
| --timeout | -t | 设置超时时间（秒） | $DEFAULT_TIMEOUT |

### 命令选项

#### parse 命令
解析配置参数。

示例：
\`\`\`bash
$script_name parse --input config.json --format json
\`\`\`

#### validate 命令
验证参数有效性。

示例：
\`\`\`bash
$script_name validate --config file.conf
\`\`\`

#### generate-help 命令
生成帮助文档。

示例：
\`\`\`bash
$script_name generate-help --output help.md
\`\`\`

## 输出格式

- 正常输出：包含操作结果和状态信息
- 详细模式：额外显示调试信息和处理步骤
- 错误输出：包含错误详情和建议解决方案

## 环境变量

| 变量名 | 描述 | 示例 |
|--------|------|------|
| VERBOSE | 启用详细输出（1=true, 0=false） | export VERBOSE=1 |
| DRY_RUN | 启用干运行模式（1=true, 0=false） | export DRY_RUN=1 |
| TIMEOUT | 默认超时时间 | export TIMEOUT=60 |

EOF
}

# 验证是否为有效整数
is_valid_integer() {
    local value="$1"
    [[ "$value" =~ ^[0-9]+$ ]]
}

# 验证是否为有效布尔值
is_valid_boolean() {
    local value="$1"
    [[ "$value" =~ ^(true|false|yes|no|1|0)$ ]]
}

# 验证文件是否存在
validate_file_exists() {
    local file_path="$1"
    if [[ ! -f "$file_path" ]]; then
        error_exit "$ERROR_INVALID_VALUE: 文件不存在: $file_path"
    fi
}

# 验证目录是否存在
validate_dir_exists() {
    local dir_path="$1"
    if [[ ! -d "$dir_path" ]]; then
        error_exit "$ERROR_INVALID_VALUE: 目录不存在: $dir_path"
    fi
}

# 解析超时值
parse_timeout() {
    local timeout_val="$1"

    if ! is_valid_integer "$timeout_val"; then
        error_exit "$ERROR_INVALID_VALUE: 超时时间必须是正整数"
    fi

    if (( timeout_val <= 0 )); then
        error_exit "$ERROR_INVALID_VALUE: 超时时间必须大于0"
    fi

    timeout_value="$timeout_val"
}

# 解析布尔值
parse_boolean() {
    local value="$1"
    case "$value" in
        true|yes|1)
            echo "true"
            ;;
        false|no|0)
            echo "false"
            ;;
        *)
            error_exit "$ERROR_INVALID_VALUE: 无效的布尔值: $value"
            ;;
    esac
}

# 添加参数到映射
add_argument() {
    local key="$1"
    local value="$2"
    ARGUMENTS_MAP["$key"]="$value"
}

# 获取参数值
get_argument() {
    local key="$1"
    echo "${ARGUMENTS_MAP[$key]:-}"
}

# 检查参数是否存在
has_argument() {
    local key="$1"
    [[ -n "${ARGUMENTS_MAP[$key]:-}" ]] && return 0 || return 1
}

# 显示参数映射（调试用）
show_arguments() {
    log_debug "当前参数映射:"
    for key in "${!ARGUMENTS_MAP[@]}"; do
        log_debug "  $key: ${ARGUMENTS_MAP[$key]}"
    done
}

# 执行干运行模式
execute_dry_run() {
    local action="$1"
    local target="$2"

    log_info "干运行模式：$action $target"
    log_info "实际执行将：$action $target"
    return 0
}

# 安全执行命令
safe_execute() {
    local command="$1"
    local description="$2"

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "$description" "$command"
        return 0
    fi

    log_info "执行: $description"
    if eval "$command"; then
        log_success "执行成功: $description"
        return 0
    else
        error_exit "执行失败: $description"
        return 1
    fi
}

# 创建目录（安全模式）
create_directory_safe() {
    local dir_path="$1"
    local description="${2:-"创建目录 $dir_path"}"

    if [[ -z "$dir_path" ]]; then
        error_exit "$ERROR_MISSING_REQUIRED: 目录路径不能为空"
    fi

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "创建目录" "$dir_path"
        return 0
    fi

    if [[ -d "$dir_path" ]]; then
        log_debug "目录已存在: $dir_path"
        return 0
    fi

    if mkdir -p "$dir_path"; then
        log_debug "成功创建目录: $dir_path"
        return 0
    else
        error_exit "$ERROR_INVALID_VALUE: 无法创建目录: $dir_path"
        return 1
    fi
}

# 读取配置文件
read_config_file() {
    local config_path="$1"
    local default_content="$2"

    if [[ -f "$config_path" ]]; then
        cat "$config_path"
    else
        echo "$default_content"
    fi
}

# 写入配置文件
write_config_file() {
    local config_path="$1"
    local content="$2"

    create_directory_safe "$(dirname "$config_path")"

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "写入配置文件" "$config_path"
        return 0
    fi

    echo "$content" > "$config_path"
    log_debug "配置文件已写入: $config_path"
    return 0
}

# 显示执行摘要
show_execution_summary() {
    local start_time="$1"
    local end_time="$2"
    local status="$3"

    local duration=$((end_time - start_time))
    local status_icon="✅"

    if [[ "$status" != "success" ]]; then
        status_icon="❌"
    fi

    echo
    echo "----------------------------------------"
    echo "执行摘要:"
    echo "  状态: $status_icon $status"
    echo "  持续时间: ${duration}秒"
    echo "  详细模式: $verbose_mode"
    echo "  干运行模式: $dry_run_mode"
    echo "  超时设置: ${timeout_value}秒"
    echo "----------------------------------------"
    echo
}

# 解析标准参数
parse_standard_arguments() {
    local start_time=$(date +%s)

    while [[ $# -gt 0 ]]; do
        case $1 in
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
                ;;
            --help|-h)
                help_mode=true
                shift
                ;;
            --force|-f)
                force_mode=true
                shift
                ;;
            --timeout|-t)
                if [[ -z "$2" ]]; then
                    error_exit "$ERROR_MISSING_REQUIRED: --timeout 需要一个值"
                fi
                parse_timeout "$2"
                shift 2
                ;;
            --command)
                if [[ -z "$2" ]]; then
                    error_exit "$ERROR_MISSING_REQUIRED: --command 需要一个值"
                fi
                command_name="$2"
                shift 2
                ;;
            --subcommand)
                if [[ -z "$2" ]]; then
                    error_exit "$ERROR_MISSING_REQUIRED: --subcommand 需要一个值"
                fi
                subcommand="$2"
                shift 2
                ;;
            *)
                # 如果参数以--开头但不匹配已知选项，可能是配置参数
                if [[ "$1" =~ ^--(.+) ]]; then
                    local param_name="${BASH_REMATCH[1]}"
                    if [[ -n "$2" && ! "$2" =~ ^--.* ]]; then
                        add_argument "$param_name" "$2"
                        shift 2
                    else
                        add_argument "$param_name" "true"
                        shift
                    fi
                else
                    # 未知参数
                    error_exit "$ERROR_INVALID_ARG: 未知参数: $1"
                fi
                ;;
        esac
    done

    # 检查环境变量覆盖（可被其他脚本设置）
    if [[ -n "${VERBOSE:-}" ]]; then
        verbose_mode=$(parse_boolean "$VERBOSE")
    fi

    if [[ -n "${DRY_RUN:-}" ]]; then
        dry_run_mode=$(parse_boolean "$DRY_RUN")
    fi

    if [[ -n "${FORCE:-}" ]]; then
        force_mode=$(parse_boolean "$FORCE")
    fi

    if [[ -n "${TIMEOUT:-}" ]]; then
        parse_timeout "$TIMEOUT"
    fi

    # 显示帮助
    if [[ "$help_mode" == "true" ]]; then
        show_usage
        # 如果被 source，则不退出
        if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
            return 0
        else
            exit 0
        fi
    fi

    # 保存解析后的参数
    add_argument "verbose" "$verbose_mode"
    add_argument "dry_run" "$dry_run_mode"
    add_argument "help" "$help_mode"
    add_argument "force" "$force_mode"
    add_argument "timeout" "$timeout_value"
    add_argument "command" "$command_name"
    add_argument "subcommand" "$subcommand"

    local end_time=$(date +%s)
    log_debug "参数解析完成，耗时: $((end_time - start_time))秒"

    return 0
}

# 验证必需参数
validate_required_arguments() {
    local required_params=("${!ARGUMENTS_MAP[@]}")
    local missing_params=()

    # 这里可以添加特定的验证逻辑
    # 例如：检查某些参数是否必须存在

    if [[ ${#missing_params[@]} -gt 0 ]]; then
        log_error "缺少必需参数: ${missing_params[*]}"
        return 1
    fi

    return 0
}

# 显示解析结果
show_parse_result() {
    echo
    echo "解析结果:"
    echo "=========="
    echo "  详细模式: $verbose_mode"
    echo "  干运行模式: $dry_run_mode"
    echo "  强制模式: $force_mode"
    echo "  超时时间: ${timeout_value}秒"
    echo "  命令: ${command_name:-未指定}"
    echo "  子命令: ${subcommand:-未指定}"
    echo

    if [[ ${#ARGUMENTS_MAP[@]} -gt 0 ]]; then
        echo "自定义参数:"
        for key in "${!ARGUMENTS_MAP[@]}"; do
            if [[ ! "$key" =~ ^(verbose|dry_run|help|force|timeout|command|subcommand)$ ]]; then
                echo "  $key: ${ARGUMENTS_MAP[$key]}"
            fi
        done
        echo
    fi
}

# 子命令：parse 示例
execute_parse_command() {
    local input_file="$1"
    local format="${2:-json}"

    log_info "开始解析操作..."
    log_debug "  输入文件: ${input_file:-stdin}"
    log_debug "  格式: $format"

    if [[ -n "$input_file" ]]; then
        validate_file_exists "$input_file"
        log_success "输入文件验证通过"
    else
        log_warning "未指定输入文件，将使用标准输入"
    fi

    # 在实际实现中，这里会添加具体的解析逻辑
    case "$format" in
        json)
            log_debug "使用JSON格式解析"
            ;;
        yaml)
            log_debug "使用YAML格式解析"
            ;;
        ini)
            log_debug "使用INI格式解析"
            ;;
        *)
            error_exit "$ERROR_INVALID_VALUE: 不支持的格式: $format"
            ;;
    esac

    log_success "解析操作完成"
    return 0
}

# 子命令：validate 示例
execute_validate_command() {
    local config_file="$1"

    log_info "开始验证操作..."

    if [[ -z "$config_file" ]]; then
        error_exit "$ERROR_MISSING_REQUIRED: --config 文件路径不能为空"
    fi

    validate_file_exists "$config_file"
    log_success "配置文件验证通过"

    # 在实际实现中，这里会添加具体的验证逻辑
    log_debug "正在验证配置文件格式..."
    sleep 1  # 模拟验证过程

    log_success "配置文件验证通过"
    return 0
}

# 子命令：generate-help 示例
execute_generate_help_command() {
    local output_file="$1"
    local script_name="${2:-${0##*/}}"

    log_info "生成帮助文档..."

    if [[ -z "$output_file" ]]; then
        log_warning "未指定输出文件，将在控制台显示"
        generate_standard_help "$script_name"
        # 如果被 source，不要输出到控制台
        if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
            return 0
        fi
        return 0
    fi

    create_directory_safe "$(dirname "$output_file")"

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "生成帮助文档" "$output_file"
        return 0
    fi

    generate_standard_help "$script_name" > "$output_file"
    log_success "帮助文档已生成: $output_file"
    return 0
}

# 执行子命令
execute_command() {
    local cmd="$1"
    shift

    case "$cmd" in
        parse)
            execute_parse_command "$@"
            ;;
        validate)
            execute_validate_command "$@"
            ;;
        generate-help)
            execute_generate_help_command "$@"
            ;;
        *)
            if [[ -n "$cmd" ]]; then
                error_exit "$ERROR_INVALID_ARG: 未知命令: $cmd"
            fi
            # 如果没有指定命令，显示默认行为
            # 如果被 source，则不显示信息
            if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
                log_info "CLI参数解析框架已初始化"
                show_parse_result
            fi
            ;;
    esac
}

# === 库函数（可被其他脚本安全调用）===

# 初始化函数（供其他脚本调用）
cli_parser_init() {
    verbose_mode="$DEFAULT_VERBOSE"
    dry_run_mode="$DEFAULT_DRY_RUN"
    help_mode="$DEFAULT_HELP"
    force_mode="$DEFAULT_FORCE"
    timeout_value="$DEFAULT_TIMEOUT"

    # 检查环境变量
    if [[ -n "${VERBOSE:-}" ]]; then
        verbose_mode=$(parse_boolean "$VERBOSE")
    fi

    if [[ -n "${DRY_RUN:-}" ]]; then
        dry_run_mode=$(parse_boolean "$DRY_RUN")
    fi

    if [[ -n "${FORCE:-}" ]]; then
        force_mode=$(parse_boolean "$FORCE")
    fi

    if [[ -n "${TIMEOUT:-}" ]]; then
        parse_timeout "$TIMEOUT"
    fi

    log_debug "CLI解析器已初始化"
    return 0
}

# 重置函数（供其他脚本调用）
cli_parser_reset() {
    verbose_mode="$DEFAULT_VERBOSE"
    dry_run_mode="$DEFAULT_DRY_RUN"
    help_mode="$DEFAULT_HELP"
    force_mode="$DEFAULT_FORCE"
    timeout_value="$DEFAULT_TIMEOUT"
    command_name=""
    subcommand=""
    ARGUMENTS_MAP=()

    log_debug "CLI解析器已重置"
    return 0
}

# 导出函数列表（供文档生成器使用）
cli_parser_list_functions() {
    cat << 'EOF'
# CLI Parser 库函数
- cli_parser_init() - 初始化解析器
- cli_parser_reset() - 重置解析器状态
- parse_standard_arguments() - 解析命令行参数
- validate_required_arguments() - 验证必需参数
- execute_command() - 执行解析后的命令
- add_argument() - 添加自定义参数
- get_argument() - 获取参数值
- has_argument() - 检查参数是否存在
- execute_dry_run() - 执行干运行
- safe_execute() - 安全执行命令
- create_directory_safe() - 安全创建目录
- show_arguments() - 显示当前参数
EOF
}

# === 主函数 ===

# 解析参数
parse_arguments() {
    local args=()
    while [[ $# -gt 0 ]]; do
        case $1 in
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
                ;;
            --help|-h)
                help_mode=true
                shift
                ;;
            --force|-f)
                force_mode=true
                shift
                ;;
            --timeout|-t)
                if [[ -z "$2" ]]; then
                    error_exit "$ERROR_MISSING_REQUIRED: --timeout 需要一个值"
                fi
                parse_timeout "$2"
                shift 2
                ;;
            --command)
                if [[ -z "$2" ]]; then
                    error_exit "$ERROR_MISSING_REQUIRED: --command 需要一个值"
                fi
                command_name="$2"
                shift 2
                ;;
            --subcommand)
                if [[ -z "$2" ]]; then
                    error_exit "$ERROR_MISSING_REQUIRED: --subcommand 需要一个值"
                fi
                subcommand="$2"
                shift 2
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done

    # 处理收集的参数
    parse_standard_arguments "${args[@]}"
}

# 主函数
main() {
    local start_time=$(date +%s)

    # 如果被 source，则只初始化，不执行主逻辑
    if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
        cli_parser_init
        return 0
    fi

    # 解析参数
    parse_arguments "$@"

    # 验证必需参数
    if ! validate_required_arguments; then
        exit 1
    fi

    # 执行命令
    local cmd="${ARGUMENTS_MAP[command]:-}"
    execute_command "$cmd" "${@:1}"

    local end_time=$(date +%s)

    # 显示执行摘要（仅在直接执行时）
    if [[ "$verbose_mode" == "true" ]]; then
        show_execution_summary "$start_time" "$end_time" "success"
    fi

    return 0
}

# === 脚本入口点 ===
# 如果被 source，则只进行初始化
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi