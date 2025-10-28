#!/usr/bin/env bash
# Repository Configuration Manager - Project Sentinel
# 软件源配置管理系统
# 为国产桌面开发者发行版提供智能的软件源配置和管理功能

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# 软件源管理配置
REPO_CONFIG_DIR="${REPO_CONFIG_DIR:-$HOME/.ops_spec_kylin/repos}"
REPO_BACKUP_DIR="${REPO_BACKUP_DIR:-$HOME/.ops_spec_kylin/repos/backups}"
REPO_LOG_DIR="${REPO_LOG_DIR:-$HOME/.ops_spec_kylin/repos/logs}"

# 支持的国内镜像源
declare -A DOMESTIC_MIRRORS=(
    ["ubuntu"]="https://mirrors.tuna.tsinghua.edu.cn/ubuntu/"
    ["debian"]="https://mirrors.aliyun.com/debian/"
    ["centos"]="https://mirrors.aliyun.com/centos/"
    ["fedora"]="https://mirrors.tuna.tsinghua.edu.cn/fedora/"
    ["epel"]="https://mirrors.aliyun.com/epel/"
)

# 包管理器配置映射
declare -A PKG_MANAGER_CONFIGS=(
    ["apt"]="/etc/apt/sources.list"
    ["dnf"]="/etc/yum.repos.d"
    ["yum"]="/etc/yum.repos.d"
    ["zypper"]="/etc/zypp/repos.d"
)

# 初始化软件源管理系统
init_repo_manager() {
    log_info "初始化软件源管理系统..."

    # 创建目录结构
    create_dir "$REPO_CONFIG_DIR"
    create_dir "$REPO_BACKUP_DIR"
    create_dir "$REPO_LOG_DIR"

    # 检测系统包管理器
    local pkg_manager
    pkg_manager=$(detect_system_package_manager)

    if [[ -n "$pkg_manager" ]]; then
        log_success "检测到包管理器: $pkg_manager"
        export CURRENT_PACKAGE_MANAGER="$pkg_manager"
        return 0
    else
        log_error "无法检测包管理器"
        return 1
    fi
}

# 检测系统包管理器
detect_system_package_manager() {
    local pm_priority=("apt" "dnf" "yum" "zypper" "pacman")

    for pm in "${pm_priority[@]}"; do
        if command -v "$pm" >/dev/null 2>&1; then
            echo "$pm"
            return 0
        fi
    done

    return 1
}

# 备份当前软件源配置
backup_repo_configs() {
    log_info "备份当前软件源配置..."

    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_dir="$REPO_BACKUP_DIR/backup_$timestamp"

    create_dir "$backup_dir"

    # 根据包管理器备份配置
    case "${CURRENT_PACKAGE_MANAGER:-}" in
        "apt")
            if [[ -f /etc/apt/sources.list ]]; then
                cp /etc/apt/sources.list "$backup_dir/" 2>/dev/null || true
                cp -r /etc/apt/sources.list.d "$backup_dir/" 2>/dev/null || true
            fi
            ;;
        "dnf"|"yum")
            if [[ -d /etc/yum.repos.d ]]; then
                cp -r /etc/yum.repos.d "$backup_dir/" 2>/dev/null || true
            fi
            ;;
        "zypper")
            if [[ -d /etc/zypp/repos.d ]]; then
                cp -r /etc/zypp/repos.d "$backup_dir/" 2>/dev/null || true
            fi
            ;;
    esac

    # 记录备份信息
    echo "# Backup Information" > "$backup_dir/backup_info.txt"
    echo "# Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$backup_dir/backup_info.txt"
    echo "# Package Manager: ${CURRENT_PACKAGE_MANAGER:-unknown}" >> "$backup_dir/backup_info.txt"
    echo "# Backup Type: Repository Configuration" >> "$backup_dir/backup_info.txt"

    log_success "软件源配置备份完成: $backup_dir"
    echo "$backup_dir"
    return 0
}

# 恢复软件源配置
restore_repo_configs() {
    local backup_dir="$1"

    require_param "$backup_dir" "备份目录路径"

    if [[ ! -d "$backup_dir" ]]; then
        log_error "备份目录不存在: $backup_dir"
        return 1
    fi

    log_warning "恢复软件源配置: $backup_dir"

    # 确认操作
    echo "警告：此操作将恢复软件源配置！"
    read -p "是否继续？(y/N): " confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        log_info "操作已取消"
        return 1
    fi

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限才能恢复软件源配置"
        return 1
    fi

    # 根据包管理器恢复配置
    case "${CURRENT_PACKAGE_MANAGER:-}" in
        "apt")
            if [[ -f "$backup_dir/sources.list" ]]; then
                cp "$backup_dir/sources.list" /etc/apt/ 2>/dev/null || true
            fi
            if [[ -d "$backup_dir/sources.list.d" ]]; then
                cp -r "$backup_dir/sources.list.d"/* /etc/apt/sources.list.d/ 2>/dev/null || true
            fi
            ;;
        "dnf"|"yum")
            if [[ -d "$backup_dir/yum.repos.d" ]]; then
                cp -r "$backup_dir/yum.repos.d"/* /etc/yum.repos.d/ 2>/dev/null || true
            fi
            ;;
        "zypper")
            if [[ -d "$backup_dir/repos.d" ]]; then
                cp -r "$backup_dir/repos.d"/* /etc/zypp/repos.d/ 2>/dev/null || true
            fi
            ;;
    esac

    # 更新缓存
    refresh_package_cache

    log_success "软件源配置恢复完成"
    return 0
}

# 配置国内镜像源
configure_domestic_mirrors() {
    local mirror_source="${1:-auto}"
    local target_distro="${2:-auto}"

    log_info "配置国内镜像源..."

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限配置软件源"
        return 1
    fi

    # 备份当前配置
    local backup_dir
    backup_dir=$(backup_repo_configs)

    if [[ -z "$backup_dir" ]]; then
        log_error "无法创建备份"
        return 1
    fi

    case "${CURRENT_PACKAGE_MANAGER:-}" in
        "apt")
            configure_apt_mirrors "$mirror_source" "$target_distro"
            ;;
        "dnf"|"yum")
            configure_yum_mirrors "$mirror_source" "$target_distro"
            ;;
        "zypper")
            configure_zypper_mirrors "$mirror_source" "$target_distro"
            ;;
        *)
            log_error "不支持的包管理器: ${CURRENT_PACKAGE_MANAGER:-}"
            return 1
            ;;
    esac

    # 恢复缓存
    if refresh_package_cache; then
        log_success "国内镜像源配置完成"
        return 0
    else
        log_error "包缓存更新失败"
        # 尝试回滚
        log_warning "尝试回滚到之前配置"
        restore_repo_configs "$backup_dir"
        return 1
    fi
}

# 配置APT镜像源
configure_apt_mirrors() {
    local mirror_source="$1"
    local target_distro="$2"

    log_info "配置APT镜像源..."

    # 检测发行版
    local distro_id
    local distro_version
    if [[ -f /etc/os-release ]]; then
        distro_id=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
        distro_version=$(grep "^VERSION_ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi

    # 选择镜像源
    local mirror_url
    case "$mirror_source" in
        "tuna")
            mirror_url="https://mirrors.tuna.tsinghua.edu.cn"
            ;;
        "aliyun")
            mirror_url="https://mirrors.aliyun.com"
            ;;
        "auto")
            # 根据发行版自动选择
            case "$distro_id" in
                "ubuntu")
                    mirror_url="https://mirrors.tuna.tsinghua.edu.cn/ubuntu"
                    ;;
                "debian")
                    mirror_url="https://mirrors.aliyun.com/debian"
                    ;;
                *)
                    mirror_url="https://mirrors.tuna.tsinghua.edu.cn"
                    ;;
            esac
            ;;
        *)
            mirror_url="$mirror_source"
            ;;
    esac

    # 备份原文件
    cp /etc/apt/sources.list /etc/apt/sources.list.backup 2>/dev/null || true

    # 创建新的sources.list
    cat > /etc/apt/sources.list << EOF
# Generated by Project Sentinel - Repository Manager
# Mirror Source: $mirror_url
# Distribution: $distro_id $distro_version
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

# Main repositories
deb $mirror_url/$distro_id/ $distro_version main restricted universe multiverse
deb-src $mirror_url/$distro_id/ $distro_version main restricted universe multiverse

# Updates repository
deb $mirror_url/$distro_id/ ${distro_version}-updates main restricted universe multiverse
deb-src $mirror_url/$distro_id/ ${distro_version}-updates main restricted universe multiverse

# Security updates
deb $mirror_url/$distro_id/ ${distro_version}-security main restricted universe multiverse
deb-src $mirror_url/$distro_id/ ${distro_version}-security main restricted universe multiverse

# Backports
deb $mirror_url/$distro_id/ ${distro_version}-backports main restricted universe multiverse
deb-src $mirror_url/$distro_id/ ${distro_version}-backports main restricted universe multiverse
EOF

    log_success "APT镜像源配置完成: $mirror_url"
    return 0
}

# 配置YUM/DNF镜像源
configure_yum_mirrors() {
    local mirror_source="$1"
    local target_distro="$2"

    log_info "配置YUM/DNF镜像源..."

    # 检测发行版
    local distro_id
    if [[ -f /etc/os-release ]]; then
        distro_id=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi

    # 选择镜像源
    local mirror_url
    case "$mirror_source" in
        "tuna")
            mirror_url="https://mirrors.tuna.tsinghua.edu.cn"
            ;;
        "aliyun")
            mirror_url="https://mirrors.aliyun.com"
            ;;
        "auto")
            case "$distro_id" in
                "centos")
                    mirror_url="https://mirrors.aliyun.com/centos"
                    ;;
                "fedora")
                    mirror_url="https://mirrors.tuna.tsinghua.edu.cn/fedora"
                    ;;
                *)
                    mirror_url="https://mirrors.aliyun.com"
                    ;;
            esac
            ;;
        *)
            mirror_url="$mirror_url"
            ;;
    esac

    # 创建镜像配置
    local repo_file="/etc/yum.repos.d/ops-spec-kylin-mirror.repo"

    cat > "$repo_file" << EOF
# Generated by Project Sentinel - Repository Manager
# Mirror Source: $mirror_url
# Distribution: $distro_id
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

[ops-spec-kylin-mirror]
name=CentOS - Mirror from $mirror_url
baseurl=$mirror_url/\$releasever/os/\$basearch/
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY
enabled=1
priority=1

[ops-spec-kylin-mirror-updates]
name=CentOS - Updates Mirror
baseurl=$mirror_url/\$releasever/updates/\$basearch/
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY
enabled=1
priority=1
EOF

    log_success "YUM/DNF镜像源配置完成: $mirror_url"
    return 0
}

# 配置ZYPPER镜像源
configure_zypper_mirrors() {
    local mirror_source="$1"
    local target_distro="$2"

    log_info "配置ZYPPER镜像源..."

    # 创建镜像配置文件
    local repo_file="/etc/zypp/repos.d/ops-spec-kylin-mirror.repo"

    cat > "$repo_file" << EOF
# Generated by Project Sentinel - Repository Manager
# Mirror Source: $mirror_url
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

[ops-spec-kylin-mirror]
name=OpenSUSE Mirror
baseurl=http://download.opensuse.org/distribution/leap/\$releasever/repo/oss/
type=rpm-md
enabled=1
priority=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY

[ops-spec-kylin-mirror-update]
name=OpenSUSE Updates
baseurl=http://download.opensuse.org/update/leap/\$releasever/oss/
type=rpm-md
enabled=1
priority=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY
EOF

    log_success "ZYPPER镜像源配置完成"
    return 0
}

# 更新包缓存
refresh_package_cache() {
    log_info "更新包缓存..."

    case "${CURRENT_PACKAGE_MANAGER:-}" in
        "apt")
            apt update 2>/dev/null || {
                log_error "APT更新失败"
                return 1
            }
            ;;
        "dnf")
            dnf makecache 2>/dev/null || {
                log_error "DNF缓存生成失败"
                return 1
            }
            ;;
        "yum")
            yum makecache 2>/dev/null || {
                log_error "YUM缓存生成失败"
                return 1
            }
            ;;
        "zypper")
            zypper refresh 2>/dev/null || {
                log_error "ZYPPER刷新失败"
                return 1
            }
            ;;
    esac

    log_success "包缓存更新完成"
    return 0
}

# 创建软件源配置模板
create_repo_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "ubuntu-mirror")
            template_content='{
  "template": {
    "name": "Ubuntu Mirror Configuration",
    "version": "1.0.0",
    "description": "Ubuntu系统国内镜像源配置模板",
    "metadata": {
      "generate_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_distribution": "ubuntu",
      "supported_versions": ["20.04", "22.04", "24.04"]
    },
    "configuration": {
      "mirror_source": {
        "primary": "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/",
        "backup": "https://mirrors.aliyun.com/ubuntu/"
      },
      "repository_sections": {
        "main": true,
        "restricted": true,
        "universe": true,
        "multiverse": true
      },
      "update_preferences": {
        "security_updates": true,
        "updates": true,
        "backports": false
      },
      "package_manager": "apt"
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "centos-mirror")
            template_content='{
  "template": {
    "name": "CentOS Mirror Configuration",
    "version": "1.0.0",
    "description": "CentOS系统国内镜像源配置模板",
    "metadata": {
      "generate_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_distribution": "centos",
      "supported_versions": ["7", "8", "9"]
    },
    "configuration": {
      "mirror_source": {
        "primary": "https://mirrors.aliyun.com/centos/",
        "backup": "https://mirrors.tuna.tsinghua.edu.cn/centos/"
      },
      "repositories": {
        "base": true,
        "updates": true,
        "extras": true,
        "epel": true
      },
      "package_manager": "dnf"
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "generic-configuration")
            template_content='{
  "template": {
    "name": "Generic Repository Configuration",
    "version": "1.0.0",
    "description": "通用软件源配置模板",
    "metadata": {
      "generate_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_distribution": "generic",
      "package_manager": "auto"
    },
    "configuration": {
      "mirror_preferences": {
        "domestic_preferred": true,
        "speed_test": true,
        "reliability_weight": 0.7
      },
      "update_strategy": {
        "auto_refresh": true,
        "refresh_interval_hours": 24,
        "backup_on_change": true
      },
      "security": {
        "gpg_verification": true,
        "signature_check": true,
        "trusted_keys_only": true
      }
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
        log_success "软件源配置模板创建成功: $output_path"
        return 0
    else
        log_error "软件源配置模板创建失败: $output_path"
        return 1
    fi
}

# 管理软件源优先级
manage_repo_priorities() {
    log_info "管理软件源优先级..."

    case "${CURRENT_PACKAGE_MANAGER:-}" in
        "apt")
            configure_apt_priorities
            ;;
        "dnf"|"yum")
            configure_yum_priorities
            ;;
        "zypper")
            configure_zypper_priorities
            ;;
        *)
            log_error "不支持的包管理器: ${CURRENT_PACKAGE_MANAGER:-}"
            return 1
            ;;
    esac

    log_success "软件源优先级配置完成"
    return 0
}

# 配置APT优先级
configure_apt_priorities() {
    # 创建优先级配置
    cat > /etc/apt/preferences << EOF
# Generated by Project Sentinel - Repository Priority Manager
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

# Pin priority for domestic mirrors
Package: *
Pin: release o=*
Pin-Priority: 500

# Higher priority for security updates
Package: *
Pin: release o=Debian-Security
Pin-Priority: 900

# Pin priority for specific packages
Package: linux-image*
Pin: origin "*"
Pin-Priority: 800
EOF

    # 创建优先级文件目录
    create_dir /etc/apt/preferences.d

    # 创建特定包优先级
    cat > /etc/apt/preferences.d/ops-spec-kylin << EOF
# Project Sentinel Package Preferences
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

# Development tools priority
Package: gcc,g++,gdb,make,cmake
Pin: origin "*"
Pin-Priority: 800

# Network tools priority
Package: curl,wget,git
Pin: origin "*"
Pin-Priority: 800

# Security tools priority
Package: fail2ban,ufw
Pin: origin "*"
Pin-Priority: 800
EOF

    return 0
}

# 配置YUM优先级
configure_yum_priorities() {
    # 安装优先级插件（如果需要）
    if command -v yum >/dev/null 2>&1; then
        yum install -y yum-plugin-priorities 2>/dev/null || true
    fi

    # 创建优先级配置
    cat > /etc/yum/pluginconf.d/priorities.conf << EOF
# Generated by Project Sentinel - Repository Priority Manager
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

[main]
enabled = 1
skip_if_unavailable = 1
EOF

    log_success "YUM优先级配置完成"
    return 0
}

# 配置ZYPPER优先级
configure_zypper_priorities() {
    # ZYPPER使用服务优先级
    cat > /etc/zypp/zypper.conf << EOF
# Generated by Project Sentinel - Repository Priority Manager
# Generated at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

# Priority settings
solver.onlyRequires = true
solver.allowVendorChange = true
solver.allowNameChange = true
EOF

    log_success "ZYPPER优先级配置完成"
    return 0
}

# 生成软件源报告
generate_repo_report() {
    local report_file="${1:-$REPO_LOG_DIR/repo_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    local current_pm="${CURRENT_PACKAGE_MANAGER:-unknown}"
    local mirror_status="unknown"
    local last_updated="never"

    # 检测当前镜像状态
    case "$current_pm" in
        "apt")
            if [[ -f /etc/apt/sources.list ]]; then
                if grep -q "mirrors.tuna.tsinghua.edu.cn\|mirrors.aliyun.com" /etc/apt/sources.list; then
                    mirror_status="domestic"
                else
                    mirror_status="original"
                fi
            fi
            ;;
        "dnf"|"yum")
            if [[ -d /etc/yum.repos.d ]]; then
                if find /etc/yum.repos.d -name "*.repo" -exec grep -l "mirrors.tuna.tsinghua.edu.cn\|mirrors.aliyun.com" {} \; | grep -q .; then
                    mirror_status="domestic"
                else
                    mirror_status="original"
                fi
            fi
            ;;
    esac

    # 获取最后更新时间
    if [[ -f /var/cache/apt/pkgcache.bin ]]; then
        last_updated=$(stat -c %y /var/cache/apt/pkgcache.bin 2>/dev/null | cut -d' ' -f1,2 | tr ' ' 'T')
    elif [[ -f /var/cache/dnf ]]; then
        last_updated=$(stat -c %y /var/cache/dnf 2>/dev/null | cut -d' ' -f1,2 | tr ' ' 'T')
    fi

    local report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "repository": {
      "package_manager": "$current_pm",
      "mirror_status": "$mirror_status",
      "last_updated": "$last_updated"
    },
    "statistics": {
      "total_backups": $(find "$REPO_BACKUP_DIR" -type d -name "backup_*" 2>/dev/null | wc -l),
      "configuration_templates": $(find "$REPO_CONFIG_DIR" -name "*.json" 2>/dev/null | wc -l),
      "log_files": $(find "$REPO_LOG_DIR" -name "*.log" 2>/dev/null | wc -l)
    },
    "locations": {
      "config_dir": "$REPO_CONFIG_DIR",
      "backup_dir": "$REPO_BACKUP_DIR",
      "log_dir": "$REPO_LOG_DIR"
    },
    "domestic_mirrors": {
      "supported": $(printf '%s\n' "${!DOMESTIC_MIRRORS[@]}" | jq -R . | jq -s .),
      "active_mirrors": [
$(printf '%s\n' "${DOMESTIC_MIRRORS[@]}" | sed 's/^/        "/;s/$/",/' | head -n -1)
$(printf '%s\n' "${DOMESTIC_MIRRORS[@]}" | sed 's/^/        "/;s/$/",/' | tail -n 1 | sed 's/,$//')
      ]
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "软件源报告生成成功: $report_file"

    # 格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示软件源管理信息
main() {
    echo "软件源配置管理系统初始化完成"
    echo "功能包括:"
    echo "  - 国内镜像源配置与管理"
    echo "  - 软件源配置备份与恢复"
    echo "  - 智能优先级管理"
    echo "  - 支持多种包管理器"
    echo "  - 配置模板生成"
    echo "  - 状态监控与报告"
    echo ""
    echo "支持的国内镜像源:"
    for distro in "${!DOMESTIC_MIRRORS[@]}"; do
        echo "  - $distro: ${DOMESTIC_MIRRORS[$distro]}"
    done
}

# 参数解析（主要用于测试和调试）
case "${1:-}" in
    --init)
        init_repo_manager
        exit $?
        ;;
    --backup)
        backup_repo_configs
        exit $?
        ;;
    --restore)
        require_param "${2:-}" "备份目录"
        restore_repo_configs "$2"
        exit $?
        ;;
    --mirror)
        configure_domestic_mirrors "${2:-auto}" "${3:-auto}"
        exit $?
        ;;
    --priorities)
        manage_repo_priorities
        exit $?
        ;;
    --template)
        require_param "${2:-}" "模板类型"
        require_param "${3:-}" "输出路径"
        create_repo_config_template "$2" "$3"
        exit $?
        ;;
    --report)
        generate_repo_report "$2"
        exit $?
        ;;
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --init                      初始化软件源管理器"
        echo "  --backup                    备份当前软件源配置"
        echo "  --restore DIR               恢复软件源配置"
        echo "  --mirror [SOURCE] [DISTRO]  配置国内镜像源"
        echo "  --priorities                管理软件源优先级"
        echo "  --template TYPE PATH        创建配置模板"
        echo "  --report [FILE]             生成软件源报告"
        echo "  --help, -h                  显示帮助"
        exit 0
        ;;
    *)
        error_exit "未知参数: $1"
        ;;
esac

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_repo_manager

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi