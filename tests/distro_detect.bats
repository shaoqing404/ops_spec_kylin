#!/usr/bin/env bats

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    SCRIPT_PATH="$REPO_ROOT/scripts/distro_detect.sh"
    TEST_TMPDIR=$(mktemp -d)
    export REPO_ROOT SCRIPT_PATH TEST_TMPDIR
}

teardown() {
    rm -rf "$TEST_TMPDIR"
}

require_prerequisites() {
    if [[ ! -x "$SCRIPT_PATH" ]]; then
        skip "目标脚本未就绪: $SCRIPT_PATH"
    fi

    if ! command -v python3 >/dev/null 2>&1; then
        skip "缺少JSON解析依赖: python3"
    fi
}

parse_json_field() {
    local key="$1"
    local json_payload="${2:-$output}"
    export JSON_INPUT="$json_payload"
    python3 - <<'PY' "$key"
import json
import os
import sys

json_payload = os.environ.get("JSON_INPUT", "")
data = json.loads(json_payload)
print(data.get(sys.argv[1], ""))
PY
}

@test "T013: Deepin发行版检测输出符合JSON规范" {
    require_prerequisites

    local os_release_file="$TEST_TMPDIR/os-release"
    cat > "$os_release_file" <<'EOF'
NAME="Deepin"
VERSION="23"
ID=deepin
ID_LIKE=debian
VERSION_ID="23"
VERSION_CODENAME="apricot"
EOF

    run "$SCRIPT_PATH" --format json --os-release "$os_release_file"
    [ "$status" -eq 0 ]

    local distribution
    distribution=$(parse_json_field "distribution")
    [ "$distribution" = "deepin" ]

    local version
    version=$(parse_json_field "version")
    [ "$version" = "23" ]

    local package_manager
    package_manager=$(parse_json_field "package_manager")
    [ "$package_manager" = "apt" ]

    local arch_expected
    arch_expected=$(uname -m)

    local architecture
    architecture=$(parse_json_field "architecture")
    [ "$architecture" = "$arch_expected" ]

    local codename
    codename=$(parse_json_field "codename")
    [ "$codename" = "apricot" ]
}

@test "T013: 基于RHEL系发行版映射到dnf包管理器" {
    require_prerequisites

    local os_release_file="$TEST_TMPDIR/rocky-os-release"
    cat > "$os_release_file" <<'EOF'
NAME="Rocky Linux"
VERSION="8.8 (Green Obsidian)"
ID=rocky
ID_LIKE="rhel centos fedora"
VERSION_ID="8.8"
EOF

    run "$SCRIPT_PATH" --format json --os-release "$os_release_file"
    [ "$status" -eq 0 ]

    local distribution
    distribution=$(parse_json_field "distribution")
    [ "$distribution" = "rocky" ]

    local version
    version=$(parse_json_field "version")
    [ "$version" = "8.8" ]

    local package_manager
    package_manager=$(parse_json_field "package_manager")
    [ "$package_manager" = "dnf" ]
}

@test "T013: 基于SUSE系发行版映射到zypper包管理器" {
    require_prerequisites

    local os_release_file="$TEST_TMPDIR/opensuse-os-release"
    cat > "$os_release_file" <<'EOF'
NAME="openSUSE Leap"
VERSION="15.5"
ID="opensuse-leap"
ID_LIKE="suse opensuse"
VERSION_ID="15.5"
EOF

    run "$SCRIPT_PATH" --format json --os-release "$os_release_file"
    [ "$status" -eq 0 ]

    local distribution
    distribution=$(parse_json_field "distribution")
    [ "$distribution" = "opensuse-leap" ]

    local package_manager
    package_manager=$(parse_json_field "package_manager")
    [ "$package_manager" = "zypper" ]
}

@test "T013: 文本格式输出包含关键信息" {
    require_prerequisites

    local os_release_file="$TEST_TMPDIR/text-format-os-release"
    cat > "$os_release_file" <<'EOF'
NAME="Ubuntu"
VERSION="22.04.3 LTS (Jammy Jellyfish)"
ID=ubuntu
ID_LIKE=debian
VERSION_ID="22.04"
EOF

    run "$SCRIPT_PATH" --format text --os-release "$os_release_file"
    [ "$status" -eq 0 ]

    [[ "$output" == *"Ubuntu"* ]]
    [[ "$output" == *"22.04"* ]]
    [[ "$output" == *"apt"* ]]

    local arch_expected
    arch_expected=$(uname -m)
    [[ "$output" == *"$arch_expected"* ]]
}

@test "T013: --output参数生成文件并保持JSON结构" {
    require_prerequisites

    local os_release_file="$TEST_TMPDIR/output-os-release"
    cat > "$os_release_file" <<'EOF'
NAME="Kylin"
VERSION="V10"
ID=kylin
ID_LIKE="ubuntu debian"
VERSION_ID="10.1"
EOF

    local output_file="$TEST_TMPDIR/system-info.json"

    run "$SCRIPT_PATH" --format json --os-release "$os_release_file" --output "$output_file"
    [ "$status" -eq 0 ]
    [[ -f "$output_file" ]]

    local package_manager
    package_manager=$(parse_json_field "package_manager" "$(cat "$output_file")")
    [ "$package_manager" = "apt" ]
}

@test "T013: 缺失os-release文件时返回错误" {
    require_prerequisites

    local missing_file="$TEST_TMPDIR/does-not-exist"
    run "$SCRIPT_PATH" --format json --os-release "$missing_file"
    [ "$status" -ne 0 ]
    [[ "$output" == *"error"* || "$output" == *"错误"* ]]
}
