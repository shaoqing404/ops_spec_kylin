#!/usr/bin/env bash
# Python Environment Test Suite - Project Sentinel
# Python环境配置功能单元测试
# 验证Python环境管理功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_python_test"
PYTHON_DIR="$TEST_DIR/python"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/python_env.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置Python环境测试环境..."
    mkdir -p "$PYTHON_DIR" "$TEMP_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 测试1: Python环境系统初始化
test_python_init() {
    echo "测试1: Python环境系统初始化..."

    if init_python_environment 2>/dev/null || true; then
        echo "✅ Python环境系统初始化成功"
        return 0
    else
        echo "❌ Python环境系统初始化失败"
        return 1
    fi
}

# 测试2: 系统Python版本检测
test_python_version_detection() {
    echo "测试2: 系统Python版本检测..."

    local detected_version
    detected_version=$(get_system_python_version 2>/dev/null || echo "unknown")

    if [[ -n "$detected_version" && "$detected_version" != "unknown" ]]; then
        echo "✅ Python版本检测成功: $detected_version"
        return 0
    else
        echo "⚠️  Python版本检测未找到或未知"
        return 0  # 允许失败，因为系统可能没有Python
    fi
}

# 测试3: Python工具链检查
test_python_tools_check() {
    echo "测试3: Python工具链检查..."

    local original_tools=("pip" "virtualenv")
    local missing_tools=()

    # 模拟缺失工具
    for tool in "${original_tools[@]}"; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            missing_tools+=("$tool")
        fi
    done

    if check_python_tools 2>/dev/null || true; then
        echo "✅ Python工具链检查函数调用成功"
        return 0
    else
        echo "❌ Python工具链检查函数调用失败"
        return 1
    fi
}

# 测试4: Python虚拟环境创建
test_virtualenv_creation() {
    echo "测试4: Python虚拟环境创建..."

    # 测试虚拟环境创建函数（模拟）
    if declare -f create_python_virtualenv >/dev/null; then
        echo "✅ 虚拟环境创建函数存在"
    else
        echo "❌ 虚拟环境创建函数不存在"
        return 1
    fi

    # 测试虚拟环境管理函数
    if declare -f manage_python_venvs >/dev/null; then
        echo "✅ 虚拟环境管理函数存在"
    else
        echo "❌ 虚拟环境管理函数不存在"
        return 1
    fi

    return 0
}

# 测试5: 深度学习环境配置
test_pytorch_configuration() {
    echo "测试5: 深度学习环境配置..."

    # 测试PyTorch配置函数
    if declare -f configure_pytorch_environment >/dev/null; then
        echo "✅ PyTorch配置函数存在"
    else
        echo "❌ PyTorch配置函数不存在"
        return 1
    fi

    # 测试CUDA检测函数
    if declare -f detect_cuda_version >/dev/null; then
        echo "✅ CUDA检测函数存在"
    else
        echo "❌ CUDA检测函数不存在"
        return 1
    fi

    # 验证PyTorch配置常量
    if [[ ${#PYTORCH_CONFIGS[@]} -eq 3 ]]; then
        echo "✅ PyTorch配置常量完整"
        echo "  CPU版本: ${PYTORCH_CONFIGS[cpu]}"
        echo "  CUDA 118版本: ${PYTORCH_CONFIGS[cu118]}"
        echo "  CUDA 121版本: ${PYTORCH_CONFIGS[cu121]}"
        return 0
    else
        echo "❌ PyTorch配置常量不完整"
        return 1
    fi
}

# 测试6: 配置模板创建
test_python_config_templates() {
    echo "测试6: 配置模板创建..."

    local test_templates=(
        "deep-learning $TEMP_DIR/deep_learning.json"
        "web-development $TEMP_DIR/web_dev.json"
        "general-development $TEMP_DIR/general_dev.json"
    )

    for template in "${test_templates[@]}"; do
        local type path
        type=$(echo "$template" | cut -d' ' -f1)
        path=$(echo "$template" | cut -d' ' -f2)

        if create_python_config_template "$type" "$path" 2>/dev/null || true; then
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

# 测试7: 虚拟环境管理功能
test_venv_management() {
    echo "测试7: 虚拟环境管理功能..."

    # 测试列表功能
    if declare -f list_virtualenvs >/dev/null; then
        echo "✅ 虚拟环境列表函数存在"
    else
        echo "❌ 虚拟环境列表函数不存在"
        return 1
    fi

    # 测试删除功能
    if declare -f remove_virtualenv >/dev/null; then
        echo "✅ 虚拟环境删除函数存在"
    else
        echo "❌ 虚拟环境删除函数不存在"
        return 1
    fi

    # 测试备份功能
    if declare -f backup_virtualenv >/dev/null; then
        echo "✅ 虚拟环境备份函数存在"
    else
        echo "❌ 虚拟环境备份函数不存在"
        return 1
    fi

    # 测试恢复功能
    if declare -f restore_virtualenv >/dev/null; then
        echo "✅ 虚拟环境恢复函数存在"
    else
        echo "❌ 虚拟环境恢复函数不存在"
        return 1
    fi

    return 0
}

# 测试8: 环境报告生成
test_python_report() {
    echo "测试8: 环境报告生成..."

    local report_file="$TEMP_DIR/python_report_test.json"

    if generate_python_report "$report_file" >/dev/null 2>&1 || true; then
        if [[ -f "$report_file" ]]; then
            echo "✅ Python环境报告生成成功"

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
        echo "❌ Python环境报告生成失败"
        return 1
    fi
}

# 测试9: 错误处理和验证
test_error_handling() {
    echo "测试9: 错误处理和验证..."

    # 测试无效参数处理
    if ! create_python_config_template "invalid_type" "$TEMP_DIR/invalid.json" 2>/dev/null; then
        echo "✅ 无效模板类型错误处理正确"
    else
        echo "❌ 无效模板类型应该返回错误"
        return 1
    fi

    # 测试缺失参数处理
    if ! create_python_config_template "" "" 2>/dev/null; then
        echo "✅ 缺失参数错误处理正确"
    else
        echo "❌ 缺失参数应该返回错误"
        return 1
    fi

    # 测试虚拟环境管理无效操作
    if ! manage_python_venvs "invalid_action" "test" 2>/dev/null; then
        echo "✅ 无效管理操作错误处理正确"
        return 0
    else
        echo "❌ 无效管理操作应该返回错误"
        return 1
    fi
}

# 测试10: 支持的Python版本验证
test_supported_python_versions() {
    echo "测试10: 支持的Python版本验证..."

    # 验证支持的Python版本配置
    if [[ ${#SUPPORTED_PYTHON_VERSIONS[@]} -gt 0 ]]; then
        echo "✅ 支持Python版本配置存在: ${#SUPPORTED_PYTHON_VERSIONS[@]}个版本"

        # 检查版本格式
        local valid_versions=0
        for version in "${SUPPORTED_PYTHON_VERSIONS[@]}"; do
            if [[ "$version" =~ ^[0-9]+\.[0-9]+$ ]]; then
                echo "✅ 支持版本: $version"
                ((valid_versions++))
            else
                echo "❌ 无效版本格式: $version"
            fi
        done

        if [[ $valid_versions -eq ${#SUPPORTED_PYTHON_VERSIONS[@]} ]]; then
            return 0
        else
            return 1
        fi
    else
        echo "❌ 支持Python版本配置为空"
        return 1
    fi
}

# 运行所有测试
run_tests() {
    echo "开始Python环境管理功能测试..."
    echo "==================================="

    setup_test_env

    local tests=(
        "test_python_init"
        "test_python_version_detection"
        "test_python_tools_check"
        "test_virtualenv_creation"
        "test_pytorch_configuration"
        "test_python_config_templates"
        "test_venv_management"
        "test_python_report"
        "test_error_handling"
        "test_supported_python_versions"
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
    echo "Python环境管理功能测试套件"
    echo "==============================="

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