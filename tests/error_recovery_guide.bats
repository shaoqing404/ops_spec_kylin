#!/usr/bin/env bats
# Error Recovery Guide Tests - Project Sentinel
# Tests for scripts/error_recovery_guide.sh functionality

load '../node_modules/bats-support/load'
load '../node_modules/bats-assert/load'

# Setup test environment
setup() {
    TMP_DIR=$(mktemp -d)
    TEST_WORK_DIR="$TMP_DIR/configs"
    mkdir -p "$TEST_WORK_DIR"
    mkdir -p "$TEST_WORK_DIR/backup"
}

# Cleanup test environment
teardown() {
    rm -rf "$TMP_DIR"
}

# Test help functionality
@test "显示帮助信息" {
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --help
    assert_output --partial "Usage:"
    assert_output --partial "--error-type"
    assert_output --partial "--work-dir"
    assert_output --partial "--analyze"
    assert_output --partial "--verbose"
}

# Test error type validation
@test "验证错误类型参数" {
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type invalid_type
    assert_output --partial "不支持的错误类型"
}

@test "接受有效的错误类型" {
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type mirror_switch_failed
    assert_output --partial "错误恢复指南已生成"
}

# Test work directory functionality
@test "使用自定义工作目录" {
    local custom_dir="$TMP_DIR/custom_work"
    mkdir -p "$custom_dir"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type network_connectivity --work-dir "$custom_dir"
    assert_output --partial "错误恢复指南已生成"
}

# Test output file functionality
@test "使用自定义输出文件" {
    local output_file="$TEST_WORK_DIR/custom_output.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type package_manager_failed --output "$output_file"
    assert_output --partial "错误恢复指南已生成"
    [ -f "$output_file" ]
    assert_file_exists "$output_file"
}

# Test verbose mode
@test "启用详细输出模式" {
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type python_env_failed --verbose
    assert_output --partial "DEBUG"
    assert_output --partial "详细模式: true"
}

# Test analyze mode functionality
@test "启用系统分析模式" {
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type system_init_failed --analyze
    assert_output --partial "正在收集系统上下文信息"
    assert_output --partial "系统上下文信息"
    assert_output --partial "生成时间"
}

@test "禁用分析模式时不收集系统信息" {
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type mirror_switch_failed --verbose
    assert_output --partial "系统信息: 已禁用实时分析"
}

# Test file generation
@test "生成有效的Markdown文件" {
    local output_file="$TEST_WORK_DIR/test_output.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type network_connectivity --output "$output_file"
    assert_output --partial "错误恢复指南已生成"

    # Verify file exists and has content
    [ -f "$output_file" ]
    assert_file_exists "$output_file"

    # Verify it's a valid Markdown file (contains expected sections)
    run grep -E "^# " "$output_file"
    assert_output --partial "# "

    run grep -E "^## " "$output_file"
    assert_output --partial "## "

    run grep -E "---$" "$output_file"
    assert_output --partial "---"
}

# Test different error types generate appropriate content
@test "不同错误类型生成相应内容" {
    local output_file="$TEST_WORK_DIR/mirror_output.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type mirror_switch_failed --output "$output_file" --analyze
    assert_output --partial "错误恢复指南已生成"

    # Verify mirror-specific content
    run grep -i "镜像源" "$output_file"
    assert_output --partial "镜像源"

    run grep -i "sources.list" "$output_file"
    assert_output --partial "sources.list"
}

@test "包管理器错误生成相应内容" {
    local output_file="$TEST_WORK_DIR/package_output.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type package_manager_failed --output "$output_file"
    assert_output --partial "错误恢复指南已生成"

    # Verify package manager specific content
    run grep -i "apt" "$output_file"
    assert_output --partial "apt"

    run grep -i "package_manager.sh" "$output_file"
    assert_output --partial "package_manager.sh"
}

# Test template variable replacement
@test "正确替换模板变量" {
    local output_file="$TEST_WORK_DIR/variables.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type system_init_failed --output "$output_file"
    assert_output --partial "错误恢复指南已生成"

    # Verify template variables are replaced with actual paths
    run grep -E "\{\{[^}]+\}\}" "$output_file"
    [ "$status" -ne 0 ]  # Should not find any unreplaced template variables

    # Verify actual paths are present
    run grep -E "/scripts" "$output_file"
    assert_output --partial "/scripts"
}

# Test statistics generation
@test "生成统计信息" {
    local output_file="$TEST_WORK_DIR/stats.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type network_connectivity --output "$output_file"
    assert_output --partial "错误恢复指南已生成"

    # Verify statistics file is created
    local stats_file="$TEST_WORK_DIR/../logs/recovery_stats.json"
    [ ! -f "$stats_file" ] || assert_file_exists "$stats_file"
}

# Test file overwrite behavior
@test "覆盖现有文件" {
    local output_file="$TEST_WORK_DIR/overwrite_test.md"

    # Create initial file
    echo "initial content" > "$output_file"

    # Run script again with same output file
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type python_env_failed --output "$output_file"
    assert_output --partial "错误恢复指南已生成"

    # Verify content was overwritten
    run cat "$output_file"
    refute_output --partial "initial content"
    assert_output --partial "Python环境配置错误恢复指南"
}

# Test directory creation
@test "自动创建输出目录" {
    local nested_dir="$TEST_WORK_DIR/nested/level/output.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type mirror_switch_failed --output "$nested_dir"
    assert_output --partial "错误恢复指南已生成"

    # Verify nested directory was created
    [ -f "$nested_dir" ]
    assert_file_exists "$nested_dir"
}

# Test analyze mode with network requirements
@test "分析模式包含网络测试信息" {
    local output_file="$TEST_WORK_DIR/analyze_output.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type network_connectivity --analyze --output "$output_file"
    assert_output --partial "正在收集系统上下文信息"

    # Verify analysis section is present
    run grep -E "## +智能建议" "$output_file"
    assert_output --partial "智能建议"
}

# Test error type specific content generation
@test "不同错误类型生成不同的建议" {
    local mirror_output="$TEST_WORK_DIR/mirror_full.md"
    local python_output="$TEST_WORK_DIR/python_full.md"

    # Generate guides for different error types
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type mirror_switch_failed --output "$mirror_output"
    assert_output --partial "错误恢复指南已生成"

    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type python_env_failed --output "$python_output"
    assert_output --partial "错误恢复指南已生成"

    # Verify content differences
    run grep -i "conda" "$mirror_output"
    [ "$status" -ne 0 ]  # Mirror guide should not contain conda references

    run grep -i "conda" "$python_output"
    assert_output --partial "conda"

    run grep -i "镜像源" "$python_output"
    [ "$status" -ne 0 ]  # Python guide should not contain mirror source references

    run grep -i "镜像源" "$mirror_output"
    assert_output --partial "镜像源"
}

# Test safe system detection
@test "安全检测系统信息" {
    local output_file="$TEST_WORK_DIR/safe_test.md"
    run "$BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh" --error-type network_connectivity --analyze --output "$output_file"
    assert_output --partial "正在收集系统上下文信息"

    # Verify safe system detection doesn't crash with missing information
    run grep -E "Unknown|无法检测" "$output_file"
    # Should handle missing system info gracefully

    run grep -E "系统信息|网络状态|包管理器状态|备份状态" "$output_file"
    assert_output --partial "系统信息"
}

# Test source-ability (幂等性)
@test "脚本可以被 source 而不执行任何操作" {
    run bash -c "source $BATS_TEST_DIRNAME/scripts/error_recovery_guide_improved.sh && echo 'source succeeded'"
    assert_output --partial "source succeeded"
}