#!/usr/bin/env bash
# Development Tools Installation Script
# 安装开发所需的工具：shellcheck、bats-core、jq

set -Eeuo pipefail

echo "🔍 检测开发工具安装状态..."

# 检查是否已有管理员权限
if [[ $EUID -eq 0 ]]; then
    SUDO=""
else
    SUDO="sudo"
fi

# 安装 shellcheck
if ! command -v shellcheck &> /dev/null; then
    echo "📦 安装 shellcheck..."
    $SUDO apt update
    $SUDO apt install -y shellcheck
    echo "✅ shellcheck 安装完成"
else
    echo "✅ shellcheck 已安装"
fi

# 安装 bats-core
if ! command -v bats &> /dev/null; then
    echo "📦 安装 bats-core..."
    $SUDO apt update
    $SUDO apt install -y bats-core
    echo "✅ bats-core 安装完成"
else
    echo "✅ bats-core 已安装"
fi

# 检查 jq
if command -v jq &> /dev/null; then
    echo "✅ jq 已安装"
else
    echo "📦 安装 jq..."
    $SUDO apt update
    $SUDO apt install -y jq
    echo "✅ jq 安装完成"
fi

# 验证安装
echo "🔍 验证工具版本..."
echo "shellcheck: $(shellcheck --version | head -1)"
echo "bats: $(bats --version)"
echo "jq: $(jq --version)"

echo "🎉 开发工具安装完成！"