#!/usr/bin/env bats

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    TMP_STATE_DIR="$(mktemp -d)"
    export REPO_ROOT
    export STATE_TRACKER_DIR="$TMP_STATE_DIR"
    export STATE_TRACKER_FILE="$TMP_STATE_DIR/steps.json"
    export PATH="$REPO_ROOT/scripts:$PATH"
    source "$REPO_ROOT/scripts/state_tracker.sh"
}

teardown() {
    rm -rf "$TMP_STATE_DIR"
}

@test "初始状态为空" {
    run state_tracker_list
    [ "$status" -eq 0 ]
    [[ "$output" == *'"steps": {}'* ]]
}

@test "标记步骤完成后可查询" {
    state_tracker_mark_completed "example_step" "示例描述"
    run state_tracker_is_completed "example_step"
    [ "$status" -eq 0 ]

    run state_tracker_status "example_step"
    [ "$status" -eq 0 ]
    [[ "$output" == *'"completed": true'* ]]
    [[ "$output" == *'"description": "示例描述"'* ]]
}

@test "清除步骤后状态恢复" {
    state_tracker_mark_completed "temp_step"
    state_tracker_clear "temp_step"
    run state_tracker_is_completed "temp_step"
    [ "$status" -ne 0 ]
}
