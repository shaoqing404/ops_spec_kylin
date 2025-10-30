#!/usr/bin/env bash
# C/C++ Toolchain Configuration - Project Sentinel
# C/C++交叉编译工具链配置管理系统
# 为国产桌面开发者发行版提供C/C++工具链和交叉编译支持

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# C/C++工具链配置
CPP_TOOLCHAIN_DIR="${CPP_TOOLCHAIN_DIR:-$HOME/.ops_spec_kylin/cpp}"
CPP_CROSS_DIR="${CPP_CROSS_DIR:-$HOME/.ops_spec_kylin/cpp/cross}"
CPP_LOG_DIR="${CPP_LOG_DIR:-$HOME/.ops_spec_kylin/cpp/logs}"
CPP_BACKUP_DIR="${CPP_BACKUP_DIR:-$HOME/.ops_spec_kylin/cpp/backups}"

# 支持的编译器版本
SUPPORTED_GCC_VERSIONS=("9" "10" "11" "12" "13" "14")
SUPPORTED_CLANG_VERSIONS=("12" "13" "14" "15" "16")

# 交叉编译目标架构
declare -A CROSS_TARGETS=(
    ["aarch64-linux-gnu"]="ARM64 Linux"
    ["arm-linux-gnueabihf"]="ARM32 Hard Float"
    ["arm-linux-gnueabi"]="ARM32 Soft Float"
    ["mips-linux-gnu"]="MIPS架构"
    ["riscv64-linux-gnu"]="RISC-V 64位"
    ["x86_64-linux-gnu"]="x86_64 Linux"
)

# 开发工具包
declare -A DEVELOPMENT_TOOLS=(
    ["build-essential"]="gcc g++ make cmake"
    ["debug-tools"]="gdb valgrind strace"
    ["static-analysis"]="cppcheck clang-analyzer"
    ["cross-aarch64"]="gcc-aarch64-linux-gnu g++-aarch64-linux-gnu"
    ["cross-arm"]="gcc-arm-linux-gnueabihf g++-arm-linux-gnueabihf"
)

# 包清单与版本要求
CPP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CPP_REPO_ROOT="$(cd "${CPP_SCRIPT_DIR}/.." && pwd)"
PACKAGE_MANIFEST_DIR="${CPP_REPO_ROOT}/configs/packages"

declare -ga MANIFEST_PACKAGES=()
declare -ga MANIFEST_SECTIONS=()
declare -g MIN_GCC_REQUIRED=""
declare -g MIN_CLANG_REQUIRED=""
declare -g MIN_CMAKE_REQUIRED=""
declare -g MIN_GDB_REQUIRED=""

ensure_jq_available() {
    if ! command -v jq >/dev/null 2>&1; then
        log_warning "jq 未安装，无法解析工具链包清单，请先安装 jq"
        return 1
    fi
    return 0
}

load_package_manifest() {
    local package_manager="$1"
    require_param "$package_manager" "包管理器名称"

    ensure_jq_available || return 1

    local manifest_file="${PACKAGE_MANIFEST_DIR}/cpp-toolchain-${package_manager}.json"
    MANIFEST_PACKAGES=()
    MANIFEST_SECTIONS=()
    MIN_GCC_REQUIRED=""
    MIN_CLANG_REQUIRED=""
    MIN_CMAKE_REQUIRED=""
    MIN_GDB_REQUIRED=""

    if [[ ! -f "$manifest_file" ]]; then
        log_warning "未找到工具链包清单: $manifest_file"
        return 1
    fi

    MIN_GCC_REQUIRED=$(jq -r '.metadata.min_versions.gcc // empty' "$manifest_file")
    MIN_CLANG_REQUIRED=$(jq -r '.metadata.min_versions.clang // empty' "$manifest_file")
    MIN_CMAKE_REQUIRED=$(jq -r '.metadata.min_versions.cmake // empty' "$manifest_file")
    MIN_GDB_REQUIRED=$(jq -r '.metadata.min_versions.gdb // empty' "$manifest_file")

    mapfile -t MANIFEST_SECTIONS < <(jq -r '.packages | keys[]' "$manifest_file")

    if [[ ${#MANIFEST_SECTIONS[@]} -eq 0 ]]; then
        log_warning "包清单中未定义任何包组: $manifest_file"
        return 1
    fi

    declare -A seen_packages=()
    for section in "${MANIFEST_SECTIONS[@]}"; do
        mapfile -t section_packages < <(jq -r ".packages.\"${section}\"[]?" "$manifest_file")
        if [[ ${#section_packages[@]} -eq 0 ]]; then
            continue
        fi
        log_debug "加载包组 ${section}: ${section_packages[*]}"
        for pkg in "${section_packages[@]}"; do
            if [[ -n "$pkg" && -z "${seen_packages[$pkg]:-}" ]]; then
                MANIFEST_PACKAGES+=("$pkg")
                seen_packages["$pkg"]=1
            fi
        done
    done

    if [[ ${#MANIFEST_PACKAGES[@]} -eq 0 ]]; then
        log_warning "包清单为空: $manifest_file"
        return 1
    fi

    log_info "已加载 ${package_manager} 包清单，共 ${#MANIFEST_PACKAGES[@]} 个包"
    return 0
}

compare_versions() {
    local version_a="$1"
    local version_b="$2"

    IFS='.' read -r -a parts_a <<< "${version_a//[^0-9.]/}"
    IFS='.' read -r -a parts_b <<< "${version_b//[^0-9.]/}"

    local length=${#parts_a[@]}
    if (( ${#parts_b[@]} > length )); then
        length=${#parts_b[@]}
    fi

    for ((i=0; i<length; i++)); do
        local a=${parts_a[i]:-0}
        local b=${parts_b[i]:-0}
        if ((10#$a > 10#$b)); then
            echo 1
            return
        elif ((10#$a < 10#$b)); then
            echo -1
            return
        fi
    done

    echo 0
}

version_ge() {
    local compare_result
    compare_result=$(compare_versions "$1" "$2")
    [[ "$compare_result" -ge 0 ]]
}

get_compiler_version() {
    local compiler="$1"

    if ! command -v "$compiler" >/dev/null 2>&1; then
        echo ""
        return 1
    fi

    case "$compiler" in
        gcc)
            "$compiler" -dumpfullversion 2>/dev/null || "$compiler" -dumpversion 2>/dev/null
            ;;
        g++)
            "$compiler" -dumpfullversion 2>/dev/null || "$compiler" -dumpversion 2>/dev/null
            ;;
        clang|clang++)
            "$compiler" --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?'
            ;;
        cmake)
            "$compiler" --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?'
            ;;
        gdb)
            "$compiler" --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?'
            ;;
        *)
            "$compiler" --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?'
            ;;
    esac
}

verify_compiler_versions() {
    local issues=0

    if [[ -n "$MIN_GCC_REQUIRED" ]]; then
        local gcc_version
        gcc_version=$(get_compiler_version "gcc")
        if [[ -z "$gcc_version" ]]; then
            log_warning "未检测到 GCC，请确认已安装"
            ((issues++))
        elif version_ge "$gcc_version" "$MIN_GCC_REQUIRED"; then
            log_success "GCC 版本满足要求: $gcc_version (>= $MIN_GCC_REQUIRED)"
        else
            log_warning "GCC 版本过低: $gcc_version (< $MIN_GCC_REQUIRED)"
            ((issues++))
        fi
    fi

    if [[ -n "$MIN_CLANG_REQUIRED" ]]; then
        local clang_version
        clang_version=$(get_compiler_version "clang")
        if [[ -z "$clang_version" ]]; then
            log_warning "未检测到 Clang，请确认已安装"
            ((issues++))
        elif version_ge "$clang_version" "$MIN_CLANG_REQUIRED"; then
            log_success "Clang 版本满足要求: $clang_version (>= $MIN_CLANG_REQUIRED)"
        else
            log_warning "Clang 版本过低: $clang_version (< $MIN_CLANG_REQUIRED)"
            ((issues++))
        fi
    fi

    if [[ -n "$MIN_CMAKE_REQUIRED" ]]; then
        local cmake_version
        cmake_version=$(get_compiler_version "cmake")
        if [[ -z "$cmake_version" ]]; then
            log_warning "未检测到 CMake，请确认已安装"
            ((issues++))
        elif version_ge "$cmake_version" "$MIN_CMAKE_REQUIRED"; then
            log_success "CMake 版本满足要求: $cmake_version (>= $MIN_CMAKE_REQUIRED)"
        else
            log_warning "CMake 版本过低: $cmake_version (< $MIN_CMAKE_REQUIRED)"
            ((issues++))
        fi
    fi

    if [[ -n "$MIN_GDB_REQUIRED" ]]; then
        local gdb_version
        gdb_version=$(get_compiler_version "gdb")
        if [[ -z "$gdb_version" ]]; then
            log_warning "未检测到 GDB，请确认已安装"
            ((issues++))
        elif version_ge "$gdb_version" "$MIN_GDB_REQUIRED"; then
            log_success "GDB 版本满足要求: $gdb_version (>= $MIN_GDB_REQUIRED)"
        else
            log_warning "GDB 版本过低: $gdb_version (< $MIN_GDB_REQUIRED)"
            ((issues++))
        fi
    fi

    if (( issues == 0 )); then
        return 0
    fi

    log_warning "部分编译器或工具未满足最低版本要求，请考虑升级"
    return 1
}

# 初始化C/C++工具链系统
init_cpp_toolchain() {
    log_info "初始化C/C++工具链系统..."

    # 创建目录结构
    create_dir "$CPP_TOOLCHAIN_DIR"
    create_dir "$CPP_CROSS_DIR"
    create_dir "$CPP_LOG_DIR"
    create_dir "$CPP_BACKUP_DIR"

    # 检测系统信息
    local system_arch
    local system_distro
    local detected_gcc
    local detected_clang

    # 检测架构
    system_arch=$(uname -m)

    # 检测发行版
    if [[ -f /etc/os-release ]]; then
        system_distro=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi

    # 检测GCC
    if command -v gcc >/dev/null 2>&1; then
        detected_gcc=$(gcc --version | head -1 | grep -o 'gcc.*[0-9]' || echo "unknown")
    fi

    # 检测Clang
    if command -v clang >/dev/null 2>&1; then
        detected_clang=$(clang --version | head -1 | grep -o 'clang.*[0-9]' || echo "unknown")
    fi

    # 保存检测结果
    export DETECTED_ARCH="$system_arch"
    export DETECTED_DISTRO="$system_distro"
    export DETECTED_GCC="$detected_gcc"
    export DETECTED_CLANG="$detected_clang"

    log_success "C/C++工具链系统初始化完成"
    log_info "检测到系统信息 - 架构: $system_arch, 发行版: $system_distro"
    if [[ -n "$detected_gcc" ]]; then
        log_info "检测到GCC编译器: $detected_gcc"
    fi
    if [[ -n "$detected_clang" ]]; then
        log_info "检测到Clang编译器: $detected_clang"
    fi

    return 0
}

# 安装基础开发工具
install_base_development_tools() {
    log_info "安装基础开发工具..."

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_warning "需要root权限安装系统工具，尝试使用用户模式"
        install_user_tools
        return $?
    fi

    # 根据发行版安装工具
    case "${DETECTED_DISTRO:-}" in
        "ubuntu"|"debian")
            install_debian_tools
            ;;
        "centos"|"fedora"|"rhel")
            install_redhat_tools
            ;;
        "opensuse"|"opensuse-leap"|"suse"|"sles")
            install_suse_tools
            ;;
        *)
            log_warning "未知发行版，尝试通用安装"
            install_generic_tools
            ;;
    esac

    return 0
}

# 安装Debian系列工具
install_debian_tools() {
    log_info "安装Debian系列开发工具..."

    local packages=()

    if load_package_manifest "apt"; then
        packages=("${MANIFEST_PACKAGES[@]}")
    else
        log_warning "使用内置包列表作为备用"
        for tool_group in "${!DEVELOPMENT_TOOLS[@]}"; do
            local tools=()
            read -r -a tools <<< "${DEVELOPMENT_TOOLS[$tool_group]}"
            packages+=("${tools[@]}")
        done
    fi

    if [[ ${#packages[@]} -eq 0 ]]; then
        log_error "未找到可安装的软件包"
        return 1
    fi

    if ! apt update >/dev/null 2>&1; then
        log_error "APT更新失败"
        return 1
    fi

    if apt install -y "${packages[@]}" >/dev/null 2>&1; then
        log_success "已安装开发工具: ${packages[*]}"
        verify_compiler_versions || true
        return 0
    else
        log_error "安装开发工具失败: ${packages[*]}"
        return 1
    fi
}

# 安装RedHat系列工具
install_redhat_tools() {
    log_info "安装RedHat系列开发工具..."

    local packages=()

    if load_package_manifest "dnf"; then
        packages=("${MANIFEST_PACKAGES[@]}")
    else
        log_warning "使用内置包列表作为备用"
        for tool_group in "${!DEVELOPMENT_TOOLS[@]}"; do
            local tools=()
            read -r -a tools <<< "${DEVELOPMENT_TOOLS[$tool_group]}"
            packages+=("${tools[@]}")
        done
    fi

    if [[ ${#packages[@]} -eq 0 ]]; then
        log_error "未找到可安装的软件包"
        return 1
    fi

    if command -v dnf >/dev/null 2>&1; then
        if dnf install -y "${packages[@]}" >/dev/null 2>&1; then
            log_success "已安装开发工具: ${packages[*]}"
            verify_compiler_versions || true
        else
            log_error "安装开发工具失败: ${packages[*]}"
            return 1
        fi
        return 0
    elif command -v yum >/dev/null 2>&1; then
        if yum install -y "${packages[@]}" >/dev/null 2>&1; then
            log_success "已安装开发工具: ${packages[*]}"
            verify_compiler_versions || true
        else
            log_error "安装开发工具失败: ${packages[*]}"
            return 1
        fi
        return 0
    else
        log_error "未找到支持的包管理器"
        return 1
    fi
}

# 安装SUSE系列工具
install_suse_tools() {
    log_info "安装SUSE系列开发工具..."

    local packages=()
    if load_package_manifest "zypper"; then
        packages=("${MANIFEST_PACKAGES[@]}")
    else
        log_warning "使用内置包列表作为备用"
        for tool_group in "${!DEVELOPMENT_TOOLS[@]}"; do
            local tools=()
            read -r -a tools <<< "${DEVELOPMENT_TOOLS[$tool_group]}"
            packages+=("${tools[@]}")
        done
    fi

    if [[ ${#packages[@]} -eq 0 ]]; then
        log_error "未找到可安装的软件包"
        return 1
    fi

    if ! command -v zypper >/dev/null 2>&1; then
        log_error "zypper 未找到，无法安装SUSE工具链"
        return 1
    fi

    if zypper --non-interactive refresh >/dev/null 2>&1 && \
       zypper --non-interactive install "${packages[@]}" >/dev/null 2>&1; then
        log_success "已安装开发工具: ${packages[*]}"
        verify_compiler_versions || true
        return 0
    else
        log_error "安装开发工具失败: ${packages[*]}"
        return 1
    fi
}

# 安装通用工具
install_generic_tools() {
    log_info "安装通用开发工具..."

    # 尝试多种包管理器
    local install_success=0

    for pm in "apt" "dnf" "yum" "zypper" "pacman"; do
        if command -v "$pm" >/dev/null 2>&1; then
            log_info "使用 $pm 包管理器安装工具"
            case "$pm" in
                "apt")
                    install_debian_tools
                    ;;
                "dnf"|"yum")
                    install_redhat_tools
                    ;;
                "zypper")
                    install_suse_tools
                    ;;
                "pacman")
                    install_arch_tools
                    ;;
            esac
            install_success=1
            break
        fi
    done

    if [[ $install_success -eq 0 ]]; then
        log_error "未找到支持的包管理器"
        return 1
    fi

    return 0
}

# 安装Arch系列工具
install_arch_tools() {
    log_info "安装Arch系列开发工具..."

    # 使用Pacman安装开发工具
    local tools=(gcc g++ make cmake gdb valgrind strace cppcheck)

    if pacman -Sy --noconfirm "${tools[@]}" >/dev/null 2>&1; then
        log_success "已安装基础开发工具: ${tools[*]}"
        return 0
    else
        log_error "Pacman工具安装失败"
        return 1
    fi
}

# 安装用户模式工具（无root权限）
install_user_tools() {
    log_info "安装用户模式开发工具..."

    # 检查和创建用户bin目录
    local user_bin="$HOME/.local/bin"
    create_dir "$user_bin"

    # 更新PATH
    export PATH="$user_bin:$PATH"

    # 安装基础工具的用户版本
    local tools_to_check=("gcc" "g++" "make" "cmake")

    for tool in "${tools_to_check[@]}"; do
        if command -v "$tool" >/dev/null 2>&1; then
            log_success "已检测到 $tool"
        else
            log_warning "$tool 未安装，建议使用系统包管理器安装"
        fi
    done

    return 0
}

# 配置交叉编译环境
configure_cross_compilation() {
    local target_arch="$1"
    local gcc_version="${2:-auto}"

    require_param "$target_arch" "目标架构"

    log_info "配置交叉编译环境: $target_arch"

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限配置交叉编译环境"
        return 1
    fi

    # 验证目标架构
    if [[ -z "${CROSS_TARGETS[$target_arch]:-}" ]]; then
        log_error "不支持的目标架构: $target_arch"
        log_info "支持的架构: ${!CROSS_TARGETS[*]}"
        return 1
    fi

    # 自动选择GCC版本
    if [[ "$gcc_version" == "auto" ]]; then
        gcc_version="${SUPPORTED_GCC_VERSIONS[-1]}"  # 使用最新版本
    fi

    # 安装交叉编译工具链
    case "${DETECTED_DISTRO:-}" in
        "ubuntu"|"debian")
            install_cross_debian "$target_arch" "$gcc_version"
            ;;
        "centos"|"fedora"|"rhel")
            install_cross_redhat "$target_arch" "$gcc_version"
            ;;
        *)
            log_error "不支持的发行版进行交叉编译配置"
            return 1
            ;;
    esac

    # 配置环境变量
    configure_cross_environment "$target_arch"

    return 0
}

# 安装Debian交叉编译工具
install_cross_debian() {
    local target_arch="$1"
    local gcc_version="$2"

    log_info "安装Debian交叉编译工具: $target_arch (GCC $gcc_version)"

    # 安装基本交叉编译工具
    local cross_tools=("$target_arch-gcc" "$target_arch-g++" "$target_arch-gdb")

    if apt install -y "${cross_tools[@]}" >/dev/null 2>&1; then
        log_success "交叉编译工具安装完成: ${cross_tools[*]}"
        return 0
    else
        log_error "交叉编译工具安装失败: ${cross_tools[*]}"
        return 1
    fi
}

# 安装RedHat交叉编译工具
install_cross_redhat() {
    local target_arch="$1"
    local gcc_version="$2"

    log_info "安装RedHat交叉编译工具: $target_arch (GCC $gcc_version)"

    if command -v dnf >/dev/null 2>&1; then
        dnf copr enable "mcronin/cross-compiler-$target_arch" >/dev/null 2>&1 || true

        local cross_tools=("gcc-toolchain-cross-$target_arch" "g++-toolchain-cross-$target_arch")

        if dnf install -y "${cross_tools[@]}" >/dev/null 2>&1; then
            log_success "交叉编译工具安装完成: ${cross_tools[*]}"
            return 0
        else
            log_error "交叉编译工具安装失败: ${cross_tools[*]}"
            return 1
        fi
    elif command -v yum >/dev/null 2>&1; then
        local cross_tools=("$target_arch-gcc" "$target_arch-g++")

        if yum install -y "${cross_tools[@]}" >/dev/null 2>&1; then
            log_success "交叉编译工具安装完成: ${cross_tools[*]}"
            return 0
        else
            log_error "交叉编译工具安装失败: ${cross_tools[*]}"
            return 1
        fi
    else
        log_error "未找到支持的包管理器"
        return 1
    fi
}

# 配置交叉编译环境变量
configure_cross_environment() {
    local target_arch="$1"

    log_info "配置交叉编译环境变量: $target_arch"

    # 创建目标架构目录
    local target_dir="$CPP_CROSS_DIR/$target_arch"
    create_dir "$target_dir"

    # 创建环境配置脚本
    cat > "$target_dir/env.sh" << EOF
# Cross-compilation environment for $target_arch
# Generated by Project Sentinel - C++ Toolchain Manager
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

# Set cross-compilation toolchain prefix
export CROSS_COMPILE=$target_arch-

# Set compiler variables
export CC=$target_arch-gcc
export CXX=$target_arch-g++
export AR=$target_arch-ar
export AS=$target_arch-as
export LD=$target_arch-ld
export STRIP=$target_arch-strip
export OBJCOPY=$target_arch-objcopy
export OBJDUMP=$target_arch-objdump
export RANLIB=$target_arch-ranlib

# Add to PATH if not already there
if [[ ":$PATH:" != *":$target_dir/bin:"* ]]; then
    export PATH="$target_dir/bin:$PATH"
fi

# Set target architecture
export TARGET_ARCH="$target_arch"

# Set sysroot (if available)
export SYSROOT="\${SYSROOT:-/}"

echo "交叉编译环境已配置: $target_arch"
echo "使用方法: source $target_dir/env.sh"
echo "编译器: \$CC, \$CXX"
echo "工具链前缀: \$CROSS_COMPILE"
EOF

    chmod +x "$target_dir/env.sh"

    # 创建编译示例
    cat > "$target_dir/example.c" << 'EOF'
#include <stdio.h>
#include <stdlib.h>

int main() {
    printf("Hello from cross-compilation!\n");
    printf("Target architecture: %s\n", getenv("TARGET_ARCH") ?: "unknown");
    return 0;
}
EOF

    cat > "$target_dir/example.cpp" << 'EOF'
#include <iostream>
#include <string>

class CrossCompileTest {
public:
    CrossCompileTest(const std::string& target) : target_(target) {}

    void printInfo() const {
        std::cout << "Cross-compilation test for: " << target_ << std::endl;
    }

private:
    std::string target_;
};

int main() {
    CrossCompileTest test("C++ Cross-compilation");
    test.printInfo();
    return 0;
}
EOF

    log_success "交叉编译环境配置完成: $target_dir"
    return 0
}

# 管理C/C++工具链
manage_cpp_toolchain() {
    local action="$1"
    local target_arch="$2"

    require_param "$action" "操作类型"

    case "$action" in
        "list-targets")
            list_cross_targets
            ;;
        "install-tools")
            install_base_development_tools
            ;;
        "configure-target")
            require_param "$target_arch" "目标架构"
            configure_cross_compilation "$target_arch"
            ;;
        "backup-config")
            backup_toolchain_config
            ;;
        "restore-config")
            restore_toolchain_config "$target_arch"
            ;;
        *)
            log_error "不支持的操作: $action"
            return 1
            ;;
    esac

    return 0
}

# 列出交叉编译目标
list_cross_targets() {
    log_info "列出支持的交叉编译目标..."

    echo "支持的交叉编译目标:"
    for target in "${!CROSS_TARGETS[@]}"; do
        echo "  $target - ${CROSS_TARGETS[$target]}"
    done

    echo ""
    echo "检测到的系统信息:"
    echo "  架构: ${DETECTED_ARCH:-unknown}"
    echo "  发行版: ${DETECTED_DISTRO:-unknown}"
    if [[ -n "${DETECTED_GCC:-}" ]]; then
        echo "  GCC: $DETECTED_GCC"
    fi
    if [[ -n "${DETECTED_CLANG:-}" ]]; then
        echo "  Clang: $DETECTED_CLANG"
    fi

    return 0
}

# 备份工具链配置
backup_toolchain_config() {
    log_info "备份工具链配置..."

    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_dir="$CPP_BACKUP_DIR/backup_$timestamp"

    create_dir "$backup_dir"

    # 备份交叉编译配置
    if [[ -d "$CPP_CROSS_DIR" ]]; then
        cp -r "$CPP_CROSS_DIR" "$backup_dir/" 2>/dev/null || true
    fi

    # 创建备份信息
    cat > "$backup_dir/backup_info.txt" << EOF
# C/C++ Toolchain Backup Information
# Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)
# System: ${DETECTED_ARCH:-unknown} architecture on ${DETECTED_DISTRO:-unknown}
# Compiler Info:
#   GCC: ${DETECTED_GCC:-unknown}
#   Clang: ${DETECTED_CLANG:-unknown}
# Backup Type: Configuration and cross-compilation setup
EOF

    log_success "工具链配置备份完成: $backup_dir"
    echo "$backup_dir"
    return 0
}

# 恢复工具链配置
restore_toolchain_config() {
    local backup_name="$1"

    require_param "$backup_name" "备份名称"

    local backup_dir="$CPP_BACKUP_DIR/$backup_name"
    if [[ ! -d "$backup_dir" ]]; then
        log_error "备份不存在: $backup_name"
        return 1
    fi

    echo "警告：此操作将恢复工具链配置！"
    read -r -p "是否继续？(y/N): " confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        log_info "操作已取消"
        return 1
    fi

    # 恢复交叉编译配置
    if [[ -d "$backup_dir/cross" ]]; then
        cp -r "$backup_dir/cross"/* "$CPP_CROSS_DIR/" 2>/dev/null || {
            log_error "交叉编译配置恢复失败"
            return 1
        }
        log_success "交叉编译配置恢复完成"
    else
        log_warning "没有找到交叉编译配置"
    fi

    # 恢复环境变量配置
    if [[ -f "$backup_dir/env_vars.sh" ]]; then
        cp "$backup_dir/env_vars.sh" "$CPP_TOOLCHAIN_DIR/" 2>/dev/null || true
    fi

    log_success "工具链配置恢复完成: $backup_name"
    return 0
}

# 创建C/C++配置模板
create_cpp_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "cross-compilation")
            template_content='{
  "template": {
    "name": "Cross-compilation Configuration",
    "version": "1.0.0",
    "description": "交叉编译环境配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "supported_architectures": ["aarch64-linux-gnu", "arm-linux-gnueabihf", "arm-linux-gnueabi", "riscv64-linux-gnu"]
    },
    "environment": {
      "toolchain_prefix": "auto",
      "gcc_version": "latest",
      "sysroot": "/",
      "cross_compile_path": "/usr/bin"
    },
    "supported_targets": {
      "aarch64-linux-gnu": "ARM64 64位 Linux",
      "arm-linux-gnueabihf": "ARM32 硬浮点 Linux",
      "arm-linux-gnueabi": "ARM32 软浮点 Linux",
      "riscv64-linux-gnu": "RISC-V 64位 Linux"
    },
    "dependencies": {
      "required_packages": [
        "gcc-toolchain-cross-aarch64",
        "g++-toolchain-cross-aarch64",
        "binutils-aarch64-linux-gnu"
      ],
      "optional_packages": [
        "gdb-aarch64-linux-gnu",
        "valgrind-aarch64"
      ]
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "embedded-development")
            template_content='{
  "template": {
    "name": "Embedded Development Configuration",
    "version": "1.0.0",
    "description": "嵌入式开发环境配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "embedded",
      "supported_architectures": ["arm-linux-gnueabihf", "riscv64-linux-gnu"]
    },
    "development_environment": {
      "compiler": "gcc",
      "optimization": "size",
      "floating_point": "hard",
      "target_cpu": "auto-detect"
    },
    "toolchain_components": {
      "compiler": "gcc-embedded",
      "linker": "ld-embedded",
      "debugger": "gdb-embedded"
    },
    "build_systems": {
      "cmake": true,
      "make": true,
      "autotools": false
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "performance-optimization")
            template_content='{
  "template": {
    "name": "Performance Optimization Configuration",
    "version": "1.0.0",
    "description": "性能优化开发环境配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "supported_compilers": ["gcc", "clang"]
    },
    "compiler_settings": {
      "gcc": {
        "optimization_level": "-O3",
        "vectorization": true,
        "link_time_optimization": true
      },
      "clang": {
        "optimization_level": "-O3",
        "vectorization": true,
        "link_time_optimization": true
      }
    },
    "profiling_tools": {
      "perf": true,
      "valgrind": true,
      "google_perf_tools": false
    },
    "location": "'$output_path'"
  }
}'
            ;;
        *)
            log_error "未知的模板类型: $template_type"
            return 1
            ;;
    esac

    if write_config "$output_path" "$template_content"; then
        log_success "C/C++配置模板创建成功: $output_path"
        return 0
    else
        log_error "C/C++配置模板创建失败: $output_path"
        return 1
    fi
}

# 生成C/C++工具链报告
generate_cpp_report() {
    local report_file="${1:-$CPP_LOG_DIR/cpp_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    local total_targets=0
    local total_backups=0
    local detected_compilers=""

    # 统计交叉编译目标数量
    if [[ -d "$CPP_CROSS_DIR" ]]; then
        total_targets=$(find "$CPP_CROSS_DIR" -type d -name "*" ! -name "$(basename "$CPP_CROSS_DIR")" | wc -l)
    fi

    # 统计备份数量
    if [[ -d "$CPP_BACKUP_DIR" ]]; then
        total_backups=$(find "$CPP_BACKUP_DIR" -type d -name "backup_*" | wc -l)
    fi

    # 检测编译器
    local compilers=()
    if [[ -n "${DETECTED_GCC:-}" ]]; then
        compilers+=("GCC: ${DETECTED_GCC}")
    fi
    if [[ -n "${DETECTED_CLANG:-}" ]]; then
        compilers+=("Clang: ${DETECTED_CLANG}")
    fi
    detected_compilers=$(printf '%s\n' "${compilers[@]}" | jq -R . | jq -s .)

    local report_content
    report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "cpp_toolchain": {
      "system_info": {
        "architecture": "${DETECTED_ARCH:-unknown}",
        "distribution": "${DETECTED_DISTRO:-unknown}",
        "detected_compilers": $detected_compilers,
        "supported_gcc_versions": $(printf '%s\n' "${SUPPORTED_GCC_VERSIONS[@]}" | jq -R . | jq -s .),
        "supported_clang_versions": $(printf '%s\n' "${SUPPORTED_CLANG_VERSIONS[@]}" | jq -R . | jq -s .)
      },
      "cross_compilation": {
        "total_targets": $total_targets,
        "supported_targets": $(printf '%s\n' "${!CROSS_TARGETS[@]}" | jq -R . | jq -s .),
        "target_descriptions": {
$(printf '%s\n' "${CROSS_TARGETS[@]}" | sed 's/^/          "/;s/$/",/' | paste <(printf '%s\n' "${!CROSS_TARGETS[@]}" | sed 's/^/          "/') -d, | head -n -1)
$(printf '%s\n' "${CROSS_TARGETS[@]}" | sed 's/^/          "/;s/$/",/' | paste <(printf '%s\n' "${!CROSS_TARGETS[@]}" | sed 's/^/          "/') -d, | tail -n 1 | sed 's/,$//')
        }
      }
    },
    "statistics": {
      "total_backups": $total_backups,
      "log_files": $(find "$CPP_LOG_DIR" -name "*.log" 2>/dev/null | wc -l),
      "config_templates": $(find "$CPP_TOOLCHAIN_DIR" -name "*.json" 2>/dev/null | wc -l)
    },
    "locations": {
      "toolchain_dir": "$CPP_TOOLCHAIN_DIR",
      "cross_dir": "$CPP_CROSS_DIR",
      "log_dir": "$CPP_LOG_DIR",
      "backup_dir": "$CPP_BACKUP_DIR"
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "C/C++工具链报告生成成功: $report_file"

    # 格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示C/C++工具链系统信息
main() {
    echo "C/C++工具链配置系统初始化完成"
    echo "功能包括:"
    echo "  - 基础开发工具安装"
    echo "  - 交叉编译环境配置"
    echo "  - 支持多种架构 (ARM, RISC-V, MIPS)"
    echo "  - 环境变量自动配置"
    echo "  - 工具链配置备份与恢复"
    echo "  - 开发环境报告生成"
    echo ""
    echo "支持的交叉编译目标:"
    for target in "${!CROSS_TARGETS[@]}"; do
        echo "  - $target: ${CROSS_TARGETS[$target]}"
    done
    echo ""
    echo "支持的编译器版本:"
    echo "  GCC: ${SUPPORTED_GCC_VERSIONS[*]}"
    echo "  Clang: ${SUPPORTED_CLANG_VERSIONS[*]}"
}

# 参数解析（主要用于测试和调试）
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    if [[ $# -gt 0 ]]; then
        case "$1" in
            --init)
                init_cpp_toolchain
                exit $?
                ;;
            --manage)
                require_param "${2:-}" "操作类型"
                manage_cpp_toolchain "$2" "${3:-}"
                exit $?
                ;;
            --cross-compile)
                require_param "${2:-}" "目标架构"
                configure_cross_compilation "$2" "${3:-auto}"
                exit $?
                ;;
            --template)
                require_param "${2:-}" "模板类型"
                require_param "${3:-}" "输出路径"
                create_cpp_config_template "$2" "$3"
                exit $?
                ;;
            --report)
                generate_cpp_report "$2"
                exit $?
                ;;
            --help|-h)
                echo "用法: $0 [选项]"
                echo "选项:"
                echo "  --init                      初始化C/C++工具链系统"
                echo "  --manage ACTION [TARGET]    管理工具链 (list-targets|install-tools|configure-target|backup-config|restore-config)"
                echo "  --cross-compile TARGET [GCC_VER]  配置交叉编译环境"
                echo "  --template TYPE PATH        创建配置模板"
                echo "  --report [FILE]             生成工具链报告"
                echo "  --help, -h                  显示帮助"
                exit 0
                ;;
            *)
                error_exit "未知参数: ${1:-}"
                ;;
        esac
    else
        init_cpp_toolchain
        main
    fi
fi
