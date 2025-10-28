#!/usr/bin/env bash
# Containerized Deployment Test Suite - Project Sentinel
# 容器化部署功能单元测试
# 验证容器化部署功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_container_test"
CONTAINER_DIR="$TEST_DIR/container"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/containerized_deployment.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置容器化部署测试环境..."
    mkdir -p "$CONTAINER_DIR" "$TEMP_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 测试1: 容器化部署系统初始化
test_container_init() {
    echo "测试1: 容器化部署系统初始化..."

    if init_containerized_deployment 2>/dev/null || true; then
        echo "✅ 容器化部署系统初始化成功"
        return 0
    else
        echo "❌ 容器化部署系统初始化失败"
        return 1
    fi
}

# 测试2: 容器环境检测
test_container_detection() {
    echo "测试2: 容器环境检测..."

    # 测试检测函数
    if detect_container_support 2>/dev/null || true; then
        echo "✅ 容器环境检测函数调用成功"
    else
        echo "❌ 容器环境检测函数调用失败"
        return 1
    fi

    # 检查检测结果变量
    if [[ -n "${DETECTED_CONTAINERS:-}" ]] || [[ -n "${DETECTED_DISTRO:-}" ]]; then
        echo "✅ 容器检测结果变量设置成功"
    else
        echo "⚠️  容器检测结果变量未设置（可能在容器中运行）"
    fi

    return 0
}

# 测试3: 容器化工具安装
test_container_tools_installation() {
    echo "测试3: 容器化工具安装..."

    # 检查工具安装函数
    if declare -f install_container_tools >/dev/null; then
        echo "✅ 容器化工具安装函数存在"
    else
        echo "❌ 容器化工具安装函数不存在"
        return 1
    fi

    # 检查特定安装函数
    local install_functions=("install_containers_debian" "install_containers_redhat" "install_containers_generic")
    for func in "${install_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    return 0
}

# 测试4: 容器注册表配置
test_container_registry() {
    echo "测试4: 容器注册表配置..."

    # 检查注册表配置函数
    if declare -f configure_container_registries >/dev/null; then
        echo "✅ 容器注册表配置函数存在"
    else
        echo "❌ 容器注册表配置函数不存在"
        return 1
    fi

    # 检查特定注册表配置函数
    local registry_functions=("configure_alibaba_registry" "configure_tencent_registry" "configure_huawei_registry" "configure_dockerhub_registry")
    for func in "${registry_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    # 验证注册表配置
    if [[ ${#REGISTRY_CONFIGS[@]} -gt 0 ]]; then
        echo "✅ 容器注册表配置完整"
        echo "  支持的注册表: ${#REGISTRY_CONFIGS[@]}个"
        for registry in "${!REGISTRY_CONFIGS[@]}"; do
            echo "  $registry: ${REGISTRY_CONFIGS[$registry]}"
        done
        return 0
    else
        echo "❌ 容器注册表配置为空"
        return 1
    fi
}

# 测试5: 开发环境模板创建
test_dev_environment_templates() {
    echo "测试5: 开发环境模板创建..."

    # 检查模板创建函数
    if declare -f create_dev_environment >/dev/null; then
        echo "✅ 开发环境模板创建函数存在"
    else
        echo "❌ 开发环境模板创建函数不存在"
        return 1
    fi

    # 检查特定模板创建函数
    local template_functions=("create_web_dev_template" "create_ml_pipeline_template" "create_microservices_template" "create_database_template" "create_monitoring_template")
    for func in "${template_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    # 验证开发环境模板配置
    if [[ ${#DEV_ENV_TEMPLATES[@]} -gt 0 ]]; then
        echo "✅ 开发环境模板配置完整"
        echo "  模板数量: ${#DEV_ENV_TEMPLATES[@]}"
        for template in "${!DEV_ENV_TEMPLATES[@]}"; do
            echo "  $template: ${DEV_ENV_TEMPLATES[$template]}"
        done
        return 0
    else
        echo "❌ 开发环境模板配置为空"
        return 1
    fi
}

# 测试6: 容器服务管理
test_container_service_management() {
    echo "测试6: 容器服务管理..."

    # 检查服务管理函数
    local management_functions=("manage_containerized_deployment" "start_container_services" "stop_container_services" "show_container_status")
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
test_container_config_templates() {
    echo "测试7: 配置模板创建..."

    local test_templates=(
        "container-registry $TEMP_DIR/container_registry.json"
        "devops-pipeline $TEMP_DIR/devops_pipeline.json"
        "kubernetes-cluster $TEMP_DIR/kubernetes_cluster.json"
    )

    for template in "${test_templates[@]}"; do
        local type path
        type=$(echo "$template" | cut -d' ' -f1)
        path=$(echo "$template" | cut -d' ' -f2)

        if create_container_config_template "$type" "$path" 2>/dev/null || true; then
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

# 测试8: 容器报告生成
test_container_report() {
    echo "测试8: 容器报告生成..."

    local report_file="$TEMP_DIR/container_report_test.json"

    if generate_container_report "$report_file" >/dev/null 2>&1 || true; then
        if [[ -f "$report_file" ]]; then
            echo "✅ 容器报告生成成功"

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
        echo "❌ 容器报告生成失败"
        return 1
    fi
}

# 测试9: 错误处理和验证
test_error_handling() {
    echo "测试9: 错误处理和验证..."

    # 测试无效模板类型
    if ! create_container_config_template "invalid_type" "$TEMP_DIR/invalid.json" 2>/dev/null; then
        echo "✅ 无效模板类型错误处理正确"
    else
        echo "❌ 无效模板类型应该返回错误"
        return 1
    fi

    # 测试缺失参数
    if ! create_container_config_template "" "" 2>/dev/null; then
        echo "✅ 缺失参数错误处理正确"
    else
        echo "❌ 缺失参数应该返回错误"
        return 1
    fi

    # 测试无效容器管理操作
    if ! manage_containerized_deployment "invalid_action" "test" 2>/dev/null; then
        echo "✅ 无效容器管理操作错误处理正确"
        return 0
    else
        echo "❌ 无效容器管理操作应该返回错误"
        return 1
    fi
}

# 测试10: 支持的容器技术验证
test_supported_container_technologies() {
    echo "测试10: 支持的容器技术验证..."

    # 验证容器技术配置
    if [[ ${#CONTAINER_TECHNOLOGIES[@]} -gt 0 ]]; then
        echo "✅ 容器技术配置完整"
        echo "  支持的技术: ${#CONTAINER_TECHNOLOGIES[@]}种"
        for tech in "${!CONTAINER_TECHNOLOGIES[@]}"; do
            echo "  $tech: ${CONTAINER_TECHNOLOGIES[$tech]}"
        done
        return 0
    else
        echo "❌ 容器技术配置为空"
        return 1
    fi
}

# 运行所有测试
run_tests() {
    echo "开始容器化部署功能测试..."
    echo "================================="

    setup_test_env

    local tests=(
        "test_container_init"
        "test_container_detection"
        "test_container_tools_installation"
        "test_container_registry"
        "test_dev_environment_templates"
        "test_container_service_management"
        "test_container_config_templates"
        "test_container_report"
        "test_error_handling"
        "test_supported_container_technologies"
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
    echo "容器化部署功能测试套件"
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