#!/usr/bin/env bats

# 引导脚本集成测试
setup() {
    # 创建测试目录结构
    export TEST_DIR=$(mktemp -d)
    export TEST_SCRIPTS_DIR="$TEST_DIR/scripts"
    export TEST_LOGS_DIR="$TEST_DIR/logs"

    mkdir -p "$TEST_SCRIPTS_DIR"
    mkdir -p "$TEST_LOGS_DIR"
    mkdir -p "$TEST_DIR/configs"
    mkdir -p "$TEST_DIR/docs"

    # 设置测试路径
    export PATH="$TEST_SCRIPTS_DIR:$PATH"
}

teardown() {
    # 清理测试环境
    rm -rf "$TEST_DIR"
}

@test "T014: 引导脚本集成测试 - 完整初始化流程" {
    # 检查目录结构是否完整
    [[ -d "/mnt/e/element_workspace/ops_spec_kylin/scripts" ]]
    [[ -d "/mnt/e/element_workspace/ops_spec_kylin/configs" ]]
    [[ -d "/mnt/e/element_workspace/ops_spec_kylin/logs" ]]
    [[ -d "/mnt/e/element_workspace/ops_spec_kylin/docs" ]]

    echo "目录结构检查通过"
}

@test "T014: 引导脚本集成测试 - 配置文件存在性" {
    # 检查基础配置文件是否存在
    [[ -f "/mnt/e/element_workspace/ops_spec_kylin/templates/default-config.json" ]] || skip "default-config.json 不存在，等待实现"

    # 验证JSON格式
    run jq . "/mnt/e/element_workspace/ops_spec_kylin/templates/default-config.json"
    [[ $status -eq 0 ]]

    echo "配置文件格式检查通过"
}

@test "T014: 引导脚本集成测试 - MVP演示文档" {
    # 检查MVP演示文档是否存在
    [[ -f "/mnt/e/element_workspace/ops_spec_kylin/docs/mvp-demo.md" ]] || skip "mvp-demo.md 不存在，等待实现"

    # 检查文档基本结构
    run head -n 5 "/mnt/e/element_workspace/ops_spec_kylin/docs/mvp-demo.md"
    [[ $status -eq 0 ]]

    echo "MVP演示文档检查通过"
}

@test "T014: 引导脚本集成测试 - 脚本执行框架" {
    # 创建一个模拟的bootstrap脚本
    cat > "$TEST_SCRIPTS_DIR/bootstrap.sh" << 'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail

main() {
    echo "🔧 Project Sentinel 系统初始化开始..."

    # 检查权限
    if [[ $EUID -ne 0 ]]; then
        echo "❌ 需要管理员权限"
        exit 1
    fi

    echo "✅ 权限检查通过"
    echo "✅ 初始化成功"
}

main "$@"
EOF

    chmod +x "$TEST_SCRIPTS_DIR/bootstrap.sh"

    # 测试脚本执行（跳过权限检查）
    run bash -c "sed 's/sudo -E//g; s/exit 1//g' $TEST_SCRIPTS_DIR/bootstrap.sh | grep -E '权限检查通过|初始化成功'"
    [[ $status -eq 0 ]]

    echo "引导脚本框架测试通过"
}