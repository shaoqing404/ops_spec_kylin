#!/usr/bin/env bash
# Backup and Restore Core Functionality - Project Sentinel
# 备份和恢复核心功能
# 提供系统配置、文件和数据的安全备份与快速恢复能力

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 备份相关配置
BACKUP_BASE_DIR="${BACKUP_BASE_DIR:-/var/backups/ops_spec_kylin}"
BACKUP_RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"
BACKUP_COMPRESSION="${BACKUP_COMPRESSION:-gzip}"
BACKUP_ENCRYPTION="${BACKUP_ENCRYPTION:-false}"
DEFAULT_BACKUP_TYPE="${DEFAULT_BACKUP_TYPE:-auto}"

# 初始化备份系统
init_backup_system() {
    log_info "初始化备份系统..."

    # 创建备份目录
    create_dir "$BACKUP_BASE_DIR"

    # 创建子目录结构
    create_dir "$BACKUP_BASE_DIR/configs"
    create_dir "$BACKUP_BASE_DIR/scripts"
    create_dir "$BACKUP_BASE_DIR/data"
    create_dir "$BACKUP_BASE_DIR/logs"

    log_success "备份系统初始化完成"
    return 0
}

# 创建配置文件备份
backup_config_file() {
    local source_file="$1"
    local backup_name="${2:-$(basename "$source_file")}"
    local backup_type="${3:-$DEFAULT_BACKUP_TYPE}"

    require_param "$source_file" "源文件路径"

    if [[ ! -f "$source_file" ]]; then
        log_error "源文件不存在: $source_file"
        return 1
    fi

    # 生成备份文件名
    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_file="$BACKUP_BASE_DIR/configs/${backup_name}_${timestamp}.bak"

    # 根据类型创建备份
    case "$backup_type" in
        "full")
            # 完整备份（包含元数据）
            create_full_backup "$source_file" "$backup_file"
            ;;
        "diff")
            # 增量备份
            create_diff_backup "$source_file" "$backup_file"
            ;;
        "auto")
            # 自动选择备份类型
            if has_backup_version "$source_file"; then
                create_diff_backup "$source_file" "$backup_file"
            else
                create_full_backup "$source_file" "$backup_file"
            fi
            ;;
        *)
            log_error "未知的备份类型: $backup_type"
            return 1
            ;;
    esac

    if create_full_backup "$source_file" "$backup_file" || create_diff_backup "$source_file" "$backup_file"; then
        log_success "配置文件备份成功: $backup_file"
        return 0
    else
        log_error "配置文件备份失败: $source_file"
        return 1
    fi
}

# 创建完整备份
create_full_backup() {
    local source_file="$1"
    local backup_file="$2"

    # 添加元数据头
    cat > "$backup_file" << EOF
# Backup Metadata
# Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)
# Source: $source_file
# Type: full
# Checksum: $(sha256sum "$source_file" | cut -d' ' -f1)
# Size: $(stat -c%s "$source_file" 2>/dev/null || stat -f%z "$source_file" 2>/dev/null)
# Owner: $(stat -c%U:%G "$source_file" 2>/dev/null || echo "unknown")
---BACKUP-CONTENT---
EOF

    # 添加文件内容
    cat "$source_file" >> "$backup_file"

    # 检查备份文件完整性
    if [[ -f "$backup_file" ]]; then
        return 0
    else
        return 1
    fi
}

# 创建增量备份
create_diff_backup() {
    local source_file="$1"
    local backup_file="$2"

    # 查找最近的完整备份
    local latest_full_backup
    latest_full_backup=$(find_latest_backup "$(basename "$source_file")" "full")

    if [[ -z "$latest_full_backup" ]]; then
        # 如果没有完整备份，创建完整备份
        create_full_backup "$source_file" "$backup_file"
        return $?
    fi

    # 添加元数据头
    cat > "$backup_file" << EOF
# Backup Metadata
# Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)
# Source: $source_file
# Type: diff
# BasedOn: $latest_full_backup
# Checksum: $(sha256sum "$source_file" | cut -d' ' -f1)
---DIFF-CONTENT---
EOF

    # 计算并存储差异
    if command -v diff &> /dev/null; then
        diff -u "$latest_full_backup" "$source_file" >> "$backup_file" && return 0 || return 1
    else
        # 如果没有diff命令，存储完整文件
        cat "$source_file" >> "$backup_file" && return 0 || return 1
    fi
}

# 恢复配置文件
restore_config_file() {
    local backup_file="$1"
    local target_file="${2:-}"
    local force="${3:-false}"

    require_param "$backup_file" "备份文件路径"

    if [[ ! -f "$backup_file" ]]; then
        log_error "备份文件不存在: $backup_file"
        return 1
    fi

    # 自动检测目标文件
    if [[ -z "$target_file" ]]; then
        # 从备份文件名中提取原始文件名
        local filename
        filename=$(basename "$backup_file" | sed 's/_.*\.bak$//' | sed 's/_backup$//')
        target_file="/tmp/restored_$filename"
    fi

    # 备份当前文件（如果存在）
    if [[ -f "$target_file" && "$force" != "true" ]]; then
        if ! backup_config_file "$target_file" "$(basename "$target_file")" "auto"; then
            log_warning "无法备份当前文件，继续恢复操作"
        fi
    fi

    # 提取备份内容
    local temp_content
    if temp_content=$(extract_backup_content "$backup_file"); then
        # 写入目标文件
        if echo "$temp_content" > "$target_file"; then
            log_success "配置文件恢复成功: $target_file"
            return 0
        else
            log_error "无法写入恢复文件: $target_file"
            return 1
        fi
    else
        log_error "无法提取备份内容: $backup_file"
        return 1
    fi
}

# 提取备份内容
extract_backup_content() {
    local backup_file="$1"

    # 查找内容分隔符
    local content_start
    content_start=$(grep -n "^---.*-CONTENT---$" "$backup_file" | head -1 | cut -d: -f1)

    if [[ -z "$content_start" ]]; then
        log_error "备份文件格式错误: $backup_file"
        return 1
    fi

    # 提取内容
    sed -n "$((content_start + 1)),\$p" "$backup_file"
    return 0
}

# 查找最新的备份
find_latest_backup() {
    local filename="$1"
    local backup_type="${2:-all}"

    local search_pattern
    if [[ "$backup_type" == "all" ]]; then
        search_pattern="$BACKUP_BASE_DIR/**/${filename}_*.bak"
    else
        search_pattern="$BACKUP_BASE_DIR/**/${filename}_*_${backup_type}.bak"
    fi

    # 查找最新的备份文件
    local latest_backup
    latest_backup=$(find "$BACKUP_BASE_DIR" -name "${filename}_*.bak" -type f | sort -r | head -1)

    echo "$latest_backup"
}

# 检查文件是否有备份版本
has_backup_version() {
    local source_file="$1"
    local filename

    if [[ -f "$source_file" ]]; then
        filename=$(basename "$source_file")
    else
        filename="$source_file"
    fi

    # 检查是否存在备份
    local backup_count
    backup_count=$(find "$BACKUP_BASE_DIR" -name "${filename}_*.bak" -type f | wc -l)

    [[ $backup_count -gt 0 ]]
}

# 创建系统快照
create_system_snapshot() {
    local snapshot_name="${1:-system_snapshot_$(date +%Y%m%d_%H%M%S)}"
    local snapshot_dir="$BACKUP_BASE_DIR/snapshots/$snapshot_name"

    log_info "创建系统快照: $snapshot_name"

    # 创建快照目录
    create_dir "$snapshot_dir"

    # 备份关键配置文件
    local config_files=(
        "/etc/fstab"
        "/etc/hosts"
        "/etc/resolv.conf"
        "/etc/environment"
        "/etc/profile"
    )

    for config_file in "${config_files[@]}"; do
        if [[ -f "$config_file" ]]; then
            backup_config_file "$config_file" "$(basename "$config_file")" "full"
            cp "$config_file" "$snapshot_dir/" 2>/dev/null || true
        fi
    done

    # 记录系统信息
    {
        echo "# System Snapshot Information"
        echo "# Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "# Hostname: $(hostname)"
        echo "# Kernel: $(uname -r)"
        echo "# Architecture: $(uname -m)"
        echo "# Distribution: $(grep PRETTY_NAME /etc/os-release | cut -d'\"' -f2 2>/dev/null || echo "Unknown")"
        echo ""
        echo "# Installed Packages:"
        if command -v dpkg &> /dev/null; then
            dpkg -l | grep "^ii" | awk '{print $2 "=" $3}' >> "$snapshot_dir/packages.list"
        elif command -v rpm &> /dev/null; then
            rpm -qa --qf "%{NAME}=%{VERSION}-%{RELEASE}\n" >> "$snapshot_dir/packages.list"
        fi

        echo ""
        echo "# Service Status:"
        if command -v systemctl &> /dev/null; then
            systemctl list-units --type=service --state=running --no-pager >> "$snapshot_dir/services.list"
        fi
    } > "$snapshot_dir/info.txt"

    if log_success "系统快照创建成功: $snapshot_name"; then
        return 0
    else
        log_error "系统快照创建失败: $snapshot_name"
        return 1
    fi
}

# 恢复系统快照
restore_system_snapshot() {
    local snapshot_name="$1"
    local snapshot_dir="$BACKUP_BASE_DIR/snapshots/$snapshot_name"

    require_param "$snapshot_name" "快照名称"

    if [[ ! -d "$snapshot_dir" ]]; then
        log_error "快照目录不存在: $snapshot_dir"
        return 1
    fi

    log_warning "开始系统快照恢复: $snapshot_name"
    log_warning "此操作将修改系统配置文件，建议在测试环境中进行"

    # 确认操作
    echo "警告：此操作将修改系统配置文件！"
    read -p "是否继续？(y/N): " confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        log_info "操作已取消"
        return 1
    fi

    # 从info.txt读取元数据
    if [[ -f "$snapshot_dir/info.txt" ]]; then
        local snapshot_date
        snapshot_date=$(grep "^# Created:" "$snapshot_dir/info.txt" | cut -d: -f2 | xargs)
        log_info "恢复快照创建时间: $snapshot_date"
    fi

    # 恢复配置文件
    if [[ -d "$snapshot_dir" ]]; then
        for config_file in "$snapshot_dir"/*; do
            if [[ -f "$config_file" && "$(basename "$config_file")" != "info.txt" ]]; then
                local target_path="/etc/$(basename "$config_file")"
                cp "$config_file" "$target_path"
                log_info "恢复配置文件: $target_path"
            fi
        done
    fi

    log_success "系统快照恢复完成: $snapshot_name"
    return 0
}

# 清理旧备份
cleanup_old_backups() {
    local retention_days="${1:-$BACKUP_RETENTION_DAYS}"

    log_info "清理 $retention_days 天前的旧备份..."

    # 查找并删除旧备份
    local deleted_count=0
    while IFS= read -r -d '' backup_file; do
        rm "$backup_file"
        ((deleted_count++))
        log_debug "已删除旧备份: $(basename "$backup_file")"
    done < <(find "$BACKUP_BASE_DIR" -name "*.bak" -type f -mtime +"$retention_days" -print0)

    # 查找并删除旧快照
    local deleted_snapshots=0
    while IFS= read -r -d '' snapshot_dir; do
        rm -rf "$snapshot_dir"
        ((deleted_snapshots++))
        log_debug "已删除旧快照: $(basename "$snapshot_dir")"
    done < <(find "$BACKUP_BASE_DIR/snapshots" -type d -mtime +"$retention_days" -print0 2>/dev/null)

    log_success "备份清理完成: 删除 $deleted_count 个备份文件和 $deleted_snapshots 个快照"
    return 0
}

# 列出所有备份
list_backups() {
    echo "可用备份列表:"
    echo "================"

    if [[ -d "$BACKUP_BASE_DIR" ]]; then
        find "$BACKUP_BASE_DIR" -name "*.bak" -type f -exec basename {} \; | sort
    else
        echo "无备份文件"
    fi

    echo ""
    echo "可用快照列表:"
    echo "==============="

    if [[ -d "$BACKUP_BASE_DIR/snapshots" ]]; then
        find "$BACKUP_BASE_DIR/snapshots" -type d -maxdepth 1 -exec basename {} \; | grep -v "snapshots$" | sort
    else
        echo "无快照"
    fi
}

# 备份验证
verify_backup() {
    local backup_file="$1"

    require_param "$backup_file" "备份文件路径"

    if [[ ! -f "$backup_file" ]]; then
        log_error "备份文件不存在: $backup_file"
        return 1
    fi

    log_info "验证备份文件: $(basename "$backup_file")"

    # 检查备份文件格式
    if ! grep -q "^# Backup Metadata" "$backup_file"; then
        log_error "备份文件格式错误: $backup_file"
        return 1
    fi

    # 检查内容分隔符
    if ! grep -q "^---.*-CONTENT---$" "$backup_file"; then
        log_error "备份文件缺少内容分隔符: $backup_file"
        return 1
    fi

    # 提取原始校验和
    local stored_checksum
    stored_checksum=$(grep "^# Checksum:" "$backup_file" | cut -d: -f2 | xargs)

    if [[ -n "$stored_checksum" ]]; then
        # 提取备份内容
        local temp_content
        if temp_content=$(extract_backup_content "$backup_file"); then
            # 计算当前内容的校验和
            local current_checksum
            current_checksum=$(echo "$temp_content" | sha256sum | cut -d' ' -f1)

            if [[ "$stored_checksum" == "$current_checksum" ]]; then
                log_success "备份文件验证通过: $backup_file"
                return 0
            else
                log_error "备份文件校验和不匹配: $backup_file"
                log_error "期望: $stored_checksum"
                log_error "实际: $current_checksum"
                return 1
            fi
        else
            log_error "无法验证备份内容: $backup_file"
            return 1
        fi
    else
        log_warning "备份文件缺少校验和信息: $backup_file"
        return 0
    fi
}

# 创建备份报告
generate_backup_report() {
    local report_file="${1:-$BACKUP_BASE_DIR/backup_report.json}"

    log_info "生成备份报告..."

    # 收集备份统计信息
    local total_backups
    total_backups=$(find "$BACKUP_BASE_DIR" -name "*.bak" -type f | wc -l)

    local total_size
    total_size=$(find "$BACKUP_BASE_DIR" -name "*.bak" -type f -exec stat -c%s {} \; 2>/dev/null | awk '{sum+=$1} END {print sum+0}')

    local snapshot_count
    snapshot_count=$(find "$BACKUP_BASE_DIR/snapshots" -type d -maxdepth 1 | wc -l)

    # 创建报告内容
    local report_content
    report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "summary": {
      "total_backups": $total_backups,
      "total_size_bytes": $total_size,
      "snapshot_count": $snapshot_count,
      "backup_location": "$BACKUP_BASE_DIR"
    },
    "recent_backups": [
EOF

    # 添加最近的备份信息
    local recent_backups=""
    while IFS= read -r backup_file; do
        if [[ -n "$backup_file" ]]; then
            local filename
            local timestamp
            local checksum
            filename=$(basename "$backup_file")
            timestamp=$(stat -c %y "$backup_file" 2>/dev/null | cut -d' ' -f1,2 | tr ' ' 'T')
            checksum=$(grep "^# Checksum:" "$backup_file" | cut -d: -f2 | xargs 2>/dev/null || echo "unknown")

            if [[ -n "$recent_backups" ]]; then
                recent_backups="$recent_backups,"
            fi
            recent_backups="$recent_backups{
        \"filename\": \"$filename\",
        \"timestamp\": \"$timestamp\",
        \"checksum\": \"$checksum\"
      }"
        fi
    done < <(find "$BACKUP_BASE_DIR" -name "*.bak" -type f -mtime -7 | sort -r | head -5)

    report_content="$report_content$recent_backups
    ],
    \"configuration\": {
      \"retention_days\": $BACKUP_RETENTION_DAYS,
      \"compression\": \"$BACKUP_COMPRESSION\",
      \"encryption\": $BACKUP_ENCRYPTION
    }
  }
}"
)

    # 保存报告
    echo "$report_content" > "$report_file"
    log_success "备份报告生成成功: $report_file"
    return 0
}

# 主函数 - 显示备份系统信息
main() {
    echo "备份和恢复核心功能初始化完成"
    echo "功能包括:"
    echo "  - 配置文件备份与恢复"
    echo "  - 系统快照创建与恢复"
    echo "  - 增量和完整备份支持"
    echo "  - 备份文件验证"
    echo "  - 自动清理旧备份"
    echo "  - 备份报告生成"
}

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_backup_system

    # 参数解析（主要用于测试和调试）
    while [[ $# -gt 0 ]]; do
        case $1 in
            -b|--backup-config)
                backup_config_file "$2" "$3" "$4"
                shift 4
                ;;
            -r|--restore-config)
                restore_config_file "$2" "$3" "$4"
                shift 4
                ;;
            -s|--snapshot)
                create_system_snapshot "$2"
                shift 2
                ;;
            -l|--list)
                list_backups
                shift
                ;;
            -c|--cleanup)
                cleanup_old_backups "$2"
                shift 2
                ;;
            -v|--verify)
                verify_backup "$2"
                shift 2
                ;;
            --report)
                generate_backup_report "$2"
                shift 2
                ;;
            -h|--help)
                echo "用法: $0 [选项]"
                echo "选项:"
                echo "  -b, --backup-config FILE [NAME] [TYPE]  备份配置文件"
                echo "  -r, --restore-config BACKUP [TARGET] [FORCE]  恢复配置文件"
                echo "  -s, --snapshot [NAME]                   创建系统快照"
                echo "  -l, --list                             列出所有备份"
                echo "  -c, --cleanup [DAYS]                    清理旧备份"
                echo "  -v, --verify BACKUP                     验证备份文件"
                echo "  --report [FILE]                         生成备份报告"
                echo "  -h, --help                             显示帮助"
                exit 0
                ;;
            *)
                error_exit "未知参数: $1"
                ;;
        esac
    done

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi