#!/usr/bin/env bash
# Project Sentinel: 基础质量检查脚本
# 功能：执行项目的质量门禁检查，确保代码质量和合规性

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly CONFIG_DIR="${REPO_ROOT}/configs"
readonly LOG_DIR="${REPO_ROOT}/logs"
readonly TEST_DIR="${REPO_ROOT}/tests"
readonly DOCS_DIR="${REPO_ROOT}/docs"
readonly SCRIPTS_DIR="${REPO_ROOT}/scripts"

# 默认检查配置
DEFAULT_CHECK_SHELLCHECK=true
DEFAULT_CHECK_BATS=true
DEFAULT_CHECK_DOCUMENTATION=true
DEFAULT_CHECK_CONFORMANCE=true
DEFAULT_CHECK_SECURITY=true
DEFAULT_CHECK_IDEMPOTENCY=true

# 报告格式
readonly REPORT_FORMAT="json"

# === 全局变量 ===
declare -g verbose_mode=false
declare -g dry_run_mode=false
declare -g check_shellcheck="${DEFAULT_CHECK_SHELLCHECK}"
declare -g check_bats="${DEFAULT_CHECK_BATS}"
declare -g check_documentation="${DEFAULT_CHECK_DOCUMENTATION}"
declare -g check_conformance="${DEFAULT_CHECK_CONFORMANCE}"
declare -g check_security="${DEFAULT_CHECK_SECURITY}"
declare -g check_idempotency="${DEFAULT_CHECK_IDEMPOTENCY}"
declare -g output_format="${REPORT_FORMAT}"
declare -g exit_on_failure=true
declare -g failed_checks=()
declare -g passed_checks=()

# === 工具函数 ===

# 日志函数
log_info() {
    echo "ℹ️  $1"
}

log_debug() {
    if [[ "$verbose_mode" == "true" ]]; then
        echo "🔍 $1"
    fi
}

log_success() {
    echo "✅ $1"
}

log_error() {
    echo "❌ $1" >&2
}

log_warning() {
    echo "⚠️  $1"
}

log_check() {
    echo "📋 $1"
}

# 显示错误并退出
error_exit() {
    local error_msg="$1"
    local exit_code="${2:-1}"
    log_error "$error_msg"
    exit "$exit_code"
}

# 创建目录
create_dir() {
    local dir_path="$1"
    if [[ ! -d "$dir_path" ]]; then
        mkdir -p "$dir_path" || error_exit "无法创建目录: $dir_path"
    fi
}

# 检查工具是否存在
check_dependency() {
    local tool_name="$1"
    if ! command -v "$tool_name" &> /dev/null; then
        log_error "缺少依赖工具: $tool_name"
        return 1
    fi
    return 0
}

# 计时函数
start_timer() {
    echo $(date +%s)
}

end_timer() {
    local start_time="$1"
    local end_time=$(date +%s)
    echo $((end_time - start_time))
}

# 记录检查结果
record_check_result() {
    local check_name="$1"
    local status="$2"
    local message="$3"

    if [[ "$status" == "PASS" ]]; then
        passed_checks+=("$check_name: $message")
        log_success "$check_name - PASS: $message"
    else
        failed_checks+=("$check_name: $message")
        log_error "$check_name - FAIL: $message"
    fi
}

# 生成报告文件名
generate_report_filename() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    echo "${LOG_DIR}/quality_report_${timestamp}.${output_format}"
}

# === 核心检查函数 ===

# ShellCheck 检查
check_shellcheck_compliance() {
    local start_time=$(start_timer)
    log_check "正在执行 ShellCheck 代码质量检查..."

    if ! check_dependency "shellcheck"; then
        record_check_result "ShellCheck" "FAIL" "依赖工具缺失"
        return 1
    fi

    local script_files=()
    local total_files=0
    local failed_files=0

    # 收集所有需要检查的脚本文件
    if [[ -d "$SCRIPTS_DIR" ]]; then
        while IFS= read -r -d '' file; do
            script_files+=("$file")
            ((total_files++))
        done < <(find "$SCRIPTS_DIR" -name "*.sh" -type f -print0)
    fi

    if [[ ${#script_files[@]} -eq 0 ]]; then
        record_check_result "ShellCheck" "PASS" "没有找到脚本文件"
        return 0
    fi

    log_debug "检查 ${total_files} 个脚本文件..."

    # 检查每个脚本文件
    for script_file in "${script_files[@]}"; do
        if [[ "$dry_run_mode" == "true" ]]; then
            log_debug "干运行: 检查 $script_file"
            continue
        fi

        if shellcheck "$script_file" &>/dev/null; then
            log_debug "✓ $script_file 通过检查"
        else
            log_debug "✗ $script_file 存在问题"
            ((failed_files++))
        fi
    done

    local end_time=$(end_timer)
    local status="PASS"

    if [[ $failed_files -gt 0 ]]; then
        status="FAIL"
        record_check_result "ShellCheck" "$status" "$failed_files/${total_files} 个文件存在问题，耗时 ${end_time}秒"
    else
        record_check_result "ShellCheck" "$status" "所有 ${total_files} 个文件通过检查，耗时 ${end_time}秒"
    fi

    return $([[ "$status" == "PASS" ]])
}

# Bats 测试检查
check_bats_test_coverage() {
    local start_time=$(start_timer)
    log_check "正在检查 Bats 测试覆盖率..."

    if ! check_dependency "bats"; then
        record_check_result "Bats 测试" "FAIL" "依赖工具缺失"
        return 1
    fi

    local test_files=()
    local total_tests=0
    local passed_tests=0
    local failed_tests=0

    # 收集所有测试文件
    if [[ -d "$TEST_DIR" ]]; then
        while IFS= read -r -d '' file; do
            test_files+=("$file")
        done < <(find "$TEST_DIR" -name "*.bats" -type f -print0)
    fi

    if [[ ${#test_files[@]} -eq 0 ]]; then
        record_check_result "Bats 测试" "FAIL" "没有找到测试文件"
        return 1
    fi

    log_debug "运行 ${#test_files[@]} 个测试文件..."

    # 运行测试并收集结果
    for test_file in "${test_files[@]}"; do
        if [[ "$dry_run_mode" == "true" ]]; then
            log_debug "干运行: 执行 $test_file"
            continue
        fi

        local test_result
        local test_output
        test_output=$(bats --tap "$test_file" 2>/dev/null)
        test_result=$?

        if [[ $test_result -eq 0 ]]; then
            # 解析 TAP 输出统计测试数量
            local test_count=$(echo "$test_output" | grep -c "^ok" || echo "0")
            ((passed_tests += test_count))
            ((total_tests += test_count))
            log_debug "✓ $test_file 全部通过 ($test_count 个测试)"
        else
            local total_count=$(echo "$test_output" | grep -c "1..") || local total_count=1
            local pass_count=$(echo "$test_output" | grep -c "^ok") || local pass_count=0
            local fail_count=$((total_count - pass_count))

            ((total_tests += total_count))
            ((passed_tests += pass_count))
            ((failed_tests += fail_count))

            log_debug "✗ $test_file 部分失败 ($pass_count/$total_count 通过)"
        fi
    done

    local end_time=$(end_timer)
    local coverage_percent=0

    if [[ $total_tests -gt 0 ]]; then
        coverage_percent=$((passed_tests * 100 / total_tests))
    fi

    local status="PASS"

    if [[ $coverage_percent -lt 80 ]]; then
        status="FAIL"
    fi

    record_check_result "Bats 测试" "$status" "覆盖率 ${coverage_percent}% (${passed_tests}/${total_tests} 通过)，耗时 ${end_time}秒"

    return $([[ "$status" == "PASS" ]])
}

# 文档检查
check_documentation() {
    local start_time=$(start_timer)
    log_check "正在检查文档完整性..."

    local doc_files=()
    local total_docs=0
    local complete_docs=0

    # 检查脚本文档
    if [[ -d "$SCRIPTS_DIR" ]]; then
        for script_file in "$SCRIPTS_DIR"/*.sh; do
            if [[ -f "$script_file" ]]; then
                local script_name=$(basename "$script_file" .sh)
                local doc_file="${DOCS_DIR}/${script_name}-readme.md"

                ((total_docs++))

                # 检查文档是否存在且包含必要内容
                if [[ -f "$doc_file" ]]; then
                    local has_usage=$(grep -c "Usage:" "$doc_file" || echo "0")
                    local has_help=$(grep -c "help" "$doc_file" || echo "0")
                    local has_examples=$(grep -c "示例:" "$doc_file" || echo "0")

                    if [[ $has_usage -gt 0 ]] && [[ $has_help -gt 100 ]]; then
                        ((complete_docs++))
                        log_debug "✓ $script_name 文档完整"
                    else
                        log_debug "✗ $script_name 文档不完整"
                    fi
                else
                    log_debug "✗ $script_name 缺少文档"
                fi
            fi
        done
    fi

    # 检查配置文档
    if [[ -d "$CONFIG_DIR" ]]; then
        local config_files=($(find "$CONFIG_DIR" -name "*.json" -o -name "*.conf" -o -name "*.cfg" -o -name "*.yaml" -o -name "*.yml"))
        for config_file in "${config_files[@]}"; do
            if [[ -f "$config_file" ]]; then
                local config_name=$(basename "$config_file")
                local doc_file="${DOCS_DIR}/config-${config_name}-readme.md"

                ((total_docs++))

                if [[ -f "$doc_file" ]]; then
                    ((complete_docs++))
                fi
            fi
        done
    fi

    local end_time=$(end_timer)
    local completeness_percent=0
    local status="PASS"

    if [[ $total_docs -gt 0 ]]; then
        completeness_percent=$((complete_docs * 100 / total_docs))
    fi

    if [[ $completeness_percent -lt 80 ]]; then
        status="FAIL"
    fi

    record_check_result "文档完整性" "$status" "完整度 ${completeness_percent}% (${complete_docs}/${total_docs})，耗时 ${end_time}秒"

    return $([[ "$status" == "PASS" ]])
}

# 宪法合规性检查
check_conformance() {
    local start_time=$(start_timer)
    log_check "正在检查宪法合规性..."

    local script_files=()
    local total_scripts=0
    local compliant_scripts=0

    # 检查所有脚本的宪法合规性
    if [[ -d "$SCRIPTS_DIR" ]]; then
        while IFS= read -r -d '' file; do
            script_files+=("$file")
            ((total_scripts++))
        done < <(find "$SCRIPTS_DIR" -name "*.sh" -type f -print0)
    fi

    for script_file in "${script_files[@]}"; do
        local script_name=$(basename "$script_file")
        local is_compliant=true

        # 检查幂等性要求
        if ! grep -q "set -Eeuo pipefail\|set -euo pipefail" "$script_file"; then
            is_compliant=false
        fi

        # 检查错误处理要求
        if ! grep -q "error_exit\|exit" "$script_file"; then
            is_compliant=false
        fi

        # 检查日志函数要求
        if ! grep -q "log_info\|log_debug\|log_success\|log_error\|log_warning" "$script_file"; then
            is_compliant=false
        fi

        # 检查帮助函数要求
        if ! grep -q "show_help\|help" "$script_file"; then
            is_compliant=false
        fi

        if [[ "$is_compliant" == "true" ]]; then
            ((compliant_scripts++))
            log_debug "✓ $script_name 宪法合规"
        else
            log_debug "✗ $script_name 宪法不合规"
        fi
    done

    local end_time=$(end_timer)
    local compliance_percent=0
    local status="PASS"

    if [[ $total_scripts -gt 0 ]]; then
        compliance_percent=$((compliant_scripts * 100 / total_scripts))
    fi

    if [[ $compliance_percent -lt 90 ]]; then
        status="FAIL"
    fi

    record_check_result "宪法合规性" "$status" "合规度 ${compliance_percent}% (${compliant_scripts}/${total_scripts})，耗时 ${end_time}秒"

    return $([[ "$status" == "PASS" ]])
}

# 安全性检查
check_security() {
    local start_time=$(start_timer)
    log_check "正在执行安全性检查..."

    local script_files=()
    local total_issues=0
    local total_scripts=0

    if [[ -d "$SCRIPTS_DIR" ]]; then
        while IFS= read -r -d '' file; do
            script_files+=("$file")
            ((total_scripts++))
        done < <(find "$SCRIPTS_DIR" -name "*.sh" -type f -print0)
    fi

    for script_file in "${script_files[@]}"; do
        local script_name=$(basename "$script_file")

        # 检查硬编码密码
        if grep -E "(password|passwd|pwd)=['\"]?[^'\"]{1,10}['\"]?" "$script_file" &>/dev/null; then
            log_debug "✗ $script_name 存在硬编码密码"
            ((total_issues++))
        fi

        # 检查不安全的命令执行
        if grep -E "(eval |exec |system\()" "$script_file" &>/dev/null; then
            log_debug "✗ $script_name 存在不安全命令执行"
            ((total_issues++))
        fi

        # 检查路径遍历
        if grep -E "\.\./\.\./" "$script_file" &>/dev/null; then
            log_debug "✗ $script_name 存在路径遍历风险"
            ((total_issues++))
        fi

        # 检查未转义的变量使用
        if grep -E '\`[^`]*\`' "$script_file" &>/dev/null; then
            log_debug "✗ $script_name 存在未转义命令替换"
            ((total_issues++))
        fi
    done

    local end_time=$(end_timer)
    local status="PASS"

    if [[ $total_issues -gt 5 ]]; then
        status="FAIL"
    fi

    record_check_result "安全性" "$status" "发现 $total_issues 个安全问题（${total_scripts} 个脚本），耗时 ${end_time}秒"

    return $([[ "$status" == "PASS" ]])
}

# 幂等性检查
check_idempotency() {
    local start_time=$(start_timer)
    log_check "正在检查幂等性..."

    local testable_scripts=()
    local total_tests=0
    local passed_tests=0

    # 找到可以测试幂等性的脚本
    if [[ -d "$SCRIPTS_DIR" ]]; then
        for script_file in "$SCRIPTS_DIR"/*.sh; do
            if [[ -f "$script_file" ]]; then
                local script_name=$(basename "$script_file" .sh)

                # 检查脚本是否可以被 source 而不执行
                if grep -q "BASH_SOURCE\[$0\] == \"\${0}" "$script_file" 2>/dev/null || \
                   grep -q "if \[\[ \"\${BASH_SOURCE\[0\]}\" == \"\${0}\" \]\]" "$script_file" 2>/dev/null; then
                    testable_scripts+=("$script_file")
                fi
            fi
        done
    fi

    for script_file in "${testable_scripts[@]}"; do
        local script_name=$(basename "$script_file" .sh)

        if [[ "$dry_run_mode" == "true" ]]; then
            log_debug "干运行: 测试 $script_name 的幂等性"
            continue
        fi

        # 尝试 source 脚本
        if source "$script_file" 2>/dev/null; then
            log_debug "✓ $script_name 可以被 source"
            ((passed_tests++))
        else
            log_debug "✗ $script_name 无法被 source"
            ((total_tests++))
        fi

        ((total_tests++))

        # 尝试再次 source（幂等性测试）
        if source "$script_file" 2>/dev/null; then
            log_debug "✓ $script_name 幂等性良好"
        else
            log_debug "✗ $script_name 幂等性有问题"
        fi
    done

    local end_time=$(end_timer)
    local idempotency_percent=0
    local status="PASS"

    if [[ $total_tests -gt 0 ]]; then
        idempotency_percent=$((passed_tests * 100 / total_tests))
    fi

    if [[ $idempotency_percent -lt 80 ]]; then
        status="FAIL"
    fi

    record_check_result "幂等性" "$status" "幂等性 ${idempotency_percent}% (${passed_tests}/${total_tests})，耗时 ${end_time}秒"

    return $([[ "$status" == "PASS" ]])
}

# === 报告生成 ===

# 生成JSON报告
generate_json_report() {
    local report_file="$1"
    local status="PASS"

    if [[ ${#failed_checks[@]} -gt 0 ]]; then
        status="FAIL"
    fi

    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local duration_seconds=$(end_timer "$2")
    local total_checks=$(( ${#passed_checks[@]} + ${#failed_checks[@]} ))
    local pass_rate=0

    if (( total_checks > 0 )); then
        pass_rate=$(( ${#passed_checks[@]} * 100 / total_checks ))
    fi

    local passed_items_json="[]"
    if (( ${#passed_checks[@]} > 0 )); then
        passed_items_json=$(printf '%s\n' "${passed_checks[@]}" | python3 - <<'PY'
import json, sys
items = [line.rstrip('\n') for line in sys.stdin if line.strip()]
print(json.dumps(items, ensure_ascii=False))
PY
)
    fi

    local failed_items_json="[]"
    if (( ${#failed_checks[@]} > 0 )); then
        failed_items_json=$(printf '%s\n' "${failed_checks[@]}" | python3 - <<'PY'
import json, sys
items = [line.rstrip('\n') for line in sys.stdin if line.strip()]
print(json.dumps(items, ensure_ascii=False))
PY
)
    fi

    local recommendations=("所有检查通过，继续保持")
    if (( ${#failed_checks[@]} > 0 )); then
        recommendations=("修复失败的检查项" "重新运行质量检查" "确保所有脚本符合宪法要求")
    fi

    local recommendations_json
    recommendations_json=$(printf '%s\n' "${recommendations[@]}" | python3 - <<'PY'
import json, sys
items = [line.rstrip('\n') for line in sys.stdin if line.strip()]
print(json.dumps(items, ensure_ascii=False))
PY
)

    cat > "$report_file" << EOF
{
  "quality_report": {
    "generated_at": "$timestamp",
    "overall_status": "$status",
    "duration_seconds": $duration_seconds,
    "configuration": {
      "check_shellcheck": $check_shellcheck,
      "check_bats": $check_bats,
      "check_documentation": $check_documentation,
      "check_conformance": $check_conformance,
      "check_security": $check_security,
      "check_idempotency": $check_idempotency,
      "output_format": "$output_format",
      "verbose": $verbose_mode,
      "dry_run": $dry_run_mode
    },
    "results": {
      "total_checks": $total_checks,
      "passed_checks": ${#passed_checks[@]},
      "failed_checks": ${#failed_checks[@]},
      "pass_rate_percent": $pass_rate,
      "passed_items": $passed_items_json,
      "failed_items": $failed_items_json
    },
    "recommendations": $recommendations_json
  }
}
EOF

    log_success "质量报告已生成: $report_file"
}

# 显示摘要报告
show_summary_report() {
    echo
    echo "=================================="
    echo "  Project Sentinel 质量检查报告"
    echo "=================================="
    echo
    echo "检查结果摘要:"
    echo "  通过检查: ${#passed_checks[@]}"
    echo "  失败检查: ${#failed_checks[@]}"
    echo "  总检查数: $((${#passed_checks[@]} + ${#failed_checks[@]}))"

    local pass_rate=0
    if [[ $((${#passed_checks[@]} + ${#failed_checks[@]})) -gt 0 ]]; then
        pass_rate=$(( (${#passed_checks[@]} * 100) / ($((${#passed_checks[@]} + ${#failed_checks[@]})) ) ))
    fi

    echo "  通过率: ${pass_rate}%"
    echo

    if [[ ${#failed_checks[@]} -gt 0 ]]; then
        echo "失败的检查项:"
        for check in "${failed_checks[@]}"; do
            echo "  ❌ $check"
        done
        echo
        echo "建议:"
        echo "  1. 修复上述失败的检查项"
        echo "  2. 重新运行质量检查"
        echo "  3. 参考 docs/quality-gate.md 文档"
    else
        echo "🎉 恭喜！所有质量检查通过！"
        echo
        echo "项目状态: 可以进入下一阶段"
    fi

    echo
    echo "=================================="
}

# === 参数解析与主函数 ===

# 显示帮助信息
show_help() {
    cat << 'EOF'
质量检查脚本

Usage: quality_check.sh [OPTIONS]

功能：执行项目质量门禁检查，确保代码质量和宪法合规性。

选项:
  --no-shellcheck        跳过 ShellCheck 检查
  --no-bats             跳过 Bats 测试检查
  --no-documentation     跳过文档检查
  --no-conformance       跳过宪法合规性检查
  --no-security          跳过安全性检查
  --no-idempotency       跳过幂等性检查
  --output-format FORMAT 输出格式 (json, text, xml)
  --output FILE          指定报告输出文件
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，不执行实际检查
  --no-exit-on-failure   检查失败时不退出
  --help, -h             显示此帮助信息

示例:
  ./quality_check.sh                    # 运行所有检查
  ./quality_check.sh --verbose         # 详细模式运行检查
  ./quality_check.sh --no-security     # 跳过安全检查
  ./quality_check.sh --output report.json --verbose

质量门禁标准:
  - ShellCheck: 所有脚本通过静态分析
  - Bats 测试: 覆盖率 >= 80%
  - 文档完整性: 完整度 >= 80%
  - 宪法合规性: 合规度 >= 90%
  - 安全性: 安全问题 <= 5 个
  - 幂等性: 幂等性 >= 80%

EOF
}

# 解析参数
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --no-shellcheck)
                check_shellcheck=false
                shift
                ;;
            --no-bats)
                check_bats=false
                shift
                ;;
            --no-documentation)
                check_documentation=false
                shift
                ;;
            --no-conformance)
                check_conformance=false
                shift
                ;;
            --no-security)
                check_security=false
                shift
                ;;
            --no-idempotency)
                check_idempotency=false
                shift
                ;;
            --output-format)
                output_format="$2"
                shift 2
                ;;
            --output)
                OUTPUT_FILE="$2"
                shift 2
                ;;
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
                ;;
            --no-exit-on-failure)
                exit_on_failure=false
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                echo "错误：未知参数 $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# 主函数
main() {
    local start_time=$(start_timer)
    local OUTPUT_FILE=""

    # 清空检查结果数组
    passed_checks=()
    failed_checks=()

    # 解析参数
    parse_arguments "$@"

    # 创建必要目录
    create_dir "$LOG_DIR"

    # 显示检查开始信息
    log_info "开始执行 Project Sentinel 质量检查..."
    log_info "检查配置: ShellCheck=$check_shellcheck, Bats=$check_bats, 文档=$check_documentation"
    log_info "           宪法=$check_conformance, 安全=$check_security, 幂等性=$check_idempotency"

    # 执行各项检查
    if [[ "$check_shellcheck" == "true" ]]; then
        check_shellcheck_compliance
    fi

    if [[ "$check_bats" == "true" ]]; then
        check_bats_test_coverage
    fi

    if [[ "$check_documentation" == "true" ]]; then
        check_documentation
    fi

    if [[ "$check_conformance" == "true" ]]; then
        check_conformance
    fi

    if [[ "$check_security" == "true" ]]; then
        check_security
    fi

    if [[ "$check_idempotency" == "true" ]]; then
        check_idempotency
    fi

    # 生成报告文件名
    if [[ -z "$OUTPUT_FILE" ]]; then
        OUTPUT_FILE=$(generate_report_filename)
    fi

    # 生成报告
    generate_json_report "$OUTPUT_FILE" "$start_time"

    # 显示摘要报告
    show_summary_report

    # 检查结果和退出
    local exit_code=0
    if [[ ${#failed_checks[@]} -gt 0 && "$exit_on_failure" == "true" ]]; then
        exit_code=1
        log_error "质量门禁未通过，发现 ${#failed_checks[@]} 个问题"
    else
        log_success "质量门禁通过！"
    fi

    exit $exit_code
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
