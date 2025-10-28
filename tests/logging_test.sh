#!/usr/bin/env bash
# Structured Logging Test Suite - Project Sentinel
# 结构化日志系统的单元测试
# 验证日志功能的正确性和可靠性

set -Eeuo pipefail

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_logging_test"
LOG_DIR="$TEST_DIR/logs"
CONFIG_FILE="$TEST_DIR/configs/logging.json"

# 导入日志系统
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/structured_logging.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置测试环境..."
    mkdir -p "$(dirname "$CONFIG_FILE")" "$LOG_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 创建测试配置文件
create_test_config() {
    local config_content='{
  "logging": {
    "level": "debug",
    "format": "json",
    "output": "both",
    "file_path": "'$LOG_DIR'/test.log",
    "rotation": {
      "enabled": true,
      "max_size": "10M",
      "keep_days": 3
    }
  }
}'

    echo "$config_content" > "$CONFIG_FILE"
    echo "测试配置文件创建完成"
}

# 测试1: 基本日志功能
test_basic_logging() {
    echo "测试1: 基本日志功能..."
    local test_config="$TEST_DIR/configs/test.json"
    echo '{"logging": {"level": "debug", "format": "simple", "output": "console"}}' > "$test_config"

    # 初始化日志系统
    init_logging "$test_config"

    # 测试不同级别的日志
    log_debug "这是一条调试消息"
    log_verbose "这是一条详细消息"
    log_info "这是一条信息消息"
    log_success "这是一条成功消息"
    log_warning "这是一条警告消息"
    log_error "这是一条错误消息"
    log_critical "这是一条严重错误消息"

    echo "✅ 基本日志功能测试完成"
    return 0
}

# 测试2: JSON格式输出
test_json_format() {
    echo "测试2: JSON格式输出..."
    local test_config="$TEST_DIR/configs/json.json"
    echo '{"logging": {"level": "info", "format": "json", "output": "console"}}' > "$test_config"

    init_logging "$test_config"

    # 生成JSON日志
    log_info "JSON格式测试消息"

    echo "✅ JSON格式输出测试完成"
    return 0
}

# 测试3: 文件输出和轮转
test_file_output() {
    echo "测试3: 文件输出和轮转..."
    local test_log_file="$LOG_DIR/file_test.log"
    local test_config="$TEST_DIR/configs/file.json"

    echo '{
      "logging": {
        "level": "info",
        "format": "structured",
        "output": "file",
        "file_path": "'$test_log_file'"
      }
    }' > "$test_config"

    init_logging "$test_config"

    # 写入多条日志
    log_info "文件输出测试消息1"
    log_info "文件输出测试消息2"
    log_warning "文件输出警告消息"
    log_error "文件输出错误消息"

    # 检查日志文件是否存在
    if [[ -f "$test_log_file" ]]; then
        echo "✅ 日志文件创建成功"
        echo "日志文件内容:"
        cat "$test_log_file"
    else
        echo "❌ 日志文件未创建"
        return 1
    fi

    return 0
}

# 测试4: 日志级别控制
test_log_levels() {
    echo "测试4: 日志级别控制..."
    local test_config="$TEST_DIR/configs/levels.json"

    # 测试不同级别的过滤
    local levels=("debug" "info" "warning" "error")

    for level in "${levels[@]}"; do
        echo "  测试 $level 级别..."
        echo '{"logging": {"level": "'$level'", "format": "simple", "output": "console"}}' > "$test_config"

        init_logging "$test_config"

        # 生成不同级别的日志
        log_debug "调试消息"
        log_info "信息消息"
        log_warning "警告消息"
        log_error "错误消息"

        echo "  $level 级别测试完成"
    done

    echo "✅ 日志级别控制测试完成"
    return 0
}

# 测试5: 上下文日志
test_context_logging() {
    echo "测试5: 上下文日志..."
    local test_config="$TEST_DIR/configs/context.json"
    echo '{"logging": {"level": "verbose", "format": "simple", "output": "console"}}' > "$test_config"

    init_logging "$test_config"

    # 测试上下文日志
    local context_id
    context_id=$(begin_context "数据库连接")
    sleep 1
    end_context "数据库连接" "$context_id" "2s"

    echo "✅ 上下文日志测试完成"
    return 0
}

# 测试6: 审计日志
test_audit_logging() {
    echo "测试6: 审计日志..."
    local audit_log_file="$LOG_DIR/audit.log"
    local test_config="$TEST_DIR/configs/audit.json"

    echo '{
      "logging": {
        "level": "info",
        "format": "json",
        "output": "file",
        "file_path": "'$audit_log_file'"
      }
    }' > "$test_config"

    init_logging "$test_config"

    # 生成审计日志
    log_audit "用户登录" "web_interface" "success" "user=admin"
    log_audit "文件上传" "/upload" "error" "permission_denied"
    log_audit "系统重启" "reboot" "success"

    # 检查审计日志文件
    if [[ -f "$audit_log_file" ]]; then
        echo "✅ 审计日志文件创建成功"
        echo "审计日志内容:"
        cat "$audit_log_file"
    else
        echo "❌ 审计日志文件未创建"
        return 1
    fi

    return 0
}

# 测试7: 性能日志
test_performance_logging() {
    echo "测试7: 性能日志..."
    local test_config="$TEST_DIR/configs/perf.json"
    echo '{"logging": {"level": "info", "format": "simple", "output": "console"}}' > "$test_config"

    init_logging "$test_config"

    # 生成性能日志
    log_performance "数据库查询" "150" "success"
    log_performance "文件传输" "2500" "warning" "large_file"
    log_performance "API调用" "50" "error" "timeout"

    echo "✅ 性能日志测试完成"
    return 0
}

# 测试8: 错误处理包装器
test_error_wrapper() {
    echo "测试8: 错误处理包装器..."
    local test_config="$TEST_DIR/configs/error.json"
    echo '{"logging": {"level": "info", "format": "simple", "output": "console"}}' > "$test_config"

    init_logging "$test_config"

    # 测试成功的命令
    if log_on_error "echo '成功执行'"; then
        echo "✅ 成功命令包装器工作正常"
    else
        echo "❌ 成功命令包装器异常"
        return 1
    fi

    # 测试失败的命令
    if ! log_on_error "false" "测试失败命令"; then
        echo "✅ 失败命令包装器工作正常"
    else
        echo "❌ 失败命令包装器异常"
        return 1
    fi

    return 0
}

# 测试9: 日志报告生成
test_log_report() {
    echo "测试9: 日志报告生成..."
    local test_log_file="$LOG_DIR/report_test.log"
    local test_config="$TEST_DIR/configs/report.json"

    echo '{
      "logging": {
        "level": "info",
        "format": "structured",
        "output": "file",
        "file_path": "'$test_log_file'"
      }
    }' > "$test_config"

    init_logging "$test_config"

    # 生成一些日志
    log_info "报告测试消息1"
    log_warning "报告测试警告"
    log_error "报告测试错误"

    # 生成报告
    generate_log_report "now" "$LOG_DIR/test_report.json"

    if [[ -f "$LOG_DIR/test_report.json" ]]; then
        echo "✅ 日志报告生成成功"
        echo "报告内容:"
        cat "$LOG_DIR/test_report.json"
    else
        echo "❌ 日志报告生成失败"
        return 1
    fi

    return 0
}

# 运行所有测试
run_tests() {
    echo "开始结构化日志系统测试..."

    setup_test_env
    create_test_config

    local tests=(
        "test_basic_logging"
        "test_json_format"
        "test_file_output"
        "test_log_levels"
        "test_context_logging"
        "test_audit_logging"
        "test_performance_logging"
        "test_error_wrapper"
        "test_log_report"
    )

    local passed=0
    local failed=0

    for test_name in "${tests[@]}"; do
        echo ""
        echo "运行测试: $test_name"
        echo "================================"

        if $test_name; then
            echo "✅ $test_name 通过"
            ((passed++)) || true
        else
            echo "❌ $test_name 失败"
            ((failed++)) || true
        fi
    done

    echo ""
    echo "测试总结:"
    echo "通过: $passed"
    echo "失败: $failed"
    echo "总测试数: $((passed + failed))"

    cleanup

    if [[ $failed -eq 0 ]]; then
        echo "🎉 所有测试通过！"
        return 0
    else
        echo "⚠️  部分测试失败"
        return 1
    fi
}

# 主函数
main() {
    echo "结构化日志系统测试套件"
    echo "========================"

    # 检查依赖
    if ! command -v jq &> /dev/null; then
        echo "⚠️  jq 工具未安装，部分JSON功能测试可能失败"
    fi

    # 运行测试
    run_tests
}

# 参数解析
case "${1:-}" in
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --help, -h    显示帮助信息"
        echo "  --run, -r     运行所有测试（默认）"
        exit 0
        ;;
    --run|-r|"")
        main
        ;;
    *)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --run, -r     运行所有测试"
        echo "  --help, -h    显示帮助信息"
        exit 1
        ;;
esac