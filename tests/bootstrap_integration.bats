#!/usr/bin/env bats

setup() {
    ORIG_REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    TEST_REPO_ROOT=$(mktemp -d)

    mkdir -p "$TEST_REPO_ROOT/logs"
    mkdir -p "$TEST_REPO_ROOT/configs"

    cp -R "$ORIG_REPO_ROOT/scripts" "$TEST_REPO_ROOT/"

    SCRIPT_PATH="$TEST_REPO_ROOT/scripts/bootstrap.sh"
    ORIG_PATH="$PATH"
    MOCK_BIN="$TEST_REPO_ROOT/mock_bin"
    mkdir -p "$MOCK_BIN"

    cat > "$MOCK_BIN/ping" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod +x "$MOCK_BIN/ping"

    export PATH="$MOCK_BIN:$PATH"
    export ORIG_REPO_ROOT TEST_REPO_ROOT SCRIPT_PATH MOCK_BIN ORIG_PATH
}

teardown() {
    export PATH="$ORIG_PATH"
    rm -rf "$TEST_REPO_ROOT"
}

require_prerequisites() {
    if [[ ! -x "$SCRIPT_PATH" ]]; then
        skip "目标脚本未就绪: $SCRIPT_PATH"
    fi
}

run_in_test_repo() {
    (
        cd "$TEST_REPO_ROOT" || exit 1
        "$SCRIPT_PATH" "$@"
    )
}

@test "T014: --dry-run 生成执行报告并提示模拟模式" {
    require_prerequisites

    local before_reports
    before_reports=$(find "$TEST_REPO_ROOT/logs" -maxdepth 1 -name 'bootstrap_report_*.json' | wc -l)

    run run_in_test_repo --dry-run
    [ "$status" -eq 0 ]

    [[ "$output" == *"模拟模式"* || "$output" == *"dry-run"* ]]

    local report_file
    report_file=$(find "$TEST_REPO_ROOT/logs" -maxdepth 1 -name 'bootstrap_report_*.json' | sort | tail -n 1)
    [[ -n "$report_file" ]]

    local after_reports
    after_reports=$(find "$TEST_REPO_ROOT/logs" -maxdepth 1 -name 'bootstrap_report_*.json' | wc -l)
    (( after_reports > before_reports ))

    [[ -s "$report_file" ]]

    if command -v python3 >/dev/null 2>&1; then
        local report_version
        report_version=$(python3 - <<'PY' "$report_file"
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as fh:
    data = json.load(fh)
print(data.get("report_version", ""))
PY
)
        [[ -n "$report_version" ]]
    fi
}

@test "T014: --dry-run 产生日志文件" {
    require_prerequisites

    run run_in_test_repo --dry-run
    [ "$status" -eq 0 ]

    local log_file
    log_file=$(find "$TEST_REPO_ROOT/logs" -maxdepth 1 -name 'bootstrap_*.log' | sort | tail -n 1)
    [[ -n "$log_file" ]] || fail "未生成预期的引导日志文件"

    [[ -s "$log_file" ]]

    run grep -F "dry-run" "$log_file"
    [ "$status" -eq 0 ]

    unset output
}

@test "T014: 非dry-run模式需要管理员权限" {
    require_prerequisites

    run run_in_test_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"管理员权限"* || "$output" == *"root"* ]]
}

@test "T014: --help 输出列出核心选项" {
    require_prerequisites

    run run_in_test_repo --help
    [ "$status" -eq 0 ]

    [[ "$output" == *"bootstrap.sh"* ]]
    [[ "$output" == *"--dry-run"* ]]
    [[ "$output" == *"--offline"* ]]
}
