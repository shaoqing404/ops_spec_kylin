#!/usr/bin/env bash
# JSON Configuration Manager Test Suite - Project Sentinel
# JSON配置管理器的单元测试
# 提供配置文件操作的完整测试覆盖

set -Eeuo pipefail

# 临时测试目录
TEST_DIR="/tmp/ops_spec_kylin_test"
CONFIG_DIR="$TEST_DIR/configs"
LOG_DIR="$TEST_DIR/logs"

# 导入配置管理器
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/json_config.sh"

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
    mkdir -p "$CONFIG_DIR" "$LOG_DIR"
    echo "测试环境设置完成: $TEST_DIR"
}

# 测试1: 创建配置模板
test_create_template() {
    echo "测试1: 创建配置模板..."
    local template_path="$CONFIG_DIR/mirror.json"

    if create_secure_template "mirror-config" "$template_path"; then
        echo "✅ 模板创建成功"
        if [[ -f "$template_path" ]]; then
            echo "✅ 模板文件存在"
            cat "$template_path" | jq .
        else
            echo "❌ 模板文件未创建"
            return 1
        fi
    else
        echo "❌ 模板创建失败"
        return 1
    fi
}

# 测试2: 验证配置格式
test_validate_config() {
    echo "测试2: 验证配置格式..."
    local config_path="$CONFIG_DIR/mirror.json"

    if validate_config_format "$config_path"; then
        echo "✅ 配置格式验证通过"
    else
        echo "❌ 配置格式验证失败"
        return 1
    fi
}

# 测试3: 读取配置
test_read_config() {
    echo "测试3: 读取配置..."
    local config_path="$CONFIG_DIR/mirror.json"

    local config_content
    config_content=$(read_config "$config_path" 2>/dev/null)

    if [[ $? -eq 0 ]]; then
        echo "✅ 配置读取成功"
        echo "配置内容:"
        echo "$config_content"
    else
        echo "❌ 配置读取失败"
        return 1
    fi
}

# 测试4: 设置和获取配置项
test_set_get_config() {
    echo "测试4: 设置和获取配置项..."
    local config_path="$CONFIG_DIR/test.json"

    # 初始配置
    local initial_config='{"test": {"key": "value1"}}'
    write_config "$config_path" "$initial_config"

    # 获取原始值
    local original_value
    original_value=$(get_config_value "$config_path" ".test.key")
    echo "原始值: $original_value"

    # 设置新值
    if set_config_value "$config_path" ".test.key" "value2"; then
        echo "✅ 配置设置成功"

        # 验证新值
        local new_value
        new_value=$(get_config_value "$config_path" ".test.key")
        echo "新值: $new_value"

        if [[ "$new_value" == "value2" ]]; then
            echo "✅ 配置值更新正确"
        else
            echo "❌ 配置值更新失败"
            return 1
        fi
    else
        echo "❌ 配置设置失败"
        return 1
    fi
}

# 测试5: 删除配置项
test_delete_config() {
    echo "测试5: 删除配置项..."
    local config_path="$CONFIG_DIR/test.json"

    # 添加一个要删除的配置项
    set_config_value "$config_path" ".test.delete_me" "will_be_deleted"

    # 验证配置项存在
    if get_config_value "$config_path" ".test.delete_me" &>/dev/null; then
        echo "✅ 待删除配置项存在"

        # 删除配置项
        if delete_config_value "$config_path" ".test.delete_me"; then
            echo "✅ 配置项删除成功"

            # 验证配置项已被删除
            if ! get_config_value "$config_path" ".test.delete_me" &>/dev/null; then
                echo "✅ 配置项确认已删除"
            else
                echo "❌ 配置项删除失败"
                return 1
            fi
        else
            echo "❌ 配置项删除操作失败"
            return 1
        fi
    else
        echo "❌ 待删除配置项不存在"
        return 1
    fi
}

# 测试6: 配置合并
test_merge_configs() {
    echo "测试6: 配置合并..."
    local base_config="$CONFIG_DIR/base.json"
    local overlay_config="$CONFIG_DIR/overlay.json"
    local output_config="$CONFIG_DIR/merged.json"

    # 创建基础配置
    write_config "$base_config" '{"base": {"key1": "value1"}, "common": {"shared": "base_value"}}'

    # 创建覆盖配置
    write_config "$overlay_config" '{"overlay": {"key2": "value2"}, "common": {"shared": "overlay_value"}}'

    # 执行合并
    if merge_configs "$base_config" "$overlay_config" "$output_config"; then
        echo "✅ 配置合并成功"

        echo "基础配置:"
        cat "$base_config" | jq .

        echo "覆盖配置:"
        cat "$overlay_config" | jq .

        echo "合并结果:"
        cat "$output_config" | jq .
    else
        echo "❌ 配置合并失败"
        return 1
    fi
}

# 运行所有测试
run_tests() {
    echo "开始JSON配置管理器测试..."

    setup_test_env

    local tests=(
        "test_create_template"
        "test_validate_config"
        "test_read_config"
        "test_set_get_config"
        "test_delete_config"
        "test_merge_configs"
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
    echo "JSON配置管理器测试套件"
    echo "========================"

    # 检查依赖
    check_jq_available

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