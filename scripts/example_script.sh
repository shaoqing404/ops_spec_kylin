#!/usr/bin/env bash
# Project Sentinel: 示例脚本 - 展示 CLI 解析器的集成使用
# 功能：演示如何在其他脚本中使用 CLI 参数解析框架

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# === 引入 CLI 解析器库 ===
# 注意：这个脚本展示如何将 cli_parser.sh 作为库使用
source "${SCRIPT_DIR}/cli_parser.sh"

# === 自定义函数 ===
show_custom_usage() {
    cat << 'EOF'
示例脚本

Usage: example_script.sh [OPTIONS] COMMAND

功能：演示 CLI 解析器的集成使用，提供标准化的命令行接口。

选项:
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，显示将要执行的操作而不实际执行
  --help, -h            显示此帮助信息
  --custom-option VAL    自定义选项示例

命令:
  test                  运行测试命令
  status                显示状态信息
  config                显示配置信息

示例:
  ./example_script.sh --verbose test
  ./example_script.sh --dry-run status
  ./example_script.sh config --custom-option value

EOF
}

# 处理自定义参数
process_custom_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --custom-option)
                if [[ -n "$2" ]]; then
                    add_argument "custom_option" "$2"
                    shift 2
                else
                    error_exit "缺少 --custom-option 参数"
                fi
                ;;
            --config-file|-c)
                if [[ -n "$2" ]]; then
                    add_argument "config_file" "$2"
                    shift 2
                else
                    error_exit "缺少 --config-file 参数"
                fi
                ;;
            *)
                # 未知参数传递给父解析器
                break
                ;;
        esac
    done
}

# 测试命令
execute_test_command() {
    log_info "执行测试命令..."

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "执行测试" "测试命令"
        return 0
    fi

    log_success "测试命令执行成功"
    echo "测试结果: 通过"
    return 0
}

# 状态命令
execute_status_command() {
    log_info "获取状态信息..."

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "获取状态" "状态信息"
        return 0
    fi

    echo "状态信息:"
    echo "  详细模式: $verbose_mode"
    echo "  干运行模式: $dry_run_mode"
    echo "  强制模式: $force_mode"
    echo "  超时设置: ${timeout_value}秒"

    # 显示自定义参数
    local custom_option
    custom_option=$(get_argument "custom_option")
    if [[ -n "$custom_option" ]]; then
        echo "  自定义选项: $custom_option"
    fi

    local config_file
    config_file=$(get_argument "config_file")
    if [[ -n "$config_file" ]]; then
        echo "  配置文件: $config_file"
    fi

    log_success "状态信息显示完成"
    return 0
}

# 配置命令
execute_config_command() {
    log_info "显示配置信息..."

    if [[ "$dry_run_mode" == "true" ]]; then
        execute_dry_run "显示配置" "配置信息"
        return 0
    fi

    # 显示所有参数
    echo "当前配置:"
    show_arguments
    log_success "配置信息显示完成"
    return 0
}

# 主函数
main() {
    local start_time=$(date +%s)
    local cmd=""

    # 解析标准参数
    parse_standard_arguments "$@"

    # 处理自定义参数
    process_custom_arguments "$@"

    # 获取命令
    cmd="${ARGUMENTS_MAP[command]:-}"

    # 执行相应命令
    case "$cmd" in
        test)
            execute_test_command
            ;;
        status)
            execute_status_command
            ;;
        config)
            execute_config_command
            ;;
        *)
            if [[ -n "$cmd" ]]; then
                error_exit "未知命令: $cmd"
            fi
            # 如果没有指定命令，显示默认行为
            log_info "示例脚本已初始化，使用 --help 查看可用命令"
            show_custom_usage
            ;;
    esac

    local end_time=$(date +%s)

    # 显示执行摘要
    if [[ "$verbose_mode" == "true" ]]; then
        show_execution_summary "$start_time" "$end_time" "success"
    fi

    return 0
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi