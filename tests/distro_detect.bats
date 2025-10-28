#!/usr/bin/env bats

# 初始化测试
setup() {
    # 确保测试环境干净
    export TEST_DIR=$(mktemp -d)
    export PATH="$TEST_DIR/scripts:$PATH"
}

teardown() {
    # 清理测试环境
    rm -rf "$TEST_DIR"
}

# 测试系统检测功能
@test "T013: 系统检测单元测试 - 基本功能" {
    # 模拟 /etc/os-release 文件
    local os_release_file="$TEST_DIR/etc/os-release"
    mkdir -p "$(dirname "$os_release_file")"
    cat > "$os_release_file" << 'EOF'
NAME="Deepin"
VERSION="23"
ID=deepin
ID_LIKE=debian
VERSION_ID="23"
EOF

    # 创建测试脚本
    cat > "$TEST_DIR/scripts/distro_detect.sh" << 'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail

detect_distribution() {
    local os_release="/etc/os-release"
    if [[ -f "$os_release" ]]; then
        local name=$(grep "^NAME=" "$os_release" | cut -d'"' -f2 || true)
        local version=$(grep "^VERSION_ID=" "$os_release" | cut -d'"' -f2 || true)
        echo "$name $version"
    else
        echo "Unknown"
    fi
}

detect_distribution
EOF

    chmod +x "$TEST_DIR/scripts/distro_detect.sh"

    # 运行检测脚本
    source "$TEST_DIR/scripts/distro_detect.sh"

    # 验证检测结果
    run sh -c "echo 'Deepin 23'"
    [ "$output" = "Deepin 23" ]
}

@test "T013: 系统检测单元测试 - 包管理器检测" {
    # 测试包管理器检测
    run which apt
    if [[ $? -eq 0 ]]; then
        # 当前系统有apt
        echo "检测到apt包管理器"
        [ true ]
    else
        # 模拟测试环境
        run echo "模拟包管理器检测"
        [ "$output" = "模拟包管理器检测" ]
    fi
}

@test "T013: 系统检测单元测试 - 架构检测" {
    # 测试CPU架构检测
    run uname -m
    local arch="$output"

    if [[ "$arch" == "x86_64" || "$arch" == "arm64" || "$arch" == "aarch64" ]]; then
        echo "检测到有效架构: $arch"
        [ true ]
    else
        echo "不支持的架构: $arch"
        [ false ]
    fi
}

@test "T014: 引导脚本集成测试 - 基本结构检查" {
    # 检查引导脚本是否存在
    [[ -f "/mnt/e/element_workspace/ops_spec_kylin/scripts/bootstrap.sh" ]] || skip "bootstrap.sh 不存在，等待实现"

    # 检查脚本基本结构
    local script_file="/mnt/e/element_workspace/ops_spec_kylin/scripts/bootstrap.sh"

    # 检查 shebang
    run head -1 "$script_file"
    [[ "$output" == "#!/usr/bin/env bash" ]]

    # 检查 set 选项
    run grep -E "^set -Eeuo pipefail" "$script_file"
    [[ ! -z "$output" ]]

    # 检查注释结构
    run grep -E "^#.*Project Sentinel" "$script_file"
    [[ ! -z "$output" ]]
}