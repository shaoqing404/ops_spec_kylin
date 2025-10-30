#!/usr/bin/env bats
# Configuration Import Export Tests - Project Sentinel
# Tests for scripts/config_import_export.sh functionality

load '../node_modules/bats-support/load'
load '../node_modules/bats-assert/load'

# Setup test environment
setup() {
    export TMP_DIR=$(mktemp -d)
    export TEST_CONFIG_DIR="$TMP_DIR/configs"
    export TEST_EXPORT_DIR="$TMP_DIR/exports"
    export TEST_WORK_DIR="$TMP_DIR"

    # Create test directories
    mkdir -p "$TEST_CONFIG_DIR" "$TEST_EXPORT_DIR"

    # Test JSON file
    cat > "$TEST_CONFIG_DIR/test-config.json" << 'EOF'
{
  "project": {
    "name": "Test Project",
    "version": "1.0.0"
  },
  "settings": {
    "debug": true,
    "timeout": 30
  }
}
EOF

    # Test YAML file
    cat > "$TEST_CONFIG_DIR/test-config.yaml" << 'EOF'
project:
  name: "Test Project"
  version: "1.0.0"
settings:
  debug: true
  timeout: 30
EOF

    # Test YAML file with .yml extension
    cat > "$TEST_CONFIG_DIR/test-config.yml" << 'EOF'
project:
  name: "Test Project"
  version: "1.0.0"
settings:
  debug: true
  timeout: 30
EOF

    # Create another JSON file for batch operations
    cat > "$TEST_CONFIG_DIR/another-config.json" << 'EOF'
{
  "database": {
    "host": "localhost",
    "port": 5432
  }
}
EOF
}

# Cleanup test environment
teardown() {
    rm -rf "$TMP_DIR"
}

# Test help functionality
@test "显示帮助信息" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" --help
    assert_output --partial "Usage:"
    assert_output --partial "import INPUT_FILE"
    assert_output --partial "export INPUT_FILE"
    assert_output --partial "list [CONFIG_DIR]"
}

# Test dependency check
@test "检查依赖工具" {
    # Test with a minimal environment that might not have jq/yq
    run bash -c "if command -v jq >/dev/null; then echo 'jq available'; else echo 'jq missing'; fi"
    if [[ "$output" == *"missing"* ]]; then
        skip "jq not available, skipping dependency-dependent tests"
    fi
}

# Test list functionality
@test "列出配置文件" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" list "$TEST_CONFIG_DIR"
    assert_output --partial "配置文件列表:"
    assert_output --partial ".json"
    assert_output --partial ".yaml"
    assert_output --partial ".yml"
}

@test "按格式过滤列出配置文件" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" list "$TEST_CONFIG_DIR" json
    assert_output --partial "json 格式文件:"
    refute_output --partial "yaml 格式文件:"
}

# Test validate functionality
@test "验证有效JSON配置文件" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" validate "$TEST_CONFIG_DIR/test-config.json"
    assert_output --partial "配置文件验证通过"
}

@test "验证有效YAML配置文件" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" validate "$TEST_CONFIG_DIR/test-config.yaml"
    assert_output --partial "配置文件验证通过"
}

@test "拒绝无效JSON文件" {
    local invalid_json="$TEST_CONFIG_DIR/invalid.json"
    echo "{" > "$invalid_json"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" validate "$invalid_json"
    assert_output --partial "JSON 格式错误"
}

# Test generate example functionality
@test "生成JSON示例配置" {
    local output_file="$TEST_EXPORT_DIR/example.json"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" generate json "$output_file"
    assert_output --partial "示例配置已生成"
    [ -f "$output_file" ]
    # Verify it's valid JSON
    run bash -c "jq empty '$output_file' 2>/dev/null"
    [ "$status" -eq 0 ]
}

@test "生成YAML示例配置" {
    local output_file="$TEST_EXPORT_DIR/example.yaml"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" generate yaml "$output_file"
    assert_output --partial "示例配置已生成"
    [ -f "$output_file" ]
}

# Test import functionality
@test "导入YAML为JSON格式" {
    local output_file="$TEST_EXPORT_DIR/imported.json"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" import "$TEST_CONFIG_DIR/test-config.yaml" json "$output_file"
    assert_output --partial "配置导入完成"
    [ -f "$output_file" ]
    # Verify the imported file is valid JSON
    run bash -c "jq empty '$output_file' 2>/dev/null"
    [ "$status" -eq 0 ]
}

@test "导入JSON为YAML格式" {
    local output_file="$TEST_EXPORT_DIR/imported.yaml"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" import "$TEST_CONFIG_DIR/test-config.json" yaml "$output_file"
    assert_output --partial "配置导入完成"
    [ -f "$output_file" ]
}

# Test export functionality
@test "导出JSON为YAML格式" {
    local output_file="$TEST_EXPORT_DIR/exported.yaml"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" export "$TEST_CONFIG_DIR/test-config.json" yaml "$output_file"
    assert_output --partial "配置导出完成"
    [ -f "$output_file" ]
}

@test "导出YAML为JSON格式" {
    local output_file="$TEST_EXPORT_DIR/exported.json"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" export "$TEST_CONFIG_DIR/test-config.yaml" json "$output_file"
    assert_output --partial "配置导出完成"
    [ -f "$output_file" ]
    # Verify the exported file is valid JSON
    run bash -c "jq empty '$output_file' 2>/dev/null"
    [ "$status" -eq 0 ]
}

@test "使用默认输出路径导出JSON为YAML" {
    # First set the working directory for the script
    run bash -c "cd '$TEST_WORK_DIR' && $BATS_TEST_DIRNAME/scripts/config_import_export.sh export '$TEST_CONFIG_DIR/test-config.json' yaml"
    assert_output --partial "配置导出完成"
    # Check that a default file was created
    local default_output="$TEST_WORK_DIR/exports/exported-config.yaml"
    [ -f "$default_output" ]
}

# Test batch convert functionality
@test "批量转换JSON文件为YAML" {
    local source_dir="$TEST_CONFIG_DIR"
    local target_format="yaml"
    local output_dir="$TEST_EXPORT_DIR/batch-test"

    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" convert "$source_dir" "$target_format" "$output_dir"
    assert_output --partial "批量转换完成"

    # Verify converted files exist
    [ -f "$output_dir/test-config.yaml" ]
    [ -f "$output_dir/another-config.yaml" ]

    # Verify the converted files are valid YAML
    run bash -c "yq eval '$output_dir/test-config.yaml' &>/dev/null"
    [ "$status" -eq 0 ]
}

@test "批量转换YAML文件为JSON" {
    local source_dir="$TEST_CONFIG_DIR"
    local target_format="json"
    local output_dir="$TEST_EXPORT_DIR/batch-json-test"

    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" convert "$source_dir" "$target_format" "$output_dir"
    assert_output --partial "批量转换完成"

    # Verify converted files exist
    [ -f "$output_dir/test-config.json" ]
    # Additional .yml becomes .json
    [ -f "$output_dir/test-config.json.1" ] || [ -f "$output_dir/test-config.yml.json" ]
}

# Test verbose mode
@test "启用详细输出模式" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" --verbose list "$TEST_CONFIG_DIR"
    assert_output --partial "DEBUG"
    assert_output --partial "列出配置文件"
}

# Test dry-run mode
@test "启用干运行模式" {
    local output_file="$TEST_EXPORT_DIR/dry-run-test.json"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" --dry-run export "$TEST_CONFIG_DIR/test-config.json" json "$output_file"
    assert_output --partial "干运行: 写入 JSON 文件"
    # File should not actually be created in dry-run mode
    [ ! -f "$output_file" ]
}

# Test format detection
@test "自动检测文件格式" {
    # Should be able to detect and handle JSON files correctly
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" validate "$TEST_CONFIG_DIR/test-config.json"
    assert_output --partial "配置文件验证通过"

    # Should be able to detect and handle YAML files correctly
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" validate "$TEST_CONFIG_DIR/test-config.yaml"
    assert_output --partial "配置文件验证通过"
}

# Test error handling for non-existent files
@test "拒绝不存在的文件" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" validate "/non/existent/file.json"
    assert_output --partial "文件不存在"
}

@test "拒绝不存在的目录" {
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" list "/non/existent/dir"
    assert_output --partial "目录不存在"
}

# Test source-ability (幂等性测试)
@test "脚本可以被 source 而不执行任何操作" {
    run bash -c "source $BATS_TEST_DIRNAME/scripts/config_import_export.sh && echo 'source succeeded'"
    assert_output --partial "source succeeded"
}

# Test configuration with default format
@test "使用默认格式进行操作" {
    local output_file="$TEST_EXPORT_DIR/default-format.yaml"
    # Should default to JSON format
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" export "$TEST_CONFIG_DIR/test-config.json" "" "$output_file"
    assert_output --partial "配置导出完成"
    [ -f "$output_file" ]
}

# Test complex configuration with nested structures
@test "处理复杂嵌套配置" {
    local complex_json="$TEST_CONFIG_DIR/complex.json"
    cat > "$complex_json" << 'EOF'
{
  "database": {
    "connections": {
      "primary": {
        "host": "localhost",
        "port": 5432,
        "settings": {
          "pool_size": 10,
          "timeout": 30
        }
      },
      "replica": {
        "host": "replica.example.com",
        "port": 5432
      }
    }
  },
  "features": {
    "enabled": ["auth", "logging", "monitoring"],
    "disabled": ["debug_mode"]
  },
  "metadata": {
    "created_by": "test",
    "created_at": "2025-01-01T00:00:00Z"
  }
}
EOF

    local output_file="$TEST_EXPORT_DIR/complex.yaml"
    run "$BATS_TEST_DIRNAME/scripts/config_import_export.sh" export "$complex_json" yaml "$output_file"
    assert_output --partial "配置导出完成"
    [ -f "$output_file" ]

    # Verify the YAML maintains structure
    run bash -c "yq eval '.database.connections.primary.host' '$output_file'"
    assert_output --partial "localhost"
}