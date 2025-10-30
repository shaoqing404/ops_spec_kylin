#!/usr/bin/env bats

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    TMP_WORKDIR="$(mktemp -d)"
    STUB_BIN="$TMP_WORKDIR/bin"
    mkdir -p "$STUB_BIN"

    export TMP_WORKDIR
    export PATH="$STUB_BIN:$PATH"

    cat > "$STUB_BIN/apt" <<'EOF'
#!/usr/bin/env bash
echo "$@" >> "$TMP_WORKDIR/apt_calls.log"
exit 0
EOF

    cat > "$STUB_BIN/dnf" <<'EOF'
#!/usr/bin/env bash
echo "$@" >> "$TMP_WORKDIR/dnf_calls.log"
exit 0
EOF

    cat > "$STUB_BIN/yum" <<'EOF'
#!/usr/bin/env bash
echo "$@" >> "$TMP_WORKDIR/yum_calls.log"
exit 0
EOF

    cat > "$STUB_BIN/zypper" <<'EOF'
#!/usr/bin/env bash
echo "$@" >> "$TMP_WORKDIR/zypper_calls.log"
exit 0
EOF

    chmod +x "$STUB_BIN"/apt "$STUB_BIN"/dnf "$STUB_BIN"/yum "$STUB_BIN"/zypper

    # 通过source加载脚本（不会执行结尾的case）
    source "$REPO_ROOT/scripts/cpp_toolchain.sh"
}

teardown() {
    rm -rf "$TMP_WORKDIR"
}

@test "APT 包清单被正确加载并用于安装" {
    export DETECTED_DISTRO="ubuntu"
    load_package_manifest "apt"
    status=$?
    [ "$status" -eq 0 ]
    [ "${#MANIFEST_PACKAGES[@]}" -gt 0 ]

    install_debian_tools
    status=$?
    [ "$status" -eq 0 ]

    run cat "$TMP_WORKDIR/apt_calls.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"install -y"* ]]
    [[ "$output" == *"build-essential"* ]]
    [[ "$output" == *"gdb"* ]]
}

@test "DNF 包清单在缺少 dnf 时退化为 yum" {
    rm -f "$STUB_BIN/dnf"
    export DETECTED_DISTRO="rhel"

    install_redhat_tools
    status=$?
    [ "$status" -eq 0 ]

    run cat "$TMP_WORKDIR/yum_calls.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"install -y"* ]]
    [[ "$output" == *"gcc-c++"* ]]
}
