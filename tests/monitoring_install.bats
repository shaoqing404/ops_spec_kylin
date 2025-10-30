#!/usr/bin/env bats

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    TMP_WORKDIR="$(mktemp -d)"
    export TMP_WORKDIR
    STUB_BIN="$TMP_WORKDIR/bin"
    mkdir -p "$STUB_BIN"
    export PATH="$STUB_BIN:$PATH"

    cat > "$STUB_BIN/apt-get" <<'EOF'
#!/usr/bin/env bash
echo "apt-get $*" >> "$TMP_WORKDIR/apt.log"
EOF
    chmod +x "$STUB_BIN/apt-get"

    cat > "$TMP_WORKDIR/monitoring.json" <<'EOF'
{
  "packages": {
    "apt-get": [
      "htop",
      "nethogs"
    ]
  },
  "optional_packages": {
    "apt-get": [
      "glances"
    ]
  },
  "binary_checks": [
    "htop"
  ]
}
EOF
}

teardown() {
    rm -rf "$TMP_WORKDIR"
}

@test "监控工具安装执行dry-run" {
    MONITORING_CONFIG_PATH="$TMP_WORKDIR/monitoring.json" run "$REPO_ROOT/scripts/monitoring.sh" --install --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"[dry-run] apt-get install htop nethogs"* ]]
}

@test "监控工具状态检查返回缺失" {
    MONITORING_CONFIG_PATH="$TMP_WORKDIR/monitoring.json" run "$REPO_ROOT/scripts/monitoring.sh" --status
    [ "$status" -eq 1 ]
    [[ "$output" == *"htop 未找到"* ]]
}
