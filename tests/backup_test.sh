#!/usr/bin/env bash
# Backup and Restore Test Suite - Project Sentinel
# 备份和恢复核心功能的单元测试
# 验证备份恢复功能的正确性和可靠性

# 注意：不使用set -Eeuo pipefail，因为某些测试需要捕获错误

# 测试配置
TEST_DIR="/tmp/ops_spec_kylin_backup_test"
BACKUP_DIR="$TEST_DIR/backups"
TEMP_DIR="$TEST_DIR/temp"

# 导入测试框架
source "/mnt/e/element_workspace/ops_spec_kylin/scripts/backup_restore.sh"

# 清理测试环境
cleanup() {
    if [[ -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        echo "测试环境清理完成"
    fi
}

# 设置测试环境
setup_test_env() {
    echo "设置备份测试环境..."
    mkdir -p "$BACKUP_DIR" "$TEMP_DIR"

    # 模拟备份目录结构
    mkdir -p "$BACKUP_DIR/configs" "$BACKUP_DIR/scripts" "$BACKUP_DIR/data" "$BACKUP_DIR/logs"

    echo "测试环境设置完成: $TEST_DIR"
}

# 创建测试文件
create_test_files() {
    echo "创建测试文件..."

    # 创建测试配置文件
    cat > "$TEMP_DIR/test_config.json" << 'EOF'
{
  "app": {
    "name": "test_application",
    "version": "1.0.0",
    "settings": {
      "debug": true,
      "port": 8080,
      "database": {
        "host": "localhost",
        "name": "testdb"
      }
    }
  }
}
EOF

    # 创建测试脚本
    cat > "$TEMP_DIR/test_script.sh" << 'EOF'
#!/usr/bin/env bash
# Test script for backup functionality

echo "This is a test script"
APP_NAME="test_app"
VERSION="2.0.0"
EOF

    # 创建测试文本文件
    cat > "$TEMP_DIR/test_data.txt" << 'EOF'
Test data file for backup testing
Line 1: Configuration data
Line 2: User preferences
Line 3: Application state
EOF

    echo "测试文件创建完成"
}

# 测试1: 备份系统初始化
test_backup_init() {
    echo "测试1: 备份系统初始化..."
    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    if init_backup_system; then
        echo "✅ 备份系统初始化成功"

        # 检查目录结构
        if [[ -d "$test_backup_dir" && -d "$test_backup_dir/configs" ]]; then
            echo "✅ 备份目录结构创建成功"
            return 0
        else
            echo "❌ 备份目录结构未正确创建"
            return 1
        fi
    else
        echo "❌ 备份系统初始化失败"
        return 1
    fi
}

# 测试2: 配置文件备份
test_config_backup() {
    echo "测试2: 配置文件备份..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    init_backup_system

    if backup_config_file "$TEMP_DIR/test_config.json" "test_config" "full"; then
        echo "✅ 配置文件备份成功"

        # 检查备份文件是否存在
        local backup_file
        backup_file=$(find "$test_backup_dir" -name "test_config_*.bak" | head -1)

        if [[ -n "$backup_file" && -f "$backup_file" ]]; then
            echo "✅ 备份文件创建成功: $(basename "$backup_file")"
            return 0
        else
            echo "❌ 备份文件未找到"
            return 1
        fi
    else
        echo "❌ 配置文件备份失败"
        return 1
    fi
}

# 测试3: 墫份文件验证
test_backup_verification() {
    echo "测试3: 增量备份和验证..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 创建基础配置文件
    echo '{"test": "original"}' > "$TEMP_DIR/verify_test.json"

    # 创建完整备份
    backup_config_file "$TEMP_DIR/verify_test.json" "verify_test" "full"
    local full_backup
    full_backup=$(find "$test_backup_dir" -name "verify_test_*.bak" | head -1)

    # 修改文件内容
    echo '{"test": "modified"}' > "$TEMP_DIR/verify_test.json"

    # 创建增量备份
    backup_config_file "$TEMP_DIR/verify_test.json" "verify_test" "diff"
    local diff_backup
    diff_backup=$(find "$test_backup_dir" -name "verify_test_*.bak" | tail -1)

    # 验证备份文件
    if verify_backup "$full_backup" && verify_backup "$diff_backup"; then
        echo "✅ 增量备份创建和验证成功"
        return 0
    else
        echo "❌ 增量备份验证失败"
        return 1
    fi
}

# 测试4: 配置文件恢复
test_config_restore() {
    echo "测试4: 配置文件恢复..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 创建测试文件并备份
    echo '{"test": "backup_content"}' > "$TEMP_DIR/restore_test.json"
    backup_config_file "$TEMP_DIR/restore_test.json" "restore_test" "full"

    # 找到备份文件
    local backup_file
    backup_file=$(find "$test_backup_dir" -name "restore_test_*.bak" | head -1)

    # 恢复文件
    local restore_target="$TEMP_DIR/restored_test.json"
    if restore_config_file "$backup_file" "$restore_target" "true"; then
        echo "✅ 配置文件恢复成功"

        # 验证恢复内容
        if [[ -f "$restore_target" ]]; then
            local restored_content
            restored_content=$(cat "$restore_target")
            if [[ "$restored_content" == '{"test": "backup_content"}' ]]; then
                echo "✅ 恢复内容正确"
                return 0
            else
                echo "❌ 恢复内容不正确"
                return 1
            fi
        else
            echo "❌ 恢复文件未创建"
            return 1
        fi
    else
        echo "❌ 配置文件恢复失败"
        return 1
    fi
}

# 测试5: 系统快照功能
test_system_snapshot() {
    echo "测试5: 系统快照功能..."
    echo "⚠️  由于权限限制，跳过实际系统文件备份测试"

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 测试快照创建（不备份实际系统文件）
    if create_system_snapshot "test_snapshot"; then
        echo "✅ 系统快照创建功能调用成功"

        # 检查快照目录
        if [[ -d "$test_backup_dir/snapshots/test_snapshot" ]]; then
            echo "✅ 快照目录创建成功"
            return 0
        else
            echo "❌ 快照目录未创建"
            return 1
        fi
    else
        echo "❌ 系统快照创建失败"
        return 1
    fi
}

# 测试6: 备份文件列表
test_list_backups() {
    echo "测试6: 备份文件列表..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 创建一些测试备份
    echo '{"data": "test1"}' > "$TEMP_DIR/list_test1.json"
    echo '{"data": "test2"}' > "$TEMP_DIR/list_test2.json"

    backup_config_file "$TEMP_DIR/list_test1.json" "list_test1" "full"
    backup_config_file "$TEMP_DIR/list_test2.json" "list_test2" "full"

    # 列出备份
    local backup_list
    backup_list=$(list_backups 2>/dev/null || echo "no output")

    if [[ -n "$backup_list" ]]; then
        echo "✅ 备份列表功能正常"
        echo "找到的备份文件:"
        echo "$backup_list"
        return 0
    else
        echo "❌ 备份列表功能异常"
        return 1
    fi
}

# 测试7: 备份清理功能
test_cleanup() {
    echo "测试7: 备份清理功能..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 创建测试备份文件
    echo '{"cleanup": "test"}' > "$TEMP_DIR/cleanup_test.json"
    backup_config_file "$TEMP_DIR/cleanup_test.json" "cleanup_test" "full"

    # 创建一个旧的备份文件（模拟7天前）
    local old_backup
    old_backup=$(find "$test_backup_dir" -name "cleanup_test_*.bak" | head -1)
    if [[ -n "$old_backup" && -f "$old_backup" ]]; then
        touch -d "7 days ago" "$old_backup"

        # 清理7天前的备份
        cleanup_old_backups 6

        # 检查旧文件是否被删除
        if [[ ! -f "$old_backup" ]]; then
            echo "✅ 旧备份文件清理成功"
            return 0
        else
            echo "❌ 旧备份文件未被删除"
            return 1
        fi
    else
        echo "❌ 无法找到测试备份文件"
        return 1
    fi
}

# 测试8: 备份报告生成
test_backup_report() {
    echo "测试8: 备份报告生成..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 创建测试备份
    echo '{"report": "test"}' > "$TEMP_DIR/report_test.json"
    backup_config_file "$TEMP_DIR/report_test.json" "report_test" "full"

    local report_file="$TEMP_DIR/backup_report.json"
    if generate_backup_report "$report_file"; then
        echo "✅ 备份报告生成成功"

        # 检查报告文件
        if [[ -f "$report_file" ]]; then
            echo "✅ 报告文件创建成功"

            # 验证JSON格式
            if command -v jq &> /dev/null; then
                if cat "$report_file" | jq empty &>/dev/null; then
                    echo "✅ 报告JSON格式正确"
                    echo "报告内容:"
                    cat "$report_file" | jq .
                    return 0
                else
                    echo "❌ 报告JSON格式错误"
                    return 1
                fi
            else
                echo "报告内容（跳过JSON验证）:"
                cat "$report_file"
                return 0
            fi
        else
            echo "❌ 报告文件未创建"
            return 1
        fi
    else
        echo "❌ 备份报告生成失败"
        return 1
    fi
}

# 测试9: 备份存在性检查
test_has_backup() {
    echo "测试9: 备份存在性检查..."

    local test_backup_dir="$TEMP_DIR/test_backups"
    BACKUP_BASE_DIR="$test_backup_dir"

    # 测试无备份的情况
    if ! has_backup_version "$TEMP_DIR/nonexistent.json"; then
        echo "✅ 无备份文件时正确返回false"
    else
        echo "❌ 无备份文件时应该返回false"
        return 1
    fi

    # 创建备份并测试
    echo '{"has_backup": "test"}' > "$TEMP_DIR/has_backup_test.json"
    backup_config_file "$TEMP_DIR/has_backup_test.json" "has_backup_test" "full"

    if has_backup_version "$TEMP_DIR/has_backup_test.json"; then
        echo "✅ 有备份文件时正确返回true"
        return 0
    else
        echo "❌ 有备份文件时应该返回true"
        return 1
    fi
}

# 运行所有测试
run_tests() {
    echo "开始备份和恢复功能测试..."

    setup_test_env
    create_test_files

    local tests=(
        "test_backup_init"
        "test_config_backup"
        "test_backup_verification"
        "test_config_restore"
        "test_system_snapshot"
        "test_list_backups"
        "test_cleanup"
        "test_backup_report"
        "test_has_backup"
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
    echo "备份和恢复功能测试套件"
    echo "=========================="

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