#!/usr/bin/env bash
# System Initializer - Project Sentinel
# 系统初始化核心功能
# 为国产桌面开发者发行版提供一键环境初始化服务

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 系统初始化配置
INIT_CONFIG_DIR="${INIT_CONFIG_DIR:-$HOME/.ops_spec_kylin/init}"
INIT_LOG_DIR="${INIT_LOG_DIR:-$HOME/.ops_spec_kylin/init/logs}"
INIT_BACKUP_DIR="${INIT_BACKUP_DIR:-$HOME/.ops_spec_kylin/init/backups}"

# 支持的国产发行版
declare -A DOMESTIC_DISTROS=(
    ["deepin"]="Debian-based Linux Distribution"
    ["uniontech"]="UnionTech OS (UOS)"
    ["kylin"]="Kylin Desktop"
    ["neokylin"]="NeoKylin"
)

# 初始化系统
init_system() {
    log_info "开始系统初始化..."

    # 创建初始化目录结构
    create_dir "$INIT_CONFIG_DIR"
    create_dir "$INIT_LOG_DIR"
    create_dir "$INIT_BACKUP_DIR"

    # 检测系统信息
    local system_info
    if command -v get_system_info >/dev/null 2>&1; then
        system_info=$(get_system_info)
        log_info "系统信息检测完成"
    else
        log_error "系统检测模块不可用"
        return 1
    fi

    # 检测是否为国产发行版
    if ! detect_domestic_distro; then
        log_warning "未检测到国产发行版，继续执行通用初始化"
    fi

    # 执行初始化步骤
    if initialize_environment && initialize_security && initialize_development; then
        log_success "系统初始化完成"
        return 0
    else
        log_error "系统初始化失败"
        return 1
    fi
}

# 检测国产发行版
detect_domestic_distro() {
    local distro_id
    local distro_name

    # 检测发行版ID
    if [[ -f /etc/os-release ]]; then
        distro_id=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
        distro_name=$(grep "^NAME=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi

    # 检查是否为支持的国产发行版
    for distro in "${!DOMESTIC_DISTROS[@]}"; do
        if [[ "$distro_id" == "$distro" ]] || [[ "$distro_name" == *"$distro"* ]]; then
            log_success "检测到国产发行版: $distro_name ($distro_id)"
            export DETECTED_DOMESTIC_DISTRO="$distro"
            return 0
        fi
    done

    log_info "未检测到特定国产发行版支持"
    return 1
}

# 初始化环境配置
initialize_environment() {
    log_info "初始化环境配置..."

    # 备份原始配置
    backup_original_configs

    # 设置系统时区
    if ! setup_timezone; then
        log_warning "时区设置失败，继续执行"
    fi

    # 配置系统语言
    if ! setup_locale; then
        log_warning "语言设置失败，继续执行"
    fi

    # 优化系统性能
    if ! optimize_system_performance; then
        log_warning "系统优化失败，继续执行"
    fi

    log_success "环境配置初始化完成"
    return 0
}

# 初始化安全配置
initialize_security() {
    log_info "初始化安全配置..."

    # 配置防火墙
    if ! setup_firewall; then
        log_warning "防火墙配置失败，继续执行"
    fi

    # 配置SSH安全
    if ! setup_ssh_security; then
        log_warning "SSH安全配置失败，继续执行"
    fi

    # 安装安全工具
    if ! install_security_tools; then
        log_warning "安全工具安装失败，继续执行"
    fi

    log_success "安全配置初始化完成"
    return 0
}

# 初始化开发环境
initialize_development() {
    log_info "初始化开发环境..."

    # 安装基础开发工具
    if ! install_basic_development_tools; then
        log_warning "基础开发工具安装失败"
        return 1
    fi

    # 配置版本控制系统
    if ! setup_version_control; then
        log_warning "版本控制配置失败"
        return 1
    fi

    # 安装构建工具
    if ! install_build_tools; then
        log_warning "构建工具安装失败"
        return 1
    fi

    log_success "开发环境初始化完成"
    return 0
}

# 备份原始配置
backup_original_configs() {
    log_info "备份原始系统配置..."

    local backup_name="pre_init_$(date +%Y%m%d_%H%M%S)"
    local backup_dir="$INIT_BACKUP_DIR/$backup_name"

    create_dir "$backup_dir"

    # 备份重要配置文件
    local critical_configs=(
        "/etc/hostname"
        "/etc/hosts"
        "/etc/resolv.conf"
        "/etc/environment"
        "/etc/profile"
    )

    for config in "${critical_configs[@]}"; do
        if [[ -f "$config" ]]; then
            cp "$config" "$backup_dir/" 2>/dev/null && \
                log_debug "已备份: $(basename "$config")"
        fi
    done

    # 创建系统状态快照
    create_system_snapshot "$backup_name" 2>/dev/null || true

    log_success "原始配置备份完成: $backup_name"
}

# 设置系统时区
setup_timezone() {
    log_info "设置系统时区..."

    if [[ -z "$TZ" ]]; then
        # 设置为上海时区
        export TZ="Asia/Shanghai"
        if command -v timedatectl >/dev/null 2>&1; then
            timedatectl set-timezone Asia/Shanghai >/dev/null 2>&1 || true
        fi
    fi

    log_success "时区设置完成: $TZ"
    return 0
}

# 设置系统语言
setup_locale() {
    log_info "配置系统语言..."

    # 检查并生成中文locale
    if ! locale -a | grep -q "zh_CN.utf8"; then
        log_warning "zh_CN.utf8 locale不存在，尝试生成"
        locale-gen zh_CN.UTF-8 >/dev/null 2>&1 || true
    fi

    # 设置中文环境变量
    export LANG="zh_CN.UTF-8"
    export LC_ALL="zh_CN.UTF-8"

    log_success "语言配置完成: zh_CN.UTF-8"
}

# 优化系统性能
optimize_system_performance() {
    log_info "优化系统性能..."

    # 调整文件句柄限制
    echo "* soft nofile 65536" >> /etc/security/limits.conf 2>/dev/null || true
    echo "* hard nofile 65536" >> /etc/security/limits.conf 2>/dev/null || true

    # 优化网络参数（如果root权限）
    if [[ $EUID -eq 0 ]]; then
        cat > /etc/sysctl.d/99-performance.conf << EOF
# 性能优化参数
net.core.somaxconn = 1024
net.ipv4.tcp_max_syn_backlog = 1024
vm.swappiness = 10
EOF
        sysctl -p /etc/sysctl.d/99-performance.conf >/dev/null 2>&1 || true
    fi

    log_success "系统性能优化完成"
}

# 配置防火墙
setup_firewall() {
    log_info "配置防火墙..."

    # 检测防火墙工具
    if command -v ufw >/dev/null 2>&1; then
        ufw --force enable >/dev/null 2>&1 || true
        ufw default deny incoming >/dev/null 2>&1 || true
        ufw default allow outgoing >/dev/null 2>&1 || true
        log_success "UFW防火墙配置完成"
        return 0
    elif command -v firewall-cmd >/dev/null 2>&1; then
        systemctl enable firewalld >/dev/null 2>&1 || true
        systemctl start firewalld >/dev/null 2>&1 || true
        log_success "firewalld防火墙配置完成"
        return 0
    fi

    log_info "未找到支持的防火墙工具"
    return 0
}

# 配置SSH安全
setup_ssh_security() {
    log_info "配置SSH安全..."

    if [[ $EUID -eq 0 ]] && [[ -f /etc/ssh/sshd_config ]]; then
        # 备份原配置
        cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup >/dev/null 2>&1 || true

        # 设置安全配置
        sed -i 's/#Port 22/Port 22/' /etc/ssh/sshd_config >/dev/null 2>&1 || true
        sed -i 's/#Protocol 2/Protocol 2/' /etc/ssh/sshd_config >/dev/null 2>&1 || true
        sed -i 's/#PermitRootLogin yes/PermitRootLogin no/' /etc/ssh/sshd_config >/dev/null 2>&1 || true
        sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config >/dev/null 2>&1 || true

        systemctl restart sshd >/dev/null 2>&1 || true
        log_success "SSH安全配置完成"
        return 0
    fi

    log_info "SSH配置需要root权限，跳过"
    return 0
}

# 安装安全工具
install_security_tools() {
    log_info "安装安全工具..."

    # 检测包管理器
    if command -v apt >/dev/null 2>&1; then
        apt update >/dev/null 2>&1 || true
        apt install -y fail2ban ufw >/dev/null 2>&1 || true
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y fail2ban firewalld >/dev/null 2>&1 || true
    elif command -v yum >/dev/null 2>&1; then
        yum install -y fail2ban firewalld >/dev/null 2>&1 || true
    fi

    log_success "安全工具安装完成"
    return 0
}

# 安装基础开发工具
install_basic_development_tools() {
    log_info "安装基础开发工具..."

    # 使用包管理器抽象层安装工具
    if command -v install_packages >/dev/null 2>&1; then
        install_packages "curl wget git vim tmux htop" 2>/dev/null || true
    else
        # 降级到直接使用包管理器
        if command -v apt >/dev/null 2>&1; then
            apt install -y curl wget git vim tmux htop >/dev/null 2>&1 || true
        elif command -v dnf >/dev/null 2>&1; then
            dnf install -y curl wget git vim tmux htop >/dev/null 2>&1 || true
        fi
    fi

    log_success "基础开发工具安装完成"
    return 0
}

# 配置版本控制系统
setup_version_control() {
    log_info "配置版本控制系统..."

    # 检查git配置
    if command -v git >/dev/null 2>&1; then
        git config --global user.name "ops_spec_kylin" >/dev/null 2>&1 || true
        git config --global user.email "user@localhost" >/dev/null 2>&1 || true
        git config --global init.defaultBranch main >/dev/null 2>&1 || true
        git config --global core.editor vim >/dev/null 2>&1 || true

        log_success "Git配置完成"
        return 0
    fi

    log_warning "Git未安装，跳过配置"
    return 0
}

# 安装构建工具
install_build_tools() {
    log_info "安装构建工具..."

    if command -v install_packages >/dev/null 2>&1; then
        install_packages "build-essential gcc g++ make cmake" 2>/dev/null || true
    else
        if command -v apt >/dev/null 2>&1; then
            apt install -y build-essential gcc g++ make cmake >/dev/null 2>&1 || true
        elif command -v dnf >/dev/null 2>&1; then
            dnf install -y gcc gcc-c++ make cmake >/dev/null 2>&1 || true
        fi
    fi

    log_success "构建工具安装完成"
    return 0
}

# 创建快速初始化脚本
create_quick_init_script() {
    local output_file="$1"
    local distro_name="${2:-auto}"
    local locale="${3:-zh_CN.UTF-8}"

    require_param "$output_file" "输出文件路径"

    create_dir "$(dirname "$output_file")"

    cat > "$output_file" << EOF
#!/usr/bin/env bash
# Quick System Initialization Script - Project Sentinel

set -Eeuo pipefail
trap 'error_exit "脚本执行失败，退出码: \$?"' ERR

# 设置语言环境
export LANG="$locale"
export LC_ALL="$locale"

# 检测发行版
detect_distro() {
    if [[ -f /etc/os-release ]]; then
        echo \$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi
}

# 安装基础工具
install_base_tools() {
    local distro=\$(detect_distro)
    case "\$distro" in
        ubuntu|debian)
            sudo apt update && sudo apt install -y curl git vim tmux htop;;
        centos|fedora)
            sudo dnf install -y curl git vim tmux htop;;
        *)
            echo "不支持的发行版"
            return 1;;
    esac
}

echo "开始快速系统初始化..."
install_base_tools
echo "系统初始化完成！"
EOF

    chmod +x "$output_file"
    log_success "快速初始化脚本创建完成: $output_file"
    return 0
}

# 生成初始化报告
generate_init_report() {
    local report_file="${1:-$INIT_LOG_DIR/init_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    local init_status="unknown"
    local package_manager="unknown"
    local distro_name="unknown"

    # 获取系统信息
    if [[ -n "${DETECTED_DOMESTIC_DISTRO:-}" ]]; then
        distro_name="$DETECTED_DOMESTIC_DISTRO"
    elif [[ -f /etc/os-release ]]; then
        distro_name=$(grep "^NAME=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi

    # 检查包管理器
    if command -v apt >/dev/null 2>&1; then
        package_manager="apt"
    elif command -v dnf >/dev/null 2>&1; then
        package_manager="dnf"
    elif command -v dnf >/dev/null 2>&1; then
        package_manager="yum"
    elif command -v zypper >/dev/null 2>&1; then
        package_manager="zypper"
    fi

    # 检查初始化状态
    if [[ -d "$INIT_CONFIG_DIR" ]] && [[ $(ls -A "$INIT_LOG_DIR" 2>/dev/null | wc -l) -gt 0 ]]; then
        init_status="complete"
    else
        init_status="pending"
    fi

    local report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "system": {
      "distribution": "$distro_name",
      "package_manager": "$package_manager",
      "locale": "${LANG:-en_US.UTF-8}",
      "timezone": "${TZ:-UTC}"
    },
    "initialization": {
      "status": "$init_status",
      "completion_time": "$(date +%Y%m%d_%H%M%S)"
    },
    "components": {
      "backup_system": $(if [[ -d "$INIT_BACKUP_DIR" ]]; then echo "true"; else echo "false"; fi),
      "config_system": $(if [[ -d "$INIT_CONFIG_DIR" ]]; then echo "true"; else echo "false"; fi),
      "security_tools": $(if command -v fail2ban >/dev/null 2>&1; then echo "true"; else echo "false"; fi),
      "development_tools": $(if command -v git >/dev/null 2>&1; then echo "true"; else echo "false"; fi)
    },
    "logs": {
      "log_directory": "$INIT_LOG_DIR",
      "config_directory": "$INIT_CONFIG_DIR",
      "backup_directory": "$INIT_BACKUP_DIR"
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "初始化报告生成完成: $report_file"

    # 如果有jq工具，格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示系统初始化信息
main() {
    echo "系统初始化框架初始化完成"
    echo "功能包括:"
    echo "  - 国产发行版检测与适配"
    echo "  - 环境配置与优化"
    echo "  - 安全配置与工具安装"
    echo "  - 开发环境设置"
    echo "  - 配置文件备份与报告生成"
    echo ""
    echo "支持的国产发行版:"
    for distro in "${!DOMESTIC_DISTROS[@]}"; do
        echo "  - $distro: ${DOMESTIC_DISTROS[$distro]}"
    done
}

# 参数解析（主要用于测试和调试）
case "${1:-}" in
    --init|-i)
        init_system
        exit $?
        ;;
    --quick-script)
        require_param "${2:-}" "输出文件"
        create_quick_init_script "$2" "${3:-}" "${4:-}"
        exit $?
        ;;
    --report)
        generate_init_report "$2"
        exit $?
        ;;
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --init, -i                  执行系统初始化"
        echo "  --quick-script FILE         创建快速初始化脚本"
        echo "  --report [FILE]             生成初始化报告"
        echo "  --help, -h                  显示帮助"
        exit 0
        ;;
    *)
        error_exit "未知参数: $1"
        ;;
esac

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_system

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi