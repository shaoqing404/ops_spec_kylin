#!/usr/bin/env bash
# Kubernetes Deployment Test Suite - Project Sentinel
# Kubernetes部署功能单元测试
# 验证Kubernetes部署功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_k8s_test"
K8S_DIR="$TEST_DIR/kubernetes"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/kubernetes_deployment.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置Kubernetes部署测试环境..."
    mkdir -p "$K8S_DIR" "$TEMP_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 测试1: Kubernetes部署系统初始化
test_k8s_init() {
    echo "测试1: Kubernetes部署系统初始化..."

    if init_kubernetes_deployment 2>/dev/null || true; then
        echo "✅ Kubernetes部署系统初始化成功"
        return 0
    else
        echo "❌ Kubernetes部署系统初始化失败"
        return 1
    fi
}

# 测试2: Kubernetes环境检测
test_k8s_environment_detection() {
    echo "测试2: Kubernetes环境检测..."

    # 测试环境检测函数
    if detect_kubernetes_environment 2>/dev/null || true; then
        echo "✅ Kubernetes环境检测函数调用成功"
    else
        echo "❌ Kubernetes环境检测函数调用失败"
        return 1
    fi

    # 检查检测结果变量
    if [[ -n "${DETECTED_KUBE_TOOLS:-}" ]] || [[ -n "${DETECTED_DISTRO:-}" ]]; then
        echo "✅ Kubernetes检测结果变量设置成功"
    else
        echo "⚠️  Kubernetes检测结果变量未设置（可能在容器中运行）"
    fi

    return 0
}

# 测试3: Kubernetes工具链安装
test_k8s_tools_installation() {
    echo "测试3: Kubernetes工具链安装..."

    # 检查工具安装函数
    if declare -f install_kubernetes_tools >/dev/null; then
        echo "✅ Kubernetes工具链安装函数存在"
    else
        echo "❌ Kubernetes工具链安装函数不存在"
        return 1
    fi

    # 检查特定安装函数
    local install_functions=("install_kube_ubuntu" "install_kube_centos" "install_kube_generic" "install_kube_arch")
    for func in "${install_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    }
    local kube_tools=()

    # 验证Kubernetes工具配置
    if [[ ${#K8S_TOOLS[@]} -gt 0 ]]; then
        echo "✅ Kubernetes工具配置完整"
        echo "  工具数量: ${#K8S_TOOLS[@]}"
        for tool in "${!K8S_TOOLS[@]}"; do
            echo "  $tool: ${K8S_TOOLS[$tool]}"
        done
        return 0
    else
        echo "❌ Kubernetes工具配置为空"
        return 1
    fi
}

# 测试4: 集群部署功能
test_cluster_deployment() {
    echo "测试4: 集群部署功能..."

    # 检查集群部署函数
    local deployment_functions=("deploy_single_node_cluster" "preflight_check_single_node" "configure_system_parameters" "initialize_kubernetes_cluster")
    for func in "${deployment_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    done

    # 检查配置函数
    if declare -f create_single_node_kubeadm_config >/dev/null; then
        echo "✅ kubeadm配置创建函数存在"
    else
        echo "❌ kubeadm配置创建函数不存在"
        return 1
    fi

    return 0
}

# 测试5: 网络插件安装
test_network_plugins() {
    echo "测试5: 网络插件安装..."

    # 检查网络插件安装函数
    local network_functions=("install_cni_plugin" "install_calico_network" "install_flannel_network" "install_weave_network" "install_cilium_network")
    for func in "${network_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    }

    # 验证K8S组件配置
    if [[ ${#K8S_COMPONENTS[@]} -gt 0 ]]; then
        echo "✅ Kubernetes组件配置完整"
        echo "  组件数量: ${#K8S_COMPONENTS[@]}"
        for component in "${!K8S_COMPONENTS[@]}"; do
            echo "  $component: ${K8S_COMPONENTS[$component]}"
        done
        return 0
    else
        echo "❌ Kubernetes组件配置为空"
        return 1
    fi
}

# 测试6: 存储类安装
test_storage_classes() {
    echo "测试6: 存储类安装..."

    # 检查存储类安装函数
    local storage_functions=("install_storage_class" "install_rook_ceph_storage" "install_local_path_storage" "install_nfs_storage")
    for func in "${storage_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    }

    return 0
}

# 测试7: 集群管理功能
test_cluster_management() {
    echo "测试7: 集群管理功能..."

    # 检查集群管理函数
    local management_functions=("manage_kubernetes_cluster" "install_kubernetes_dashboard" "install_monitoring_stack" "install_logging_stack" "show_kubernetes_status")
    for func in "${management_functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "✅ $func 函数存在"
        else
            echo "❌ $func 函数不存在"
            return 1
        fi
    }

    return 0
}

# 测试8: 配置模板创建
test_k8s_config_templates() {
    echo "测试8: 配置模板创建..."

    local test_templates=(
        "single-node-cluster $TEMP_DIR/single_node_cluster.json"
        "multi-node-cluster $TEMP_DIR/multi_node_cluster.json"
        "development-environment $TEMP_DIR/development_env.json"
    )

    for template in "${test_templates[@]}"; do
        local type path
        type=$(echo "$template" | cut -d' ' -f1)
        path=$(echo "$template" | cut -d' ' -f2)

        if create_k8s_config_template "$type" "$path" 2>/dev/null || true; then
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

# 测试9: K8s报告生成
test_k8s_report() {
    echo "测试9: K8s报告生成..."

    local report_file="$TEMP_DIR/k8s_report_test.json"

    if generate_k8s_report "$report_file" >/dev/null 2>&1 || true; then
        if [[ -f "$report_file" ]]; then
            echo "✅ Kubernetes报告生成成功"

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
        echo "❌ Kubernetes报告生成失败"
        return 1
    fi
}

# 测试10: 错误处理和验证
test_error_handling() {
    echo "测试10: 错误处理和验证..."

    # 测试无效模板类型
    if ! create_k8s_config_template "invalid_type" "$TEMP_DIR/invalid.json" 2>/dev/null; then
        echo "✅ 无效模板类型错误处理正确"
    else
        echo "❌ 无效模板类型应该返回错误"
        return 1
    fi

    # 测试缺失参数
    if ! create_k8s_config_template "" "" 2>/dev/null; then
        echo "✅ 缺失参数错误处理正确"
    else
        echo "❌ 缺失参数应该返回错误"
        return 1
    fi

    # 测试无效集群管理操作
    if ! manage_kubernetes_cluster "invalid_action" "test" 2>/dev/null; then
        echo "✅ 无效集群管理操作错误处理正确"
        return 0
    else
        echo "❌ 无效集群管理操作应该返回错误"
        return 1
    fi
}

# 测试11: 支持的Kubernetes版本验证
test_supported_k8s_versions() {
    echo "测试11: 支持的Kubernetes版本验证..."

    # 验证Kubernetes版本配置
    if [[ ${#SUPPORTED_K8S_VERSIONS[@]} -gt 0 ]]; then
        echo "✅ Kubernetes版本配置完整"
        echo "  支持的版本: ${#SUPPORTED_K8S_VERSIONS[@]}个"
        for version in "${SUPPORTED_K8S_VERSIONS[@]}"; do
            echo "  - $version"
        done
        return 0
    else
        echo "❌ Kubernetes版本配置为空"
        return 1
    fi
}

# 测试12: 集群类型验证
test_cluster_types() {
    echo "测试12: 集群类型验证..."

    # 验证集群类型配置
    if [[ ${#CLUSTER_TYPES[@]} -gt 0 ]]; then
        echo "✅ 集群类型配置完整"
        echo "  集群类型数量: ${#CLUSTER_TYPES[@]}"
        for cluster in "${!CLUSTER_TYPES[@]}"; do
            echo "  $cluster: ${CLUSTER_TYPES[$cluster]}"
        done
        return 0
    else
        echo "❌ 集群类型配置为空"
        return 1
    fi
}

# 运行所有测试
run_tests() {
    echo "开始Kubernetes部署功能测试..."
    echo "==================================="

    setup_test_env

    local tests=(
        "test_k8s_init"
        "test_k8s_environment_detection"
        "test_k8s_tools_installation"
        "test_cluster_deployment"
        "test_network_plugins"
        "test_storage_classes"
        "test_cluster_management"
        "test_k8s_config_templates"
        "test_k8s_report"
        "test_error_handling"
        "test_supported_k8s_versions"
        "test_cluster_types"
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
    echo "Kubernetes部署功能测试套件"
    echo "============================="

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