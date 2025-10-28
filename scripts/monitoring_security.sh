#!/usr/bin/env bash
# Monitoring and Security Tools - Project Sentinel
# 监控与安全工具配置管理系统
# 为国产桌面开发者发行版提供系统监控和安全防护工具配置

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# 监控与安全工具配置
MONITOR_DIR="${MONITOR_DIR:-$HOME/.ops_spec_kylin/monitoring}"
SECURITY_DIR="${SECURITY_DIR:-$HOME/.ops_spec_kylin/security}"
MONITOR_LOG_DIR="${MONITOR_LOG_DIR:-$HOME/.ops_spec_kylin/monitoring/logs}"
SECURITY_LOG_DIR="${SECURITY_LOG_DIR:-$HOME/.ops_spec_kylin/security/logs}"

# 支持的监控工具
declare -A MONITORING_TOOLS=(
    ["system"]="htop atop iotop nmon"
    ["network"]="iftop nethogs nload"
    ["process"]="psgrep pidstat procstat"
    ["disk"]="dfc ncdu du-dust"
    ["log"]="lnav multitail"
)

# 支持的安全工具
declare -A SECURITY_TOOLS=(
    ["firewall"]="ufw firewalld iptables-persistent"
    ["intrusion"]="fail2ban aide"
    ["vulnerability"]="lynis rkhunter"
    ["encryption"]="openssl gpg2"
    ["monitoring"]="auditd logwatch"
)

# 系统监控配置
declare -A MONITORING_CONFIGS=(
    ["default_interval"]="60"
    ["alert_threshold_cpu"]="80"
    ["alert_threshold_memory"]="85"
    ["alert_threshold_disk"]="90"
    ["log_retention_days"]="30"
)

# 初始化监控与安全系统
init_monitoring_security() {
    log_info "初始化监控与安全系统..."

    # 创建目录结构
    create_dir "$MONITOR_DIR"
    create_dir "$SECURITY_DIR"
    create_dir "$MONITOR_LOG_DIR"
    create_dir "$SECURITY_LOG_DIR"

    # 检测系统环境
    local system_distro
    local system_arch
    local has_root

    if [[ -f /etc/os-release ]]; then
        system_distro=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi
    system_arch=$(uname -m)
    has_root=$(if [[ $EUID -eq 0 ]]; then echo "yes"; else echo "no"; fi)

    # 保存检测结果
    export DETECTED_SYSTEM_DISTRO="$system_distro"
    export DETECTED_SYSTEM_ARCH="$system_arch"
    export HAS_ROOT_ACCESS="$has_root"

    log_success "监控与安全系统初始化完成"
    log_info "检测到系统信息 - 发行版: $system_distro, 架构: $system_arch, Root权限: $has_root"

    return 0
}

# 安装监控工具
install_monitoring_tools() {
    log_info "安装监控工具..."

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_warning "需要root权限安装系统监控工具，尝试用户模式安装"
        return install_monitoring_tools_user
    fi

    local install_success=0

    # 根据发行版安装监控工具
    case "${DETECTED_SYSTEM_DISTRO:-}" in
        "ubuntu"|"debian")
            install_monitoring_debian
            install_success=1
            ;;
        "centos"|"fedora"|"rhel")
            install_monitoring_redhat
            install_success=1
            ;;
        *)
            log_warning "未知发行版，尝试通用安装"
            install_monitoring_generic
            install_success=1
            ;;
    esac

    if [[ $install_success -eq 1 ]]; then
        log_success "监控工具安装完成"
        return 0
    else
        log_error "监控工具安装失败"
        return 1
    fi
}

# 安装Debian系列监控工具
install_monitoring_debian() {
    log_info "安装Debian系列监控工具..."

    if apt update >/dev/null 2>&1; then
        # 安装系统监控工具
        for tool_category in "${!MONITORING_TOOLS[@]}"; do
            local tools="${MONITORING_TOOLS[$tool_category]}"
            if apt install -y $tools >/dev/null 2>&1; then
                log_success "已安装 $tool_category 监控工具: $tools"
            else
                log_warning "安装 $tool_category 监控工具失败: $tools"
            fi
        done
        return 0
    else
        log_error "APT更新失败"
        return 1
    fi
}

# 安装RedHat系列监控工具
install_monitoring_redhat() {
    log_info "安装RedHat系列监控工具..."

    if command -v dnf >/dev/null 2>&1; then
        # 使用DNF安装
        for tool_category in "${!MONITORING_TOOLS[@]}"; do
            local tools="${MONITORING_TOOLS[$tool_category]}"
            if dnf install -y $tools >/dev/null 2>&1; then
                log_success "已安装 $tool_category 监控工具: $tools"
            else
                log_warning "安装 $tool_category 监控工具失败: $tools"
            fi
        done
        return 0
    elif command -v yum >/dev/null 2>&1; then
        # 使用YUM安装
        for tool_category in "${!MONITORING_TOOLS[@]}"; do
            local tools="${MONITORING_TOOLS[$tool_category]}"
            if yum install -y $tools >/dev/null 2>&1; then
                log_success "已安装 $tool_category 监控工具: $tools"
            else
                log_warning "安装 $tool_category 监控工具失败: $tools"
            fi
        done
        return 0
    else
        log_error "未找到支持的包管理器"
        return 1
    fi
}

# 安装通用监控工具
install_monitoring_generic() {
    log_info "安装通用监控工具..."

    for tool_category in "${!MONITORING_TOOLS[@]}"; do
        local tools="${MONITORING_TOOLS[$tool_category]}"

        # 尝试多种包管理器
        local install_success=0
        for pm in "apt" "dnf" "yum" "pacman"; do
            if command -v "$pm" >/dev/null 2>&1; then
                case "$pm" in
                    "apt")
                        if apt update >/dev/null 2>&1 && apt install -y $tools >/dev/null 2>&1; then
                            log_success "使用APT安装 $tool_category 工具: $tools"
                            install_success=1
                        fi
                        ;;
                    "dnf")
                        if dnf install -y $tools >/dev/null 2>&1; then
                            log_success "使用DNF安装 $tool_category 工具: $tools"
                            install_success=1
                        fi
                        ;;
                    "yum")
                        if yum install -y $tools >/dev/null 2>&1; then
                            log_success "使用YUM安装 $tool_category 工具: $tools"
                            install_success=1
                        fi
                        ;;
                    "pacman")
                        if pacman -Sy --noconfirm $tools >/dev/null 2>&1; then
                            log_success "使用Pacman安装 $tool_category 工具: $tools"
                            install_success=1
                        fi
                        ;;
                esac
                if [[ $install_success -eq 1 ]]; then
                    break
                fi
            fi
        done

        if [[ $install_success -eq 0 ]]; then
            log_warning "无法安装 $tool_category 工具: $tools"
        fi
    done

    return 0
}

# 安装用户模式监控工具
install_monitoring_tools_user() {
    log_info "安装用户模式监控工具..."

    # 创建用户bin目录
    local user_bin="$HOME/.local/bin"
    create_dir "$user_bin"

    # 更新PATH
    export PATH="$user_bin:$PATH"

    # 检查已存在的工具
    local basic_tools=("htop" "iftop" "iotop")
    for tool in "${basic_tools[@]}"; do
        if command -v "$tool" >/dev/null 2>&1; then
            log_success "已检测到 $tool"
        else
            log_warning "$tool 未安装，建议使用系统包管理器安装"
        fi
    done

    return 0
}

# 安装安全工具
install_security_tools() {
    log_info "安装安全工具..."

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限安装安全工具"
        return 1
    fi

    # 根据发行版安装安全工具
    case "${DETECTED_SYSTEM_DISTRO:-}" in
        "ubuntu"|"debian")
            install_security_debian
            ;;
        "centos"|"fedora"|"rhel")
            install_security_redhat
            ;;
        *)
            log_warning "未知发行版，尝试通用安装"
            install_security_generic
            ;;
    esac

    return 0
}

# 安装Debian系列安全工具
install_security_debian() {
    log_info "安装Debian系列安全工具..."

    if apt update >/dev/null 2>&1; then
        # 安装防火墙工具
        local firewall_tools="${SECURITY_TOOLS[firewall]}"
        if apt install -y $firewall_tools >/dev/null 2>&1; then
            log_success "已安装防火墙工具: $firewall_tools"
            # 配置UFW
            if command -v ufw >/dev/null 2>&1; then
                ufw --force enable >/dev/null 2>&1
                ufw default deny incoming >/dev/null 2>&1
                ufw default allow outgoing >/dev/null 2>&1
                log_success "UFW防火墙已配置"
            fi
        else
            log_warning "安装防火墙工具失败: $firewall_tools"
        fi

        # 安装入侵检测工具
        local intrusion_tools="${SECURITY_TOOLS[intrusion]}"
        if apt install -y $intrusion_tools >/dev/null 2>&1; then
            log_success "已安装入侵检测工具: $intrusion_tools"
            # 配置Fail2ban
            if command -v fail2ban-server >/dev/null 2>&1; then
                systemctl enable fail2ban >/dev/null 2>&1
                systemctl start fail2ban >/dev/null 2>&1
                log_success "Fail2ban已配置"
            fi
        else
            log_warning "安装入侵检测工具失败: $intrusion_tools"
        fi

        # 安装漏洞扫描工具
        local vuln_tools="${SECURITY_TOOLS[vulnerability]}"
        if apt install -y $vuln_tools >/dev/null 2>&1; then
            log_success "已安装漏洞扫描工具: $vuln_tools"
        else
            log_warning "安装漏洞扫描工具失败: $vuln_tools"
        fi

        return 0
    else
        log_error "APT更新失败"
        return 1
    fi
}

# 安装RedHat系列安全工具
install_security_redhat() {
    log_info "安装RedHat系列安全工具..."

    if command -v dnf >/dev/null 2>&1; then
        # 使用DNF安装安全工具
        for tool_category in "${!SECURITY_TOOLS[@]}"; do
            local tools="${SECURITY_TOOLS[$tool_category]}"
            if dnf install -y $tools >/dev/null 2>&1; then
                log_success "已安装 $tool_category 安全工具: $tools"
            else
                log_warning "安装 $tool_category 安全工具失败: $tools"
            fi
        done

        # 配置firewalld
        if command -v firewall-cmd >/dev/null 2>&1; then
            systemctl enable firewalld >/dev/null 2>&1
            systemctl start firewalld >/dev/null 2>&1
            log_success "firewalld已配置"
        fi

        return 0
    elif command -v yum >/dev/null 2>&1; then
        # 使用YUM安装安全工具
        for tool_category in "${!SECURITY_TOOLS[@]}"; do
            local tools="${SECURITY_TOOLS[$tool_category]}"
            if yum install -y $tools >/dev/null 2>&1; then
                log_success "已安装 $tool_category 安全工具: $tools"
            else
                log_warning "安装 $tool_category 安全工具失败: $tools"
            fi
        done

        # 配置firewalld
        if command -v firewall-cmd >/dev/null 2>&1; then
            systemctl enable firewalld >/dev/null 2>&1
            systemctl start firewalld >/dev/null 2>&1
            log_success "firewalld已配置"
        fi

        return 0
    else
        log_error "未找到支持的包管理器"
        return 1
    fi
}

# 安装通用安全工具
install_security_generic() {
    log_info "安装通用安全工具..."

    # 尝试多种包管理器
    for pm in "apt" "dnf" "yum" "pacman"; do
        if command -v "$pm" >/dev/null 2>&1; then
            log_info "使用 $pm 安装安全工具"
            case "$pm" in
                "apt")
                    install_security_debian
                    ;;
                "dnf"|"yum")
                    install_security_redhat
                    ;;
                "pacman")
                    install_security_arch
                    ;;
            esac
            break
        fi
    done

    return 0
}

# 安装Arch系列安全工具
install_security_arch() {
    log_info "安装Arch系列安全工具..."

    # 使用Pacman安装安全工具
    local security_packages="ufw fail2ban lynis rkhunter openssh"

    if pacman -Sy --noconfirm $security_packages >/dev/null 2>&1; then
        log_success "已安装安全工具: $security_packages"

        # 配置UFW
        ufw --force enable >/dev/null 2>&1
        ufw default deny incoming >/dev/null 2>&1
        ufw default allow outgoing >/dev/null 2>&1
        log_success "UFW防火墙已配置"

        return 0
    else
        log_error "Pacman安全工具安装失败"
        return 1
    fi
}

# 配置系统监控
configure_system_monitoring() {
    local config_type="${1:-default}"

    log_info "配置系统监控: $config_type"

    # 创建监控配置文件
    local config_file="$MONITOR_DIR/monitoring.conf"
    cat > "$config_file" << EOF
# Project Sentinel - System Monitoring Configuration
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)
# Configuration Type: $config_type

[monitoring]
# Default monitoring interval (seconds)
interval=${MONITORING_CONFIGS[default_interval]}

# Alert thresholds (percentage)
cpu_threshold=${MONITORING_CONFIGS[alert_threshold_cpu]}
memory_threshold=${MONITORING_CONFIGS[alert_threshold_memory]}
disk_threshold=${MONITORING_CONFIGS[alert_threshold_disk]}

# Log retention
log_retention_days=${MONITORING_CONFIGS[log_retention_days]}

[tools]
# System monitoring tools
system_monitoring=htop,atop,iotop,nmon

# Network monitoring tools
network_monitoring=iftop,nethogs,nload

# Process monitoring tools
process_monitoring=psgrep,pidstat,procstat

# Disk monitoring tools
disk_monitoring=dfc,ncdu,du-dust

# Log monitoring tools
log_monitoring=lnav,multitail

[security]
# Security monitoring
intrusion_detection=fail2ban
vulnerability_scanning=lynis,rkhunter
firewall=ufw,firewalld
audit=auditd,logwatch
EOF

    # 创建监控脚本
    create_monitoring_scripts

    log_success "系统监控配置完成: $config_file"
    return 0
}

# 创建监控脚本
create_monitoring_scripts() {
    log_info "创建监控脚本..."

    # 创建系统资源监控脚本
    cat > "$MONITOR_DIR/system_monitor.sh" << 'EOF'
#!/usr/bin/env bash
# System Resource Monitor - Project Sentinel

# 检查配置文件
CONFIG_FILE="$HOME/.ops_spec_kylin/monitoring/monitoring.conf"
if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
fi

# 获取系统信息
get_system_stats() {
    echo "=== System Resource Monitor ==="
    echo "Generated: $(date)"
    echo ""

    # CPU usage
    echo "CPU Usage:"
    top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{printf "  Usage: %.1f%%\n", 100-$1}'

    # Memory usage
    echo "Memory Usage:"
    free -h | grep "Mem:" | awk '{printf "  Used: %s/%s (%.1f%%)\n", $3, $2, $3*100/$2}'

    # Disk usage
    echo "Disk Usage:"
    df -h | grep -v "tmpfs\|udev" | awk '{if(NR>1) printf "  %s: %s/%s (%s)\n", $6, $3, $2, $5}'

    # Load average
    echo "Load Average:"
    uptime | awk -F'load average:' '{print "  " $2}'

    # Network interfaces
    echo "Network Interfaces:"
    if command -v ip >/dev/null 2>&1; then
        ip -o link show | grep "state UP" | awk '{print "  " $2}'
    else
        ifconfig -s | grep -v "Kernel\|Iface" | awk '{if(NR>1) print "  " $1}'
    fi

    echo ""
    echo "=== Monitor Complete ==="
}

# Main execution
get_system_stats
EOF

    chmod +x "$MONITOR_DIR/system_monitor.sh"

    # 创建安全监控脚本
    cat > "$SECURITY_DIR/security_monitor.sh" << 'EOF'
#!/usr/bin/env bash
# Security Monitor - Project Sentinel

# 检查配置文件
CONFIG_FILE="$HOME/.ops_spec_kylin/monitoring/monitoring.conf"
if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
fi

# 检查安全状态
check_security_status() {
    echo "=== Security Monitor ==="
    echo "Generated: $(date)"
    echo ""

    # 防火墙状态
    echo "Firewall Status:"
    if command -v ufw >/dev/null 2>&1; then
        ufw_status=$(ufw status 2>/dev/null | head -1)
        echo "  UFW: $ufw_status"
    elif command -v firewall-cmd >/dev/null 2>&1; then
        fw_status=$(firewall-cmd --state 2>/dev/null)
        echo "  firewalld: $fw_status"
    else
        echo "  No firewall service detected"
    fi

    # 入侵检测状态
    echo "Intrusion Detection:"
    if systemctl -q is-active fail2ban 2>/dev/null; then
        echo "  fail2ban: ACTIVE"
    else
        echo "  fail2ban: INACTIVE"
    fi

    # SSH连接检查
    echo "SSH Connections:"
    if command -v who >/dev/null 2>&1; then
        active_sessions=$(who | wc -l)
        echo "  Active sessions: $active_sessions"
    fi

    # 最近登录检查
    echo "Recent Logins:"
    if command -v last >/dev/null 2>&1; then
        last -n 5 | grep -v "wtmp\|reboot" | head -3
    fi

    echo ""
    echo "=== Security Check Complete ==="
}

# Main execution
check_security_status
EOF

    chmod +x "$SECURITY_DIR/security_monitor.sh"

    # 创建网络监控脚本
    cat > "$MONITOR_DIR/network_monitor.sh" << 'EOF'
#!/usr/bin/env bash
# Network Monitor - Project Sentinel

# 检查配置文件
CONFIG_FILE="$HOME/.ops_spec_kylin/monitoring/monitoring.conf"
if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
fi

# 监控网络状态
monitor_network() {
    echo "=== Network Monitor ==="
    echo "Generated: $(date)"
    echo ""

    # 网络接口状态
    echo "Network Interfaces:"
    if command -v ip >/dev/null 2>&1; then
        ip -o link show | awk '{print "  " $2 " - " $9}'
    else
        ifconfig -s | grep -v "Kernel\|Iface" | awk '{if(NR>1) printf "  %s - %s\n", $1, $2}'
    fi

    # 网络连接
    echo "Active Connections:"
    if command -v netstat >/dev/null 2>&1; then
        ESTABLISHED=$(netstat -an | grep ESTABLISHED | wc -l)
        LISTEN=$(netstat -an | grep LISTEN | wc -l)
        echo "  ESTABLISHED: $ESTABLISHED"
        echo "  LISTEN: $LISTEN"
    elif command -v ss >/dev/null 2>&1; then
        ESTABLISHED=$(ss -an | grep ESTAB | wc -l)
        LISTEN=$(ss -an | grep LISTEN | wc -l)
        echo "  ESTABLISHED: $ESTABLISHED"
        echo "  LISTEN: $LISTEN"
    fi

    # 网络流量统计（如果可用）
    echo "Network Traffic:"
    if command -v sar >/dev/null 2>&1; then
        sar -n DEV 1 1 | grep -A 20 "Average"
    else
        echo "  sar not available for traffic statistics"
    fi

    echo ""
    echo "=== Network Monitor Complete ==="
}

# Main execution
monitor_network
EOF

    chmod +x "$MONITOR_DIR/network_monitor.sh"

    log_success "监控脚本创建完成"
    return 0
}

# 管理监控与安全系统
manage_monitoring_security() {
    local action="$1"
    local target="$2"

    require_param "$action" "操作类型"

    case "$action" in
        "install-tools")
            install_monitoring_tools
            install_security_tools
            ;;
        "configure-monitoring")
            configure_system_monitoring "$target"
            ;;
        "start-monitoring")
            start_monitoring_services
            ;;
        "stop-monitoring")
            stop_monitoring_services
            ;;
        "show-status")
            show_monitoring_status
            ;;
        *)
            log_error "不支持的操作: $action"
            return 1
            ;;
    esac

    return 0
}

# 启动监控服务
start_monitoring_services() {
    log_info "启动监控服务..."

    # 启动失败2ban
    if systemctl -q is-enabled fail2ban 2>/dev/null; then
        systemctl start fail2ban 2>/dev/null
        log_success "fail2ban服务已启动"
    fi

    # 启动防火墙
    if command -v ufw >/dev/null 2>&1; then
        ufw --force enable 2>/dev/null
        log_success "UFW防火墙已启用"
    elif command -v firewall-cmd >/dev/null 2>&1; then
        firewall-cmd --reload 2>/dev/null
        log_success "firewalld已重新加载"
    fi

    # 创建监控定时任务
    create_monitoring_cron

    log_success "监控服务启动完成"
    return 0
}

# 停止监控服务
stop_monitoring_services() {
    log_info "停止监控服务..."

    # 停止失败2ban
    if systemctl -q is-enabled fail2ban 2>/dev/null; then
        systemctl stop fail2ban 2>/dev/null
        log_success "fail2ban服务已停止"
    fi

    # 禁用防火墙
    if command -v ufw >/dev/null 2>&1; then
        ufw disable 2>/dev/null
        log_success "UFW防火墙已禁用"
    fi

    # 清除监控定时任务
    remove_monitoring_cron

    log_success "监控服务停止完成"
    return 0
}

# 显示监控状态
show_monitoring_status() {
    log_info "显示监控状态..."

    echo "=== Monitoring & Security Status ==="
    echo "Generated: $(date)"
    echo ""

    # 监控工具安装状态
    echo "Monitoring Tools:"
    for category in "${!MONITORING_TOOLS[@]}"; do
        local tools="${MONITORING_TOOLS[$category]}"
        local installed=()
        for tool in $tools; do
            if command -v "$tool" >/dev/null 2>&1; then
                installed+=("$tool")
            fi
        done
        echo "  $category: ${installed[*]} (installed)"
    done

    # 安全工具安装状态
    echo "Security Tools:"
    for category in "${!SECURITY_TOOLS[@]}"; do
        local tools="${SECURITY_TOOLS[$category]}"
        local installed=()
        for tool in $tools; do
            if command -v "$tool" >/dev/null 2>&1; then
                installed+=("$tool")
            fi
        done
        echo "  $category: ${installed[*]} (installed)"
    done

    # 服务状态
    echo "Service Status:"
    if systemctl -q is-active fail2ban 2>/dev/null; then
        echo "  fail2ban: ACTIVE"
    else
        echo "  fail2ban: INACTIVE"
    fi

    if systemctl -q is-enabled fail2ban 2>/dev/null; then
        echo "  fail2ban Auto-start: ENABLED"
    else
        echo "  fail2ban Auto-start: DISABLED"
    fi

    echo ""
    echo "=== Status Complete ==="

    return 0
}

# 创建监控定时任务
create_monitoring_cron() {
    log_info "创建监控定时任务..."

    # 创建定时监控脚本
    cat > "$MONITOR_DIR/cron_monitor.sh" << 'EOF'
#!/usr/bin/env bash
# Monitoring Cron Job - Project Sentinel

MONITOR_DIR="$HOME/.ops_spec_kylin/monitoring"
LOG_DIR="$HOME/.ops_spec_kylin/monitoring/logs"

# 创建日志目录
mkdir -p "$LOG_DIR"

# 执行系统监控
"$MONITOR_DIR/system_monitor.sh" > "$LOG_DIR/system_monitor_$(date +%Y%m%d_%H%M%S).log" 2>&1

# 执行安全监控
if [[ -f "$HOME/.ops_spec_kylin/security/security_monitor.sh" ]]; then
    "$HOME/.ops_spec_kylin/security/security_monitor.sh" > "$LOG_DIR/security_monitor_$(date +%Y%m%d_%H%M%S).log" 2>&1
fi

# 清理旧日志
find "$LOG_DIR" -name "*.log" -mtime +7 -delete 2>/dev/null
EOF

    chmod +x "$MONITOR_DIR/cron_monitor.sh"

    # 添加到crontab（如果可能）
    if command -v crontab >/dev/null 2>&1; then
        (crontab -l 2>/dev/null; echo "0 */6 * * * $MONITOR_DIR/cron_monitor.sh") | crontab - 2>/dev/null
        log_success "监控定时任务已添加 (每6小时)"
    else
        log_warning "无法添加crontab任务"
    fi

    return 0
}

# 清除监控定时任务
remove_monitoring_cron() {
    log_info "清除监控定时任务..."

    if command -v crontab >/dev/null 2>&1; then
        crontab -l 2>/dev/null | grep -v "cron_monitor.sh" | crontab - 2>/dev/null
        log_success "监控定时任务已清除"
    fi

    return 0
}

# 创建监控配置模板
create_monitor_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "basic-monitoring")
            template_content='{
  "template": {
    "name": "Basic Monitoring Configuration",
    "version": "1.0.0",
    "description": "基础系统监控配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "use_case": "basic-system-monitoring"
    },
    "monitoring": {
      "tools": {
        "system": ["htop", "atop", "iotop"],
        "network": ["iftop", "nethogs"],
        "process": ["psgrep", "pidstat"],
        "disk": ["dfc", "ncdu"],
        "log": ["lnav", "multitail"]
      },
      "intervals": {
        "system_check": 300,
        "network_check": 600,
        "security_check": 3600
      },
      "alert_thresholds": {
        "cpu_percent": 80,
        "memory_percent": 85,
        "disk_percent": 90
      }
    },
    "security": {
      "tools": ["fail2ban", "ufw", "lynis"],
      "auto_start": true,
      "log_retention_days": 30
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "security-focused")
            template_content='{
  "template": {
    "name": "Security Focused Configuration",
    "version": "1.0.0",
    "description": "安全防护配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "use_case": "security-enhanced"
    },
    "security": {
      "firewall": "ufw",
      "intrusion_detection": "fail2ban",
      "vulnerability_scanner": ["lynis", "rkhunter"],
      "audit_tools": ["auditd", "logwatch"],
      "encryption_tools": ["openssl", "gpg2"]
    },
    "monitoring": {
      "security_monitoring": true,
      "network_monitoring": true,
      "log_monitoring": true,
      "performance_monitoring": false
    },
    "auto_configuration": {
      "enable_firewall": true,
      "enable_intrusion_detection": true,
      "enable_audit": true,
      "auto_updates": true
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "performance-optimized")
            template_content='{
  "template": {
    "name": "Performance Optimized Configuration",
    "version": "1.0.0",
    "description": "性能优化配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "use_case": "performance-critical"
    },
    "monitoring": {
      "tools": {
        "cpu_profiling": ["perf", "top", "htop"],
        "memory_profiling": ["smem", "pidstat", "valgrind"],
        "disk_profiling": ["iotop", "iostat", "ncdu"],
        "network_profiling": ["iftop", "nethogs", "iperf"]
      },
      "sampling_intervals": {
        "cpu": 60,
        "memory": 120,
        "disk": 300,
        "network": 60
      },
      "performance_thresholds": {
        "cpu_load": 70,
        "memory_usage": 80,
        "disk_io": 85,
        "network_latency": 100
      }
    },
    "security": {
      "lightweight_firewall": true,
      "monitoring_only": true,
      "no_intrusion_detection": true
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
        log_success "监控配置模板创建成功: $output_path"
        return 0
    else
        log_error "监控配置模板创建失败: $output_path"
        return 1
    fi
}

# 生成监控与安全报告
generate_monitor_report() {
    local report_file="${1:-$MONITOR_LOG_DIR/monitor_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    # 统计安装的工具
    local installed_monitor_tools=()
    local installed_security_tools=()

    for category in "${!MONITORING_TOOLS[@]}"; do
        local tools="${MONITORING_TOOLS[$category]}"
        for tool in $tools; do
            if command -v "$tool" >/dev/null 2>&1; then
                installed_monitor_tools+=("$tool")
            fi
        done
    done

    for category in "${!SECURITY_TOOLS[@]}"; do
        local tools="${SECURITY_TOOLS[$category]}"
        for tool in $tools; do
            if command -v "$tool" >/dev/null 2>&1; then
                installed_security_tools+=("$tool")
            fi
        done
    done

    # 检查服务状态
    local fail2ban_status="inactive"
    if systemctl -q is-active fail2ban 2>/dev/null; then
        fail2ban_status="active"
    fi

    local firewall_status="unknown"
    if command -v ufw >/dev/null 2>&1; then
        firewall_status="ufw"
    elif command -v firewall-cmd >/dev/null 2>&1; then
        firewall_status="firewalld"
    fi

    local report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "monitoring_security": {
      "system_info": {
        "distribution": "${DETECTED_SYSTEM_DISTRO:-unknown}",
        "architecture": "${DETECTED_SYSTEM_ARCH:-unknown}",
        "root_access": "${HAS_ROOT_ACCESS:-unknown}"
      },
      "installed_tools": {
        "monitoring": $(printf '%s\n' "${installed_monitor_tools[@]:-}" | jq -R . | jq -s .),
        "security": $(printf '%s\n' "${installed_security_tools[@]:-}" | jq -R . | jq -s .)
      },
      "service_status": {
        "fail2ban": "$fail2ban_status",
        "firewall": "$firewall_status",
        "auto_start_enabled": $(if systemctl -q is-enabled fail2ban 2>/dev/null; then echo "true"; else echo "false"; fi)
      },
      "configuration": {
        "monitoring_interval": "${MONITORING_CONFIGS[default_interval]}",
        "alert_thresholds": {
          "cpu": "${MONITORING_CONFIGS[alert_threshold_cpu]}",
          "memory": "${MONITORING_CONFIGS[alert_threshold_memory]}",
          "disk": "${MONITORING_CONFIGS[alert_threshold_disk]}"
        }
      }
    },
    "statistics": {
      "log_files": $(find "$MONITOR_LOG_DIR" -name "*.log" 2>/dev/null | wc -l),
      "security_log_files": $(find "$SECURITY_LOG_DIR" -name "*.log" 2>/dev/null | wc -l),
      "config_templates": $(find "$MONITOR_DIR" -name "*.json" 2>/dev/null | wc -l)
    },
    "locations": {
      "monitor_dir": "$MONITOR_DIR",
      "security_dir": "$SECURITY_DIR",
      "monitor_log_dir": "$MONITOR_LOG_DIR",
      "security_log_dir": "$SECURITY_LOG_DIR"
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "监控与安全报告生成成功: $report_file"

    # 格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示监控与安全系统信息
main() {
    echo "监控与安全工具系统初始化完成"
    echo "功能包括:"
    echo "  - 系统监控工具安装与配置"
    echo "  - 安全防护工具部署"
    echo "  - 自动化监控脚本"
    echo "  - 定时监控任务"
    echo "  - 状态监控与报告"
    echo ""
    echo "支持的监控工具:"
    for category in "${!MONITORING_TOOLS[@]}"; do
        echo "  $category: ${MONITORING_TOOLS[$category]}"
    done
    echo ""
    echo "支持的安全工具:"
    for category in "${!SECURITY_TOOLS[@]}"; do
        echo "  $category: ${SECURITY_TOOLS[$category]}"
    done
}

# 参数解析（主要用于测试和调试）
case "${1:-}" in
    --init)
        init_monitoring_security
        exit $?
        ;;
    --manage)
        require_param "${2:-}" "操作类型"
        manage_monitoring_security "$2" "${3:-}"
        exit $?
        ;;
    --install-tools)
        install_monitoring_tools
        install_security_tools
        exit $?
        ;;
    --configure)
        configure_system_monitoring "${2:-default}"
        exit $?
        ;;
    --template)
        require_param "${2:-}" "模板类型"
        require_param "${3:-}" "输出路径"
        create_monitor_config_template "$2" "$3"
        exit $?
        ;;
    --report)
        generate_monitor_report "$2"
        exit $?
        ;;
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --init                      初始化监控与安全系统"
        echo "  --manage ACTION [TARGET]    管理监控系统 (install-tools|configure-monitoring|start-monitoring|stop-monitoring|show-status)"
        echo "  --install-tools            安装监控与安全工具"
        echo "  --configure [TYPE]          配置系统监控"
        echo "  --template TYPE PATH        创建配置模板"
        echo "  --report [FILE]             生成监控报告"
        echo "  --help, -h                  显示帮助"
        exit 0
        ;;
    *)
        error_exit "未知参数: $1"
        ;;
esac

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_monitoring_security

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi