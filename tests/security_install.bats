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

    cat > "$STUB_BIN/systemctl" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
    chmod +x "$STUB_BIN/systemctl"

    cat > "$TMP_WORKDIR/security.json" <<'EOF'
{
  "packages": {
    "apt-get": [
      "clamav",
      "clamav-daemon"
    ]
  },
  "services": {
    "clamav_daemon": [
      "clamav-daemon"
    ]
  },
  "binary_checks": [
    "clamscan"
  ]
}
EOF
}

teardown() {
    rm -rf "$TMP_WORKDIR"
}

@test "ClamAV 安装执行 dry-run" {
    SECURITY_CONFIG_PATH="$TMP_WORKDIR/security.json" run "$REPO_ROOT/scripts/clamav_setup.sh" --install --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"[dry-run] 安装命令: apt-get install clamav clamav-daemon"* ]]
}

@test "ClamAV 状态检测在缺少命令时失败" {
    SECURITY_CONFIG_PATH="$TMP_WORKDIR/security.json" run "$REPO_ROOT/scripts/clamav_setup.sh" --status
    [ "$status" -eq 1 ]
    [[ "$output" == *"clamscan 未找到"* ]]
}
