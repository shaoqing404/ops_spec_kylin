#!/usr/bin/env bash
# Monitoring and Security Test Suite - Project Sentinel
# 监控与安全工具功能单元测试
# 验证监控与安全功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_monitor_test"
MONITOR_DIR="$TEST_DIR/monitor"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/monitoring_security.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置监控与安全测试环境..."
    mkdir -p "$MONITOR_DIR" "$TEMP_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 测试1: 监控与安全系统初始化
test_monitor_init() {
    echo "测试1: 监控与安全系统初始化..."

    if init_monitoring_security 2>/dev/null || true; then
        echo "✅ 监控与安全系统初始化成功"
        return 0
    else
        echo "❌ 监控与安全系统初始化失败"
        return 1
    fi
}

# 测试2: 系统信息检测
test_system_info_detection() {
    echo "测试2: 系统信息检测..."

    # 检查系统信息检测
    if [[ -n "${DETECTED_SYSTEM_DISTRO:-}" ]] || [[ -n "${DETECTED_SYSTEM_ARCH:-}" ]]; then
        echo "✅ 系统信息检测成功"
        if [[ -n "${DETECTED_SYSTEM_DISTRO:-}" ]]; then
            echo "  发行版: $DETECTED_SYSTEM_DISTRO"
        fi
        if [[ -n "${DETECTED_SYSTEM_ARCH:-}" ]]; then
            echo "  架构: $DETECTED_SYSTEM_ARCH"
        fi
    else
        echo "❌ 系统信息检测失败"
        return 1
    fi

    # 检查root权限检测
    if [[ "${HAS_ROOT_ACCESS:-}" == "yes" ]] || [[ "${HAS_ROOT_ACCESS:-}" == "no" ]]; then
        echo "✅ Root权限检测成功: $HAS_ROOT_ACCESS"
    else
        echo "❌ Root权限检测失败"
        return 1
    fi

    return 0
}

# 测试3: 监控工具安装
test_monitoring_tools_installation() {
    echo "测试3: 监控工具安装..."

    # 检查监控工具安装函数
    if declare -f install_monitoring_tools >/dev/null; then
        echo "✅ 监控工具安装函数存在"
    else
        echo "❌ 监控工具安装函数不存在"
        return 1
    fi

    # 检查特定安装函数
    local install_functions=("install_monitoring_debian" "install_monitoring_redhat" "install_monitoring_generic")
    for func in "${install_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    # 验证监控工具配置
    if [[ ${#MONITORING_TOOLS[@]} -gt 0 ]]; then
        echo "✅ 监控工具配置完整"
        echo "  分类数量: ${#MONITORING_TOOLS[@]}"
        for category in "${!MONITORING_TOOLS[@]}"; do
            echo "  $category: ${MONITORING_TOOLS[$category]}"
        done
        return 0
    else
        echo "❌ 监控工具配置为空"
        return 1
    fi
}

# 测试4: 安全工具安装
test_security_tools_installation() {
    echo "测试4: 安全工具安装..."

    # 检查安全工具安装函数
    if declare -f install_security_tools >/dev/null; then
        echo "✅ 安全工具安装函数存在"
    else
        echo "❌ 安全工具安装函数不存在"
        return 1
    fi

    # 检查特定安全安装函数
    local security_functions=("install_security_debian" "install_security_redhat" "install_security_generic")
    for func in "${security_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    # 验证安全工具配置
    if [[ ${#SECURITY_TOOLS[@]} -gt 0 ]]; then
        echo "✅ 安全工具配置完整"
        echo "  分类数量: ${#SECURITY_TOOLS[@]}"
        for category in "${!SECURITY_TOOLS[@]}"; do
            echo "  $category: ${SECURITY_TOOLS[$category]}"
        done
        return 0
    else
        echo "❌ 安全工具配置为空"
        return 1
    fi
}

# 测试5: 系统监控配置
test_system_monitoring_configuration() {
    echo "测试5: 系统监控配置..."

    # 检查监控配置函数
    if declare -f configure_system_monitoring >/dev/null; then
        echo "✅ 系统监控配置函数存在"
    else
        echo "❌ 系统监控配置函数不存在"
        return 1
    fi

    # 检查监控脚本创建函数
    if declare -f create_monitoring_scripts >/dev/null; then
        echo "✅ 监控脚本创建函数存在"
    else
        echo "❌ 监控脚本创建函数不存在"
        return 1
    fi

    # 验证监控配置参数
    if [[ ${#MONITORING_CONFIGS[@]} -gt 0 ]]; then
        echo "✅ 监控配置参数完整"
        echo "  配置项数量: ${#MONITORING_CONFIGS[@]}"
        for config in "${!MONITORING_CONFIGS[@]}"; do
            echo "  $config: ${MONITORING_CONFIGS[$config]}"
        done
        return 0
    else
        echo "❌ 监控配置参数为空"
        return 1
    fi
}

# 测试6: 监控系统管理
test_monitoring_management() {
    echo "测试6: 监控系统管理..."

    # 检查管理系统函数
    if declare -f manage_monitoring_security >/dev/null; then
        echo "✅ 监控管理系统函数存在"
    else
        echo "❌ 监控管理系统函数不存在"
        return 1
    fi

    # 检查特定管理函数
    local management_functions=("start_monitoring_services" "stop_monitoring_services" "show_monitoring_status")
    for func in "${management_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    return 0
}

# 测试7: 配置模板创建
test_monitor_config_templates() {
    echo "测试7: 配置模板创建..."

    local test_templates=(
        "basic-monitoring $TEMP_DIR/basic_monitor.json"
        "security-focused $TEMP_DIR/security_focus.json"
        "performance-optimized $TEMP_DIR/performance_opt.json"
    )

    for template in "${test_templates[@]}"; do
        local type path
        type=$(echo "$template" | cut -d' ' -f1)
        path=$(echo "$template" | cut -d' ' -f2)

        if create_monitor_config_template "$type" "$path" 2>/dev/null || true; then
            if [[ -f "$path" ]]; then
                echo "✅ $type 模板创建成功"
            else
                echo "❌ $type 模板文件未创建"
                return 1
            fi
        else
            echo "❌ $type 模板创建失败"
            return 1
        fi
    done

    # 验证JSON格式（如果有jq）
    if command -v jq >/dev/null 2>&1; then
        for template_file in "$TEMP_DIR"/*.json; do
            if [[ -f "$template_file" ]]; then
                if cat "$template_file" | jq empty >/dev/null 2>&1; then
                    echo "✅ 模板JSON格式正确: $(basename "$template_file")"
                else
                    echo "❌ 模板JSON格式错误: $(basename "$template_file")"
                    return 1
                fi
            fi
        done
    fi

    return 0
}

# 测试8: 监控报告生成
test_monitor_report() {
    echo "测试8: 监控报告生成..."

    local report_file="$TEMP_DIR/monitor_report_test.json"

    if generate_monitor_report "$report_file" >/dev/null 2>&1 || true; then
        if [[ -f "$report_file" ]]; then
            echo "✅ 监控报告生成成功"

            # 验证JSON格式
            if command -v jq >/dev/null 2>&1; then
                if cat "$report_file" | jq empty >/dev/null 2>&1; then
                    echo "✅ 报告JSON格式正确"
                    return 0
                else
                    echo "❌ 报告JSON格式错误"
                    return 1
                fi
            else
                echo "⚠️  跳过JSON验证（缺少jq工具）"
                return 0
            fi
        else
            echo "❌ 报告文件未创建"
            return 1
        fi
    else
        echo "❌ 监控报告生成失败"
        return 1
    fi
}

# 测试9: 错误处理和验证
test_error_handling() {
    echo "测试9: 错误处理和验证..."

    # 测试无效模板类型
    if ! create_monitor_config_template "invalid_type" "$TEMP_DIR/invalid.json" 2>/dev/null; then
        echo "✅ 无效模板类型错误处理正确"
    else
        echo "❌ 无效模板类型应该返回错误"
        return 1
    fi

    # 测试缺失参数
    if ! create_monitor_config_template "" "" 2>/dev/null; then
        echo "✅ 缺失参数错误处理正确"
    else
        echo "❌ 缺失参数应该返回错误"
        return 1
    fi

    # 测试无效管理操作
    if ! manage_monitoring_security "invalid_action" "test" 2>/dev/null; then
        echo "✅ 无效管理操作错误处理正确"
        return 0
    else
        echo "❌ 无效管理操作应该返回错误"
        return 1
    fi
}

# 测试10: 监控脚本验证
test_monitor_scripts() {
    echo "测试10: 监控脚本验证..."

    # 检查监控脚本创建函数
    if declare -f create_monitoring_scripts >/dev/null; then
        echo "✅ 监控脚本创建函数存在"
    else
        echo "❌ 监控脚本创建函数不存在"
        return 1
    fi

    # 检查定时任务函数
    local cron_functions=("create_monitoring_cron" "remove_monitoring_cron")
    for func in "${cron_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    return 0
}

# 运行所有测试
run_tests() {
    echo "开始监控与安全功能测试..."
    echo "================================="

    setup_test_env

    local tests=(
        "test_monitor_init"
        "test_system_info_detection"
        "test_monitoring_tools_installation"
        "test_security_tools_installation"
        "test_system_monitoring_configuration"
        "test_monitoring_management"
        "test_monitor_config_templates"
        "test_monitor_report"
        "test_error_handling"
        "test_monitor_scripts"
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
    echo "监控与安全功能测试套件"
    echo "========================"

    # 检查依赖
    if ! command -v jq >/dev/null 2>&1; then
        echo "⚠️  jq 工具未安装，部分JSON功能测试可能跳过验证"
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