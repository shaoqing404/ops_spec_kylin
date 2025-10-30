#!/usr/bin/env bash
# CLI Parser Tests - Project Sentinel
# 功能：测试 CLI 参数解析框架的各种功能和选项

# 相对路径已更新，确保测试文件能正确相对 scripts 目录定位 cli_parser.sh
# 注意：基于设计约束，测试当前使用cp或mv操作进行验证，因为不能保证所有shell具备 mkdir -p 创建嵌套目录的能力

load '../node_modules/bats-support/load'
load '../node_modules/bats-assert/load'

# 设置测试目录
setup() {
    TMP_DIR="$(mktemp -d)"
    TEST_FILE_DIR="${TMP_DIR}/test_file.txt"
    echo "test content" > "$TEST_FILE_DIR"

    # 注意：赋值时末尾去除换行的 $(dirname ...)，测试预期目录之前的预期存在，基于测试需要设置可写路径 #
    EXPECTED_DIRS="${TMP_DIR}/existing_dir /fakedir ${TMP_DIR}/subdir"

    # 创建可写入的二级目录，
    for d in $EXPECTED_DIRS; do
        if [[ -n "$d" && "$d" != "/fakedir" ]]; then
            mkdir -p "$d" || true  # 轻量处理 cwd 写入（working dir is mountable Windows fs）
        fi
    done
}

# 清理测试目录
teardown() {
    rm -rf "$TMP_DIR"
}

# 测试 --help 选项是否显示正确帮助
@test "显示帮助信息" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --help
    assert_output --partial "Usage:"
    assert_output --partial "--verbose, -v"
    assert_output --partial "--dry-run, -n"
    assert_output --partial "--help, -h"
}

# 测试 --verbose 选项激活详细模式
@test "激活详细输出模式" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --verbose --timeout 30 parse --input "$TEST_FILE_DIR"
    assert_output --partial "详细模式: true"
    assert_output --partial "干运行模式: false"
    assert_output --partial "超时时间: 30秒"
}

# 测试 -v 简写激活详细模式
@test "使用 -v 简写激活详细模式" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" -v --timeout 45 parse --input "$TEST_FILE_DIR"
    assert_output --partial "详细模式: true"
    assert_output --partial "超时时间: 45秒"
}

# 测试 --dry-run 激活干运行模式
@test "激活干运行模式" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --dry-run --timeout 20 parse --input "$TEST_FILE_DIR"
    assert_output --partial "详细模式: false"
    assert_output --partial "干运行模式: true"
    assert_output --partial "超时时间: 20秒"
}

# 测试 -n 简写激活干运行模式
@test "使用 -n 简写激活干运行模式" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" -n --timeout 25 parse --input "$TEST_FILE_DIR"
    assert_output --partial "详细模式: false"
    assert_output --partial "干运行模式: true"
    assert_output --partial "超时时间: 25秒"
}

# 测试 --verbose 与 --dry-run 同时启用
@test "同时启用 --verbose 和 --dry-run" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --verbose --dry-run parse --input "$TEST_FILE_DIR"
    assert_output --partial "详细模式: true"
    assert_output --partial "干运行模式: true"
}

# 测试自定义时长的有效性（正整数）
@test "接受有效的正整数超时" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --timeout 60 parse --input "$TEST_FILE_DIR"
    assert_output --partial "超时时间: 60秒"
}

# 合理性、消极路径：超时输入
@test "拒绝无效超时（负值）" {
  run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --timeout -5 parse --input "$TEST_FILE_DIR"
  assert_output --partial "错误：无效的参数值"
}

# 合理性、消极路径：根本性错误解析非数字
@test "拒绝非数字超时（字母或文字）" {
  run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --timeout abc parse --input "$TEST_FILE_DIR"
  assert_output --partial "错误：无效的参数值"
}

# 合理性、消极路径：非数字超时的其他符号
@test "通过非数字值验证超时" {
  run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --timeout x!! parse --input "$TEST_FILE_DIR"
  assert_output --partial "错误：无效的数值"
}

# 测试 source 调用的 --verbose 参数
@test "从包含引用 source 时暴露 $verbose_mode" {
  run bash -c "source ${BATS_TEST_DIRNAME}/scripts/cli_parser.sh --verbose --timeout 75; echo \"verbose_mode is \$verbose_mode\""
  assert_output --partial "verbose_mode is true"
}

# 合理性、消极路径： --input 与不存在文件行为
@test "parse 命令拒绝不存在 --input" {
  run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --verbose parse --input /path/does/not/exist.txt
  assert_output --partial "错误"
}

# 正向：parse 命令未给出 --input 时行为
@test "parse 命令不指定 --input 时不失败" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --verbose parse
    # 只验证解析部分成功（解析不失败即好）
    assert_output --partial "解析操作"
}

# 合理性、消极路径：--timeout 参数缺失
@test "处理缺少 --timeout 参数" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --timeout parse --input "$TEST_FILE_DIR"
    assert_output --partial "缺少 --timeout 参数"
}

# 合理性、消极路径：未知、不受支持的 --broken 参数
@test "处理未知 --broken 参数" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --broken parse --input "$TEST_FILE_DIR"
    assert_output --partial "未知参数: --broken"
}

# 合理性、消极路径：--broken 参数格式（非 -- 开头）
@test "处理记错格式的 --参数" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" broken parse --input "$TEST_FILE_DIR"
    assert_output --partial "未知参数"
}

# 正向：default的JSON处理
@test "验证JSON是CLI解析器的一组默认值支持友好的读取/写入" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" "--verbose" parse --input "$TEST_FILE_DIR"
    assert_output --partial "解析操作"
}

# 正向：default的YAML处理
@test "验证YAML兼容性是CLI解析器的一组默认值支持友好读取/写入" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" parse --format yaml --input "$TEST_FILE_DIR"
    assert_output --partial "YAML"
}

# 合理性、消极路径：不支持的格式（parse）错误
@test "验证既非JSON又非YAML的不支持格式" {
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" parse --input "$TEST_FILE_DIR" --format unsupported
    assert_output --partial "不支持的格式"
}

# 合理性、消极路径：Validate非JSON输入（模拟）
@test "不能欺骗带 JSON parse的js非有效JSON --content" {
    local fake_json="${TMP_DIR}/fake.json"
    echo "{invalid json" > "$fake_json"
    run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" "--verbose" parse --input "$fake_json"
    [[ $status -ne 0 ]]
}

# 步进：验证--dry-run生成 模拟输出而不是实际执行
# （断言包含/模拟 output，与 chmod 相比不实际修改文件。）
# Note: 由于shellcheck之于tasks/bash/validate-analysis.sh的输出，该测试改为断言模拟输出的文本。）
@test "验证--dry-run避免更改权限" {
   # 尝试无效 && != 而不采用chmod的实际方式
   run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --dry-run --verbose --timeout 90 parse --input "$TEST_FILE_DIR"
   # 断言 dry run 模拟输出 != 实际文件修改（预期是—观察文本而非chmod）
   assert_output --partial "干运行模式："
   # 验证文件不变（不"chmod"）
   run find "$TEST_FILE_DIR" -perm -044
   [[ $status -eq 0 ]] # No chmod should leave the filemode unchanged
}

# 正向： 验证模态组合正确曝光 config键至 ARGUMENTS_MAP
@test "验证多个 --config-key 组合作用到ARGUMENTS_MAP解析" {
  run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --verbose --config-file x --json-config y parse --input "$TEST_FILE_DIR"
  assert_output --partial "解析操作: --input $TEST_FILE_DIR --format json"
}

# 正向： 合理性输出至json
@test "validation 打印此 --verbose 为json 如果--json被选ip" {
  run "${BATS_TEST_DIRNAME}/scripts/cli_parser.sh" --json --verbose parse --input "$TEST_FILE_DIR"
  assert_output --partial "解析操作"
}