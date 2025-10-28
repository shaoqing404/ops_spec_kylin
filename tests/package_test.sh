#!/usr/bin/env bash
# Package Manager Test Suite - Project Sentinel
# 包管理器抽象层的单元测试
# 验证跨包管理器功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_pm_test"
PACKAGE_DIR="$TEST_DIR/packages"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/package_manager.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置包管理器测试环境..."
    mkdir -p "$PACKAGE_DIR" "$TEMP_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 创建测试配置文件
create_test_configs() {
    echo "创建测试配置文件..."

    # 创建APT配置模板
    create_package_config_template "apt-config" "$TEMP_DIR/apt_test.json"

    # 创建DNF配置模板
    create_package_config_template "dnf-config" "$TEMP_DIR/dnf_test.json"

    # 创建包列表模板
    create_package_config_template "package-list" "$TEMP_DIR/packages_test.json"

    echo "测试配置文件创建完成"
}

# 测试1: 包管理器检测
test_pm_detection() {
    echo "测试1: 包管理器检测..."

    # 检测当前系统包管理器
    if init_package_manager; then
        echo "✅ 包管理器检测成功"
        echo "检测到的包管理器: $DETECTED_PACKAGE_MANAGER"

        # 验证检测到的包管理器是否在支持列表中
        local supported=false
        for pm in "${SUPPORTED_PACKAGE_MANAGERS[@]}"; do
            if [[ "$DETECTED_PACKAGE_MANAGER" == "$pm" ]]; then
                supported=true
                break
            fi
        done

        if [[ "$supported" == "true" ]]; then
            echo "✅ 检测到的包管理器在支持列表中"
            return 0
        else
            echo "❌ 检测到的包管理器不在支持列表中"
            return 1
        fi
    else
        echo "❌ 包管理器检测失败"
        return 1
    fi
}

# 测试2: 命令映射验证
test_command_mapping() {
    echo "测试2: 命令映射验证..."

    # 测试APT命令映射（如果可用）
    if [[ "$DETECTED_PACKAGE_MANAGER" == "apt" ]]; then
        local install_cmd
        install_cmd=$(get_package_manager_command "install")

        if [[ $? -eq 0 && "$install_cmd" == "${APT_COMMANDS[install]}" ]]; then
            echo "✅ APT安装命令映射正确"
        else
            echo "❌ APT安装命令映射错误"
            return 1
        fi
    fi

    # 测试其他包管理器的基本操作
    local operations=("update" "install" "search")
    for operation in "${operations[@]}"; do
        local cmd
        cmd=$(get_package_manager_command "$operation")

        if [[ $? -eq 0 && -n "$cmd" ]]; then
            echo "✅ $operation 操作命令获取成功: $cmd"
        else
            echo "❌ $operation 操作命令获取失败"
            return 1
        fi
    done

    return 0
}

# 测试3: 包管理器版本获取
test_pm_version() {
    echo "测试3: 包管理器版本获取..."

    local pm_version
    pm_version=$(get_package_manager_version)

    if [[ -n "$pm_version" && "$pm_version" != "unknown" ]]; then
        echo "✅ 包管理器版本获取成功: $pm_version"
        return 0
    else
        echo "❌ 包管理器版本获取失败或未知"
        return 1
    fi
}

# 测试4: 配置模板创建
test_config_templates() {
    echo "测试4: 配置模板创建..."

    # 创建测试配置文件
    local test_configs=(
        "apt-config $TEMP_DIR/apt_config.json"
        "dnf-config $TEMP_DIR/dnf_config.json"
        "package-list $TEMP_DIR/packages_list.json"
    )

    for config in "${test_configs[@]}"; do
        local type path
        type=$(echo "$config" | cut -d' ' -f1)
        path=$(echo "$config" | cut -d' ' -f2)

        if create_package_config_template "$type" "$path"; then
            echo "✅ $type 配置模板创建成功"
        else
            echo "❌ $type 配置模板创建失败"
            return 1
        fi
    done

    # 验证配置文件格式（如果有jq）
    if command -v jq &> /dev/null; then
        for config_file in "$TEMP_DIR"/*.json; do
            if [[ -f "$config_file" ]]; then
                if cat "$config_file" | jq empty &>/dev/null; then
                    echo "✅ 配置文件JSON格式正确: $(basename "$config_file")"
                else
                    echo "❌ 配置文件JSON格式错误: $(basename "$config_file")"
                    return 1
                fi
            fi
        done
    fi

    return 0
}

# 测试5: 配置文件结构验证
test_config_structure() {
    echo "测试5: 配置文件结构验证..."

    # 验证配置文件内容
    if [[ -f "$TEMP_DIR/packages_list.json" ]]; then
        if command -v jq &> /dev/null; then
            # 检查包分类
            local categories
            categories=$(cat "$TEMP_DIR/packages_list.json" | jq -r '.categories[]')

            if [[ -n "$categories" ]]; then
                echo "✅ 配置文件结构正确，找到分类: $categories"
                return 0
            else
                echo "❌ 配置文件中未找到分类信息"
                return 1
            fi
        else
            echo "⚠️  跳过JSON结构验证（缺少jq工具）"
            return 0
        fi
    else
        echo "❌ 测试配置文件不存在"
        return 1
    fi
}

# 测试6: 批量安装模拟
test_batch_install_simulation() {
    echo "测试6: 批量安装模拟..."

    # 检查是否有模拟的批量安装功能
    if declare -f install_package_batch > /dev/null; then
        echo "✅ 批量安装函数存在"

        # 测试配置文件解析
        if [[ -f "$TEMP_DIR/packages_list.json" ]]; then
            echo "✅ 测试配置文件存在"

            # 验证配置文件内容
            if command -v jq &> /dev/null; then
                local essential_packages
                essential_packages=$(cat "$TEMP_DIR/packages_list.json" | jq -r '.packages.essential[]' 2>/dev/null)

                if [[ -n "$essential_packages" ]]; then
                    echo "✅ 配置文件中的包列表解析成功"
                    echo "示例包: $(echo "$essential_packages" | head -1)"
                    return 0
                else
                    echo "❌ 无法从配置文件解析包列表"
                    return 1
                fi
            else
                echo "⚠️  跳过包列表验证（缺少jq工具）"
                return 0
            fi
        else
            echo "❌ 批量安装测试配置文件不存在"
            return 1
        fi
    else
        echo "❌ 批量安装函数不存在"
        return 1
    fi
}

# 测试7: 包管理报告生成
test_package_report() {
    echo "测试7: 包管理报告生成..."

    local report_file="$TEMP_DIR/package_report_test.json"

    if generate_package_report "$report_file"; then
        echo "✅ 包管理报告生成成功"

        # 验证报告文件
        if [[ -f "$report_file" ]]; then
            echo "✅ 报告文件创建成功"

            # 验证JSON格式（如果有jq）
            if command -v jq &> /dev/null; then
                if cat "$report_file" | jq empty &>/dev/null; then
                    echo "✅ 报告JSON格式正确"
                    echo "报告内容预览:"
                    cat "$report_file" | jq '.report.package_manager, .report.system_status'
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
        echo "❌ 包管理报告生成失败"
        return 1
    fi
}

# 测试8: 错误处理和验证
test_error_handling() {
    echo "测试8: 错误处理和验证..."

    # 测试无效包管理器
    local invalid_pm="invalid_pm"
    local invalid_cmd
    invalid_cmd=$(get_package_manager_command "install" "$invalid_pm")

    if [[ $? -ne 0 ]]; then
        echo "✅ 无效包管理器错误处理正确"
    else
        echo "❌ 无效包管理器应该返回错误"
        return 1
    fi

    # 测试无效操作
    local invalid_op
    invalid_op=$(get_package_manager_command "invalid_operation")

    if [[ $? -ne 0 ]]; then
        echo "✅ 无效操作错误处理正确"
    else
        echo "❌ 无效操作应该返回错误"
        return 1
    fi

    # 测试版本获取（没有检测包管理器的情况下）
    local original_pm="$DETECTED_PACKAGE_MANAGER"
    DETECTED_PACKAGE_MANAGER=""
    local unknown_version
    unknown_version=$(get_package_manager_version)

    # 恢复原始值
    DETECTED_PACKAGE_MANAGER="$original_pm"

    if [[ "$unknown_version" == "unknown" ]]; then
        echo "✅ 未知包管理器版本处理正确"
        return 0
    else
        echo "❌ 未知包管理器应该返回'unknown'"
        return 1
    fi
}

# 测试9: 跨包管理器兼容性
test_cross_platform_compatibility() {
    echo "测试9: 跨包管理器兼容性..."

    # 模拟不同包管理器的命令映射
    local test_package_managers=("apt" "dnf" "yum" "zypper")
    local test_operation="install"

    for pm in "${test_package_managers[@]}"; do
        local cmd
        cmd=$(get_package_manager_command "$test_operation" "$pm")

        if [[ $? -eq 0 && -n "$cmd" ]]; then
            echo "✅ $pm 包管理器命令映射正确: $cmd"
        else
            echo "❌ $pm 包管理器命令映射错误"
            return 1
        fi
    done

    # 测试操作的可用性
    local test_operations=("update" "remove" "search")
    for operation in "${test_operations[@]}"; do
        local apt_cmd
        apt_cmd=$(get_package_manager_command "$operation" "apt")

        local dnf_cmd
        dnf_cmd=$(get_package_manager_command "$operation" "dnf")

        if [[ -n "$apt_cmd" && -n "$dnf_cmd" ]]; then
            echo "✅ $operation 操作在不同包管理器中都可用"
        else
            echo "❌ $operation 操作在某些包管理器中不可用"
            return 1
        fi
    done

    return 0
}

# 运行所有测试
run_tests() {
    echo "开始包管理器抽象层测试..."

    setup_test_env
    create_test_configs

    local tests=(
        "test_pm_detection"
        "test_command_mapping"
        "test_pm_version"
        "test_config_templates"
        "test_config_structure"
        "test_batch_install_simulation"
        "test_package_report"
        "test_error_handling"
        "test_cross_platform_compatibility"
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
    echo "包管理器抽象层测试套件"
    echo "============================"

    # 检查依赖
    if ! command -v jq &> /dev/null; then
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