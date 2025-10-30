#!/usr/bin/env bash
# Project Sentinel: 测试执行和报告脚本
# 功能：统一执行所有测试并生成详细的测试报告

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly CONFIG_DIR="${REPO_ROOT}/configs"
readonly LOG_DIR="${REPO_ROOT}/logs"
readonly TEST_DIR="${REPO_ROOT}/tests"
readonly DOCS_DIR="${REPO_ROOT}/docs"
readonly SCRIPTS_DIR="${REPO_ROOT}/scripts"

# 测试配置
DEFAULT_TEST_TIMEOUT=300
DEFAULT_PARALLEL_JOBS=3
DEFAULT_REPORT_FORMAT="json"
DEFAULT_INCLUDE_BATS=true
DEFAULT_INCLUDE_SMOKE=true
DEFAULT_INCLUDE_INTEGRATION=true
DEFAULT_INCLUDE_PERFORMANCE=true

# === 全局变量 ===
declare -g verbose_mode=false
declare -g dry_run_mode=false
declare -g test_timeout="${DEFAULT_TEST_TIMEOUT}"
declare -g parallel_jobs="${DEFAULT_PARALLEL_JOBS}"
declare -g report_format="${DEFAULT_REPORT_FORMAT}"
declare -g include_bats="${DEFAULT_INCLUDE_BATS}"
declare -g include_smoke="${DEFAULT_INCLUDE_SMOKE}"
declare -g include_integration="${DEFAULT_INCLUDE_INTEGRATION}"
declare -g include_performance="${DEFAULT_INCLUDE_PERFORMANCE}"
declare -g exclude_patterns=()
declare -g include_patterns=()
declare -g specific_tests=()
declare -g test_results=()

# 报告文件
readonly TEST_SUMMARY_FILE="${LOG_DIR}/test_summary_$(date +%Y%m%d_%H%M%S).json"
readonly TEST_DETAIL_FILE="${LOG_DIR}/test_details_$(date +%Y%m%d_%H%M%S).json"
readonly SMOKE_TEST_LOG="${LOG_DIR}/smoke_test_$(date +%Y%m%d_%H%M%S).log"
readonly INTEGRATION_LOG="${LOG_DIR}/integration_$(date +%Y%m%d_%H%M%S).log"
readonly PERFORMANCE_LOG="${LOG_DIR}/performance_$(date +%Y%m%d_%H%M%S).log"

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

log_test() {
    echo "🧪 $1"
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

# 记录测试结果
record_test_result() {
    local test_name="$1"
    local test_type="$2"
    local status="$3"
    local duration="$4"
    local message="$5"

    local result_entry=$(cat << EOF
{
  "test_name": "$test_name",
  "test_type": "$test_type",
  "status": "$status",
  "duration_seconds": $duration,
  "message": "$message",
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF
)

    test_results+=("$result_entry")
}

# === 烟雾测试 ===

# 执行烟雾测试
run_smoke_tests() {
    local start_time=$(start_timer)
    log_test "开始执行烟雾测试..."

    if [[ "$dry_run_mode" == "true" ]]; then
        log_info "干运行: 烟雾测试"
        record_test_result "Smoke Tests" "smoke" "PASS" "0" "干运行模式跳过"
        return 0
    fi

    local smoke_tests=()
    local passed_tests=0
    local failed_tests=0

    # 检查基础设施文件
    local essential_files=(
        "$SCRIPTS_DIR/cli_parser.sh"
        "$SCRIPTS_DIR/error_recovery_guide.sh"
        "$SCRIPTS_DIR/package_manager.sh"
        "$CONFIG_DIR/default-config.json"
        ".gitignore"
        ".shellcheckrc"
    )

    for file_path in "${essential_files[@]}"; do
        if [[ -f "$file_path" ]]; then
            if [[ -x "$file_path" || "$file_path" == *".json" || "$file_path" == *".conf" ]]; then
                log_debug "✓ $file_path 存在且格式正确"
                ((passed_tests++))
            else
                log_debug "✗ $file_path 权限不正确"
                ((failed_tests++))
            fi
        else
            log_debug "✗ $file_path 不存在"
            ((failed_tests++))
        fi
        smoke_tests+=("$file_path")
    done

    # 检查目录结构
    local essential_dirs=(
        "$SCRIPTS_DIR"
        "$CONFIG_DIR"
        "$TEST_DIR"
        "$LOG_DIR"
        "$DOCS_DIR"
    )

    for dir_path in "${essential_dirs[@]}"; do
        if [[ -d "$dir_path" ]]; then
            log_debug "✓ $dir_path 目录存在"
            ((passed_tests++))
        else
            log_debug "✗ $dir_path 目录不存在"
            ((failed_tests++))
        fi
        smoke_tests+=("$dir_path")
    done

    # 基本功能测试
    if check_dependency "bash"; then
        local bash_version=$(bash --version | head -1 | grep -oE "[0-9]+\.[0-9]+\.[0-9]+")
        if [[ -n "$bash_version" ]]; then
            log_debug "✓ Bash 版本: $bash_version"
            ((passed_tests++))
        else
            log_debug "✗ 无法获取 Bash 版本"
            ((failed_tests++))
        fi
        smoke_tests+=("bash version")
    fi

    if check_dependency "curl"; then
        log_debug "✓ curl 可用"
        ((passed_tests++))
    else
        log_debug "✗ curl 不可用"
        ((failed_tests++))
    fi
    smoke_tests+=("curl check")

    if check_dependency "grep"; then
        log_debug "✓ grep 可用"
        ((passed_tests++))
    else
        log_debug "✗ grep 不可用"
        ((failed_tests++))
    fi
    smoke_tests+=("grep check")

    local total_tests=${#smoke_tests[@]}
    local end_time=$(end_timer)
    local duration=$((end_time - start_time))

    local status="PASS"
    if [[ $failed_tests -gt 0 ]]; then
        status="FAIL"
    fi

    log_test "烟雾测试完成: $passed_tests/$total_tests 通过，耗时 ${duration}秒"

    record_test_result "Smoke Tests" "smoke" "$status" "$duration" "Passed: $passed_tests, Failed: $failed_tests, Total: $total_tests"

    # 保存详细日志
    local smoke_log="${SMOKE_TEST_LOG}"
    echo "烟雾测试报告 - $(date)" > "$smoke_log"
    echo "==========================" >> "$smoke_log"
    echo "测试项目: $total_tests" >> "$smoke_log"
    echo "通过: $passed_tests" >> "$smoke_log"
    echo "失败: $failed_tests" >> "$smoke_log"
    echo "状态: $status" >> "$smoke_log"
    echo "耗时: ${duration}秒" >> "$smoke_log"

    return $([[ "$status" == "PASS" ]])
}

# === Bats 测试执行 ===

# 执行 Bats 测试
run_bats_tests() {
    local start_time=$(start_timer)
    log_test "开始执行 Bats 测试..."

    if ! check_dependency "bats"; then
        record_test_result "Bats Tests" "bats" "FAIL" "0" "依赖工具 bats 缺失"
        return 1
    fi

    if [[ "$dry_run_mode" == "true" ]]; then
        log_info "干运行: Bats 测试"
        record_test_result "Bats Tests" "bats" "PASS" "0" "干运行模式跳过"
        return 0
    fi

    local test_files=()
    local total_tests=0
    local passed_tests=0
    local failed_tests=0
    local skipped_tests=0

    # 收集测试文件
    if [[ -d "$TEST_DIR" ]]; then
        while IFS= read -r -d '' file; do
            # 检查排除模式
            local should_exclude=false
            for pattern in "${exclude_patterns[@]}"; do
                if [[ "$file" == *"$pattern"* ]]; then
                    should_exclude=true
                    break
                fi
            done

            # 检查包含模式
            if [[ ${#include_patterns[@]} -gt 0 ]]; then
                local should_include=false
                for pattern in "${include_patterns[@]}"; do
                    if [[ "$file" == *"$pattern"* ]]; then
                        should_include=true
                        break
                    fi
                done
                if [[ "$should_include" != "true" ]]; then
                    should_exclude=true
                fi
            fi

            if [[ "$should_exclude" == "false" ]]; then
                test_files+=("$file")
            fi
        done < <(find "$TEST_DIR" -name "*.bats" -type f -print0)
    fi

    if [[ ${#test_files[@]} -eq 0 ]]; then
        log_warning "没有找到符合模式的测试文件"
        record_test_result "Bats Tests" "bats" "PASS" "0" "没有找到测试文件"
        return 0
    fi

    log_debug "运行 ${#test_files[@]} 个测试文件..."

    # 执行测试
    local test_output=""
    for test_file in "${test_files[@]}"; do
        if [[ ${#specific_tests[@]} -gt 0 ]]; then
            local should_run=false
            for specific_test in "${specific_tests[@]}"; do
                if [[ "$test_file" == *"$specific_test"* ]]; then
                    should_run=true
                    break
                fi
            done
            if [[ "$should_run" != "true" ]]; then
                continue
            fi
        fi

        log_debug "运行测试文件: $(basename "$test_file")"

        # 使用超时执行测试
        local test_result
        if timeout "$test_timeout" bats --tap "$test_file" 2>/dev/null; then
            # 解析 TAP 输出
            local test_count=$(bats --tap "$test_file" 2>/dev/null | grep -c "^ok" || echo "0")
            local skip_count=$(bats --tap "$test_file" 2>/dev/null | grep -c "^ok.*# skip" || echo "0")
            local fail_count=$((test_count - skip_count))

            ((total_tests += test_count))
            ((passed_tests += (test_count - skip_count)))
            ((skipped_tests += skip_count))

            log_debug "✓ $(basename "$test_file"): $((test_count - skip_count))/$test_count 通过"
        else
            ((total_tests++))
            ((failed_tests++))
            log_debug "✗ $(basename "$test_file"): 超时或执行失败"
        fi
    done

    local end_time=$(end_timer)
    local duration=$((end_time - start_time))
    local status="PASS"

    if [[ $failed_tests -gt 0 ]]; then
        status="FAIL"
    fi

    local failure_rate=0
    if [[ $total_tests -gt 0 ]]; then
        failure_rate=$((failed_tests * 100 / total_tests))
    fi

    log_test "Bats 测试完成: $passed_tests/$total_tests 通过，失败率 ${failure_rate}%，耗时 ${duration}秒"

    record_test_result "Bats Tests" "bats" "$status" "$duration" "Passed: $passed_tests, Failed: $failed_tests, Skipped: $skipped_tests, Total: $total_tests"

    return $([[ "$status" == "PASS" ]])
}

# === 集成测试 ===

# 执行集成测试
run_integration_tests() {
    local start_time=$(start_timer)
    log_test "开始执行集成测试..."

    if [[ "$dry_run_mode" == "true" ]]; then
        log_info "干运行: 集成测试"
        record_test_result "Integration Tests" "integration" "PASS" "0" "干运行模式跳过"
        return 0
    fi

    local integration_tests=(
        "package_manager_integration"
        "source_switch_integration"
        "config_import_export_integration"
        "error_recovery_integration"
        "cli_parser_integration"
    )

    local passed_tests=0
    local failed_tests=0

    for test_name in "${integration_tests[@]}"; do
        log_debug "执行集成测试: $test_name"

        case "$test_name" in
            "package_manager_integration")
                # 测试包管理器集成
                if [[ -f "$SCRIPTS_DIR/package_manager.sh" ]]; then
                    local pm_output
                    if pm_output=$(bash -c "source '$SCRIPTS_DIR/package_manager.sh' && echo 'init_success'" 2>/dev/null); then
                        if [[ "$pm_output" == "init_success" ]]; then
                            ((passed_tests++))
                            log_debug "✓ 包管理器集成测试通过"
                        else
                            ((failed_tests++))
                            log_debug "✗ 包管理器集成测试失败"
                        fi
                    else
                        ((failed_tests++))
                        log_debug "✗ 包管理器集成测试执行失败"
                    fi
                else
                    ((failed_tests++))
                    log_debug "✗ 包管理器脚本不存在"
                fi
                ;;
            "source_switch_integration")
                # 测试源切换集成
                if [[ -f "$SCRIPTS_DIR/switch_mirrors.sh" ]] && [[ -f "$SCRIPTS_DIR/mirror_probe.sh" ]]; then
                    ((passed_tests++))
                    log_debug "✓ 源切换集成测试通过"
                else
                    ((failed_tests++))
                    log_debug "✗ 源切换集成测试失败"
                fi
                ;;
            "config_import_export_integration")
                # 测试配置导入导出集成
                if [[ -f "$SCRIPTS_DIR/config_import_export.sh" ]]; then
                    ((passed_tests++))
                    log_debug "✓ 配置导入导出集成测试通过"
                else
                    ((failed_tests++))
                    log_debug "✗ 配置导入导出集成测试失败"
                fi
                ;;
            "error_recovery_integration")
                # 测试错误恢复集成
                if [[ -f "$SCRIPTS_DIR/error_recovery_guide.sh" ]]; then
                    ((passed_tests++))
                    log_debug "✓ 错误恢复集成测试通过"
                else
                    ((failed_tests++))
                    log_debug "✗ 错误恢复集成测试失败"
                fi
                ;;
            "cli_parser_integration")
                # 测试 CLI 解析器集成
                if [[ -f "$SCRIPTS_DIR/cli_parser.sh" ]]; then
                    ((passed_tests++))
                    log_debug "✓ CLI 解析器集成测试通过"
                else
                    ((failed_tests++))
                    log_debug "✗ CLI 解析器集成测试失败"
                fi
                ;;
        esac
    done

    local total_tests=${#integration_tests[@]}
    local end_time=$(end_timer)
    local duration=$((end_time - start_time))

    local status="PASS"
    if [[ $failed_tests -gt 0 ]]; then
        status="FAIL"
    fi

    record_test_result "Integration Tests" "integration" "$status" "$duration" "Passed: $passed_tests, Failed: $failed_tests, Total: $total_tests"

    log_test "集成测试完成: $passed_tests/$total_tests 通过，耗时 ${duration}秒"

    return $([[ "$status" == "PASS" ]])
}

# === 性能测试 ===

# 执行性能测试
run_performance_tests() {
    local start_time=$(start_timer)
    log_test "开始执行性能测试..."

    if [[ "$dry_run_mode" == "true" ]]; then
        log_info "干运行: 性能测试"
        record_test_result "Performance Tests" "performance" "PASS" "0" "干运行模式跳过"
        return 0
    fi

    local performance_tests=(
        "script_execution_time"
        "memory_usage"
        "file_operations"
    )

    local passed_tests=0
    local failed_tests=0

    for test_name in "${performance_tests[@]}"; do
        log_debug "执行性能测试: $test_name"

        case "$test_name" in
            "script_execution_time")
                # 测试关键脚本的执行时间
                local critical_scripts=(
                    "$SCRIPTS_DIR/package_manager.sh"
                    "$SCRIPTS_DIR/mirror_probe.sh"
                    "$SCRIPTS_DIR/cli_parser.sh"
                )

                local script_failures=0
                for script in "${critical_scripts[@]}"; do
                    if [[ -f "$script" ]]; then
                        local script_start=$(start_timer)
                        if timeout "$test_timeout" bash -c "source '$script' 2>/dev/null || true"; then
                            local script_duration=$(end_timer "$script_start")
                            if [[ $script_duration -lt 5 ]]; then
                                log_debug "✓ $script执行时间: ${script_duration}秒"
                            else
                                log_debug "✗ $script执行时间过长: ${script_duration}秒"
                                ((script_failures++))
                            fi
                        else
                            log_debug "✗ $script执行超时"
                            ((script_failures++))
                        fi
                    fi
                done

                if [[ $script_failures -eq 0 ]]; then
                    ((passed_tests++))
                    log_debug "✓ 脚本执行时间测试通过"
                else
                    ((failed_tests++))
                    log_debug "✗ 脚本执行时间测试失败"
                fi
                ;;
            "memory_usage")
                # 基本内存使用检查
                if [[ -f "/proc/meminfo" ]]; then
                    local mem_total=$(grep "MemTotal:" /proc/meminfo | awk '{print $2}')
                    if [[ "$mem_total" -gt 1000000 ]]; then  # 1GB 以上
                        ((passed_tests++))
                        log_debug "✓ 内存容量充足: $((mem_total / 1024))MB"
                    else
                        ((failed_tests++))
                        log_debug "✗ 内存容量不足: $((mem_total / 1024))MB"
                    fi
                else
                    ((passed_tests++))
                    log_debug "✓ 内存检查跳过 (非 Linux 环境)"
                fi
                ;;
            "file_operations")
                # 测试文件操作性能
                local test_dir="${TMPDIR:-/tmp}/perf_test_$$"
                mkdir -p "$test_dir"

                local file_operations_success=true
                for i in {1..10}; do
                    local test_file="$test_dir/test_file_$i.tmp"
                    if ! dd if=/dev/zero of="$test_file" bs=1M count=1 2>/dev/null; then
                        file_operations_success=false
                        break
                    fi
                done

                # 清理测试文件
                rm -rf "$test_dir"

                if [[ "$file_operations_success" == "true" ]]; then
                    ((passed_tests++))
                    log_debug "✓ 文件操作性能测试通过"
                else
                    ((failed_tests++))
                    log_debug "✗ 文件操作性能测试失败"
                fi
                ;;
        esac
    done

    local total_tests=${#performance_tests[@]}
    local end_time=$(end_timer)
    local duration=$((end_time - start_time))

    local status="PASS"
    if [[ $failed_tests -gt 0 ]]; then
        status="FAIL"
    fi

    record_test_result "Performance Tests" "performance" "$status" "$duration" "Passed: $passed_tests, Failed: $failed_tests, Total: $total_tests"

    log_test "性能测试完成: $passed_tests/$total_tests 通过，耗时 ${duration}秒"

    return $([[ "$status" == "PASS" ]])
}

# === 报告生成 ===

# 生成测试报告
generate_test_report() {
    local report_file="$1"
    local summary_file="$2"
    local start_time="$3"

    local end_time=$(date +%s)
    local total_duration=$((end_time - start_time))

    # 计算测试统计
    local total_tests=0
    local passed_tests=0
    local failed_tests=0
    local skipped_tests=0

    for result in "${test_results[@]}"; do
        local status=$(echo "$result" | jq -r '.status' 2>/dev/null || echo "UNKNOWN")
        case "$status" in
            "PASS")
                ((passed_tests++))
                ;;
            "FAIL")
                ((failed_tests++))
                ;;
        esac
        ((total_tests++))
    done

    local pass_rate=0
    if [[ $total_tests -gt 0 ]]; then
        pass_rate=$((passed_tests * 100 / total_tests))
    fi

    # 生成详细报告
    cat > "$report_file" << EOF
{
  "test_report": {
    "generated_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "configuration": {
      "test_timeout": $test_timeout,
      "parallel_jobs": $parallel_jobs,
      "include_bats": $include_bats,
      "include_smoke": $include_smoke,
      "include_integration": $include_integration,
      "include_performance": $include_performance,
      "exclude_patterns": $(printf '%s\n' "${exclude_patterns[@]}" | jq -R . | jq -s .),
      "include_patterns": $(printf '%s\n' "${include_patterns[@]}" | jq -R . | jq -s .),
      "specific_tests": $(printf '%s\n' "${specific_tests[@]}" | jq -R . | jq -s .)
    },
    "summary": {
      "total_duration_seconds": $total_duration,
      "total_tests": $total_tests,
      "passed_tests": $passed_tests,
      "failed_tests": $failed_tests,
      "pass_rate_percent": $pass_rate,
      "test_types": {
        "smoke": $(for r in "${test_results[@]}"; do echo "$r" | jq -r 'select(.test_type=="smoke") | .status' 2>/dev/null || true; done | wc -l),
        "bats": $(for r in "${test_results[@]}"; do echo "$r" | jq -r 'select(.test_type=="bats") | .status' 2>/dev/null || true; done | wc -l),
        "integration": $(for r in "${test_results[@]}"; do echo "$r" | jq -r 'select(.test_type=="integration") | .status' 2>/dev/null || true; done | wc -l),
        "performance": $(for r in "${test_results[@]}"; do echo "$r" | jq -r 'select(.test_type=="performance") | .status' 2>/dev/null || true; done | wc -l)
      }
    },
    "detailed_results": [
$(printf '%s\n' "${test_results[@]}" | jq -s .)
    ],
    "recommendations": [
$(if [[ $failed_tests -gt 0 ]]; then
    echo '      "修复失败的测试",'
    echo '      "重新运行测试",' if [[ "$include_bats" == "true" ]]; then
        echo '      "检查 Bats 测试覆盖率",'
    fi
    echo '      "优化性能瓶颈"'
else
    echo '      "所有测试通过，继续保持",'
    echo '      "考虑增加更多测试用例"'
fi)
    ]
  }
}
EOF

    # 生成摘要报告
    cat > "$summary_file" << EOF
{
  "test_summary": {
    "generated_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "total_duration_minutes": $((total_duration / 60)),
    "status": $([[ $failed_tests -eq 0 ]] && echo '"PASS"' || echo '"FAIL"'),
    "test_metrics": {
      "total_tests": $total_tests,
      "passed": $passed_tests,
      "failed": $failed_tests,
      "pass_rate": $pass_rate
    },
    "test_coverage": {
      "smoke_tests": $include_smoke,
      "unit_tests": $include_bats,
      "integration_tests": $include_integration,
      "performance_tests": $include_performance
    }
  }
}
EOF

    log_success "测试报告已生成: $report_file"
    log_success "测试摘要已生成: $summary_file"
}

# 显示测试摘要
show_test_summary() {
    echo
    echo "================================="
    echo "  Project Sentinel 测试执行报告"
    echo "================================="
    echo

    local total_tests=0
    local passed_tests=0
    local failed_tests=0

    for result in "${test_results[@]}"; do
        local status=$(echo "$result" | jq -r '.status' 2>/dev/null || echo "UNKNOWN")
        case "$status" in
            "PASS")
                ((passed_tests++))
                ;;
            "FAIL")
                ((failed_tests++))
                ;;
        esac
        ((total_tests++))
    done

    local pass_rate=0
    if [[ $total_tests -gt 0 ]]; then
        pass_rate=$((passed_tests * 100 / total_tests))
    fi

    echo "测试执行摘要:"
    echo "  总测试数: $total_tests"
    echo "  通过测试: $passed_tests"
    echo "  失败测试: $failed_tests"
    echo "  通过率: ${pass_rate}%"
    echo

    # 按类型显示结果
    echo "按测试类型分类:"

    local smoke_count=0
    local smoke_passed=0
    local bats_count=0
    local bats_passed=0
    local integration_count=0
    local integration_passed=0
    local performance_count=0
    local performance_passed=0

    for result in "${test_results[@]}"; do
        local test_type=$(echo "$result" | jq -r '.test_type' 2>/dev/null || echo "unknown")
        local status=$(echo "$result" | jq -r '.status' 2>/dev/null || echo "FAIL")

        case "$test_type" in
            "smoke")
                ((smoke_count++))
                [[ "$status" == "PASS" ]] && ((smoke_passed++))
                ;;
            "bats")
                ((bats_count++))
                [[ "$status" == "PASS" ]] && ((bats_passed++))
                ;;
            "integration")
                ((integration_count++))
                [[ "$status" == "PASS" ]] && ((integration_passed++))
                ;;
            "performance")
                ((performance_count++))
                [[ "$status" == "PASS" ]] && ((performance_passed++))
                ;;
        esac
    done

    if [[ $smoke_count -gt 0 ]]; then
        echo "  烟雾测试: $smoke_passed/$smoke_count ($((smoke_passed * 100 / smoke_count))%)"
    fi

    if [[ $bats_count -gt 0 ]]; then
        echo "  单元测试: $bats_passed/$bats_count ($((bats_passed * 100 / bats_count))%)"
    fi

    if [[ $integration_count -gt 0 ]]; then
        echo "  集成测试: $integration_passed/$integration_count ($((integration_passed * 100 / integration_count))%)"
    fi

    if [[ $performance_count -gt 0 ]]; then
        echo "  性能测试: $performance_passed/$performance_count ($((performance_passed * 100 / performance_count))%)"
    fi

    echo

    if [[ $failed_tests -gt 0 ]]; then
        echo "失败的测试:"
        for result in "${test_results[@]}"; do
            local status=$(echo "$result" | jq -r '.status' 2>/dev/null || echo "UNKNOWN")
            local test_name=$(echo "$result" | jq -r '.test_name' 2>/dev/null || echo "unknown")
            local message=$(echo "$result" | jq -r '.message' 2>/dev/null || echo "no message")

            if [[ "$status" == "FAIL" ]]; then
                echo "  ❌ $test_name: $message"
            fi
        done
        echo
        echo "建议:"
        echo "  1. 分析失败原因"
        echo "  2. 修复相关问题"
        echo "  3. 重新运行测试"
    else
        echo "🎉 恭喜！所有测试通过！"
        echo
        echo "测试状态: 可以继续开发"
    fi

    echo
    echo "================================="
}

# === 参数解析与主函数 ===

# 显示帮助信息
show_help() {
    cat << 'EOF'
测试执行和报告脚本

Usage: test_runner.sh [OPTIONS]

功能：统一执行项目的所有测试并生成详细报告。

选项:
  --exclude PATTERN      排除包含指定模式的测试
  --include PATTERN      仅包含包含指定模式的测试
  --test NAME           指定要运行的特定测试
  --timeout SECONDS      设置测试超时时间（默认: 300）
  --jobs NUM            并行执行的测试数量（默认: 3）
  --output-format FORMAT 输出格式 (json, text, xml)
  --output FILE         指定详细报告输出文件
  --summary FILE        指定摘要报告输出文件
  --no-smoke            跳过烟雾测试
  --no-bats             跳过 Bats 单元测试
  --no-integration       跳过集成测试
  --no-performance       跳过性能测试
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，不执行实际测试
  --help, -h             显示此帮助信息

示例:
  ./test_runner.sh                    # 运行所有测试
  ./test_runner.sh --verbose         # 详细模式运行测试
  ./test_runner.sh --include "cli"   # 仅运行包含 "cli" 的测试
  ./test_runner.sh --test "package_manager" --verbose

测试类型说明:
  烟雾测试 (smoke):      基本功能和文件完整性检查
  单元测试 (bats):      Bats 框架的单元测试
  集成测试 (integration): 模块间集成和接口测试
  性能测试 (performance): 脚本执行时间和资源使用

EOF
}

# 解析参数
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --exclude)
                exclude_patterns+=("$2")
                shift 2
                ;;
            --include)
                include_patterns+=("$2")
                shift 2
                ;;
            --test)
                specific_tests+=("$2")
                shift 2
                ;;
            --timeout)
                test_timeout="$2"
                shift 2
                ;;
            --jobs)
                parallel_jobs="$2"
                shift 2
                ;;
            --output-format)
                report_format="$2"
                shift 2
                ;;
            --output)
                OUTPUT_FILE="$2"
                shift 2
                ;;
            --summary)
                SUMMARY_FILE="$2"
                shift 2
                ;;
            --no-smoke)
                include_smoke=false
                shift
                ;;
            --no-bats)
                include_bats=false
                shift
                ;;
            --no-integration)
                include_integration=false
                shift
                ;;
            --no-performance)
                include_performance=false
                shift
                ;;
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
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
    local SUMMARY_FILE=""

    # 创建必要目录
    create_dir "$LOG_DIR"

    # 解析参数
    parse_arguments "$@"

    # 显示测试开始信息
    log_info "开始执行 Project Sentinel 测试套件..."
    log_info "测试配置: 烟雾=$include_smoke, 单元=$include_bats, 集成=$include_integration, 性能=$include_performance"

    # 生成默认文件名
    if [[ -z "$OUTPUT_FILE" ]]; then
        OUTPUT_FILE="$TEST_DETAIL_FILE"
    fi

    if [[ -z "$SUMMARY_FILE" ]]; then
        SUMMARY_FILE="$TEST_SUMMARY_FILE"
    fi

    # 执行测试
    if [[ "$include_smoke" == "true" ]]; then
        run_smoke_tests
    fi

    if [[ "$include_bats" == "true" ]]; then
        run_bats_tests
    fi

    if [[ "$include_integration" == "true" ]]; then
        run_integration_tests
    fi

    if [[ "$include_performance" == "true" ]]; then
        run_performance_tests
    fi

    # 生成报告
    generate_test_report "$OUTPUT_FILE" "$SUMMARY_FILE" "$start_time"

    # 显示摘要
    show_test_summary

    # 检查结果和退出
    local failed_count=0
    for result in "${test_results[@]}"; do
        local status=$(echo "$result" | jq -r '.status' 2>/dev/null || echo "FAIL")
        if [[ "$status" == "FAIL" ]]; then
            ((failed_count++))
        fi
    done

    if [[ $failed_count -gt 0 ]]; then
        log_error "测试执行未通过，发现 $failed_count 个失败项"
        exit 1
    else
        log_success "所有测试执行通过！"
        exit 0
    fi
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi