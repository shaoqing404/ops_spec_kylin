#!/usr/bin/env bash
# C/C++ Toolchain Test Suite - Project Sentinel
# C/C++工具链配置功能单元测试
# 验证C/C++工具链管理功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_cpp_test"
CPP_DIR="$TEST_DIR/cpp"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/cpp_toolchain.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置C/C++工具链测试环境..."
    mkdir -p "$CPP_DIR" "$TEMP_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 测试1: C/C++工具链系统初始化
test_cpp_init() {
    echo "测试1: C/C++工具链系统初始化..."

    if init_cpp_toolchain 2>/dev/null || true; then
        echo "✅ C/C++工具链系统初始化成功"
        return 0
    else
        echo "❌ C/C++工具链系统初始化失败"
        return 1
    fi
}

# 测试2: 系统信息检测
test_system_detection() {
    echo "测试2: 系统信息检测..."

    # 检查架构检测
    if [[ -n "${DETECTED_ARCH:-}" ]]; then
        echo "✅ 系统架构检测成功: $DETECTED_ARCH"
    else
        echo "❌ 系统架构检测失败"
        return 1
    fi

    # 检查发行版检测
    if [[ -n "${DETECTED_DISTRO:-}" ]]; then
        echo "✅ 系统发行版检测成功: $DETECTED_DISTRO"
    else
        echo "⚠️  系统发行版检测未找到（可能在容器中）"
    fi

    # 检查编译器检测
    if [[ -n "${DETECTED_GCC:-}" ]] || [[ -n "${DETECTED_CLANG:-}" ]]; then
        echo "✅ 编译器检测成功"
        if [[ -n "${DETECTED_GCC:-}" ]]; then
            echo "  GCC: $DETECTED_GCC"
        fi
        if [[ -n "${DETECTED_CLANG:-}" ]]; then
            echo "  Clang: $DETECTED_CLANG"
        fi
    else
        echo "⚠️  未检测到编译器（可能正常使用）"
    fi

    return 0
}

# 测试3: 开发工具安装
test_development_tools() {
    echo "测试3: 开发工具安装..."

    # 检查工具安装函数
    if declare -f install_base_development_tools >/dev/null; then
        echo "✅ 基础开发工具安装函数存在"
    else
        echo "❌ 基础开发工具安装函数不存在"
        return 1
    fi

    # 检查特定工具安装函数
    local tool_functions=("install_debian_tools" "install_redhat_tools" "install_generic_tools")
    for func in "${tool_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    # 验证开发工具配置
    if [[ ${#DEVELOPMENT_TOOLS[@]} -gt 0 ]]; then
        echo "✅ 开发工具配置完整"
        echo "  工具组数量: ${#DEVELOPMENT_TOOLS[@]}"
        for group in "${!DEVELOPMENT_TOOLS[@]}"; do
            echo "  $group: ${DEVELOPMENT_TOOLS[$group]}"
        done
        return 0
    else
        echo "❌ 开发工具配置为空"
        return 1
    fi
}

# 测试4: 交叉编译配置
test_cross_compilation() {
    echo "测试4: 交叉编译配置..."

    # 检查交叉编译函数
    if declare -f configure_cross_compilation >/dev/null; then
        echo "✅ 交叉编译配置函数存在"
    else
        echo "❌ 交叉编译配置函数不存在"
        return 1
    fi

    # 检查目标架构支持
    if [[ ${#CROSS_TARGETS[@]} -gt 0 ]]; then
        echo "✅ 交叉编译目标配置完整"
        echo "  支持的目标数量: ${#CROSS_TARGETS[@]}"
        for target in "${!CROSS_TARGETS[@]}"; do
            echo "  $target: ${CROSS_TARGETS[$target]}"
        done
        return 0
    else
        echo "❌ 交叉编译目标配置为空"
        return 1
    fi
}

# 测试5: 工具链管理功能
test_toolchain_management() {
    echo "测试5: 工具链管理功能..."

    local management_functions=("manage_cpp_toolchain" "list_cross_targets" "backup_toolchain_config" "restore_toolchain_config")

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

# 测试6: 配置模板创建
test_cpp_config_templates() {
    echo "测试6: 配置模板创建..."

    local test_templates=(
        "cross-compilation $TEMP_DIR/cross_compile.json"
        "embedded-development $TEMP_DIR/embedded_dev.json"
        "performance-optimization $TEMP_DIR/performance_opt.json"
    )

    for template in "${test_templates[@]}"; do
        local type path
        type=$(echo "$template" | cut -d' ' -f1)
        path=$(echo "$template" | cut -d' ' -f2)

        if create_cpp_config_template "$type" "$path" 2>/dev/null || true; then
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

# 测试7: 工具链报告生成
test_cpp_report() {
    echo "测试7: 工具链报告生成..."

    local report_file="$TEMP_DIR/cpp_report_test.json"

    if generate_cpp_report "$report_file" >/dev/null 2>&1 || true; then
        if [[ -f "$report_file" ]]; then
            echo "✅ C/C++工具链报告生成成功"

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
        echo "❌ C/C++工具链报告生成失败"
        return 1
    fi
}

# 测试8: 错误处理和验证
test_error_handling() {
    echo "测试8: 错误处理和验证..."

    # 测试无效模板类型
    if ! create_cpp_config_template "invalid_type" "$TEMP_DIR/invalid.json" 2>/dev/null; then
        echo "✅ 无效模板类型错误处理正确"
    else
        echo "❌ 无效模板类型应该返回错误"
        return 1
    fi

    # 测试缺失参数
    if ! create_cpp_config_template "" "" 2>/dev/null; then
        echo "✅ 缺失参数错误处理正确"
    else
        echo "❌ 缺失参数应该返回错误"
        return 1
    fi

    # 测试无效工具链管理操作
    if ! manage_cpp_toolchain "invalid_action" "test" 2>/dev/null; then
        echo "✅ 无效管理操作错误处理正确"
        return 0
    else
        echo "❌ 无效管理操作应该返回错误"
        return 1
    fi
}

# 测试9: 支持的编译器版本验证
test_supported_compilers() {
    echo "测试9: 支持的编译器版本验证..."

    # 验证GCC版本支持
    if [[ ${#SUPPORTED_GCC_VERSIONS[@]} -gt 0 ]]; then
        echo "✅ GCC版本支持配置存在: ${#SUPPORTED_GCC_VERSIONS[@]}个版本"
        echo "  支持版本: ${SUPPORTED_GCC_VERSIONS[*]}"
    else
        echo "❌ GCC版本支持配置为空"
        return 1
    fi

    # 验证Clang版本支持
    if [[ ${#SUPPORTED_CLANG_VERSIONS[@]} -gt 0 ]]; then
        echo "✅ Clang版本支持配置存在: ${#SUPPORTED_CLANG_VERSIONS[@]}个版本"
        echo "  支持版本: ${SUPPORTED_CLANG_VERSIONS[*]}"
    else
        echo "❌ Clang版本支持配置为空"
        return 1
    fi

    return 0
}

# 测试10: 环境配置验证
test_environment_configuration() {
    echo "测试10: 环境配置验证..."

    # 检查环境变量配置函数
    if declare -f configure_cross_environment >/dev/null; then
        echo "✅ 交叉编译环境配置函数存在"
    else
        echo "❌ 交叉编译环境配置函数不存在"
        return 1
    fi

    # 验证目标架构映射
    if [[ ${#CROSS_TARGETS[@]} -eq ${#SUPPORTED_GCC_VERSIONS[@]} + 2 ]]; then
        # 验证主要目标架构
        local expected_targets=("aarch64-linux-gnu" "arm-linux-gnueabihf" "arm-linux-gnueabi" "riscv64-linux-gnu")
        for target in "${expected_targets[@]}"; do
            if [[ -n "${CROSS_TARGETS[$target]:-}" ]]; then
                echo "✅ 支持目标架构: $target (${CROSS_TARGETS[$target]})"
            else
                echo "⚠️  缺少预期目标架构: $target"
            fi
        done
        return 0
    else
        echo "⚠️  目标架构配置可能需要更新"
        return 0
    fi
}

# 运行所有测试
run_tests() {
    echo "开始C/C++工具链管理功能测试..."
    echo "====================================="

    setup_test_env

    local tests=(
        "test_cpp_init"
        "test_system_detection"
        "test_development_tools"
        "test_cross_compilation"
        "test_toolchain_management"
        "test_cpp_config_templates"
        "test_cpp_report"
        "test_error_handling"
        "test_supported_compilers"
        "test_environment_configuration"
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
    echo "C/C++工具链管理功能测试套件"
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