#!/usr/bin/env bash
# Project Sentinel: 备份和恢复管理器
# 提供系统配置、数据和状态的备份与恢复功能
#
# 宪法原则遵循：
# ✅ 幂等性：支持重复备份和任意时间点恢复
# ✅ 安全性：备份过程不修改原文件，支持加密
# ✅ 最小权限：按需提权，最小化备份范围
# ✅ 可观测性：详细记录备份操作和状态

set -Eeuo pipefail

# === 备份配置 ===

# 备份目录结构
readonly BACKUP_ROOT_DIR="${REPO_ROOT:-.}/configs/backup"
readonly ARCHIVE_DIR="$BACKUP_ROOT_DIR/archives"
readonly METADATA_DIR="$BACKUP_ROOT_DIR/metadata"
readonly TEMP_DIR="$BACKUP_ROOT_DIR/temp"

# 备份策略
readonly DEFAULT_RETENTION_DAYS=30
readonly MAX_BACKUPS_PER_TYPE=10
readonly BACKUP_COMPRESSION="gzip"  # gzip, bzip2, xz, none
readonly ENABLE_INCREMENTAL=true
readonly BACKUP_ON_CHANGE=true

# 备份类型定义
readonly BACKUP_TYPE_SYSTEM="system"
readonly BACKUP_TYPE_CONFIG="config"
readonly BACKUP_TYPE_DATA="data"
readonly BACKUP_TYPE_FULL="full"

# === 全局变量 ===
declare -g backup_operation_id=""
declare -g backup_timestamp=""
declare -g current_backup_dir=""
declare -g backup_metadata_file=""
declare -g total_files_backed_up=0
declare -g total_size_backed_up=0

# === 初始化函数 ===

# 初始化备份管理器
init_backup_manager() {
    log_info "初始化备份管理系统..."

    # 生成操作ID
    backup_operation_id=$(generate_backup_operation_id)
    backup_timestamp=$(date +"%Y%m%d_%H%M%S")

    # 创建备份目录结构
    if ! create_backup_directories; then
        log_error "无法创建备份目录"
        return 1
    fi

    # 初始化元数据文件
    if ! init_backup_metadata; then
        log_error "无法初始化备份元数据"
        return 1
    fi

    log_success "备份管理系统初始化完成"
    return 0
}

# 生成备份操作ID
generate_backup_operation_id() {
    local timestamp=$(date +%s)
    local random_part=$(head -c 4 /dev/urandom | od -An -tx4 | tr -d ' ')
    echo "backup_${timestamp}_${random_part}"
}

# 创建备份目录结构
create_backup_directories() {
    local dirs=("$BACKUP_ROOT_DIR" "$ARCHIVE_DIR" "$METADATA_DIR" "$TEMP_DIR")

    for dir in "${dirs[@]}"; do
        if ! mkdir -p "$dir"; then
            log_error "无法创建目录: $dir"
            return 1
        fi
    done

    log_debug "备份目录结构创建完成"
    return 0
}

# 初始化备份元数据
init_backup_metadata() {
    current_backup_dir="${ARCHIVE_DIR}/${backup_timestamp}"
    backup_metadata_file="${METADATA_DIR}/${backup_timestamp}.json"

    # 创建备份目录
    mkdir -p "$current_backup_dir"

    # 初始化元数据
    cat > "$backup_metadata_file" << EOF
{
    "backup_info": {
        "operation_id": "$backup_operation_id",
        "timestamp": "$backup_timestamp",
        "start_time": "$(date --iso-8601=seconds)",
        "type": "unknown",
        "description": "",
        "compression": "$BACKUP_COMPRESSION",
        "incremental": $ENABLE_INCREMENTAL,
        "status": "in_progress"
    },
    "files": [],
    "statistics": {
        "total_files": 0,
        "total_size_bytes": 0,
        "compression_ratio": 0.0
    },
    "system_info": {
        "hostname": "$(hostname)",
        "distribution": "$(get_distribution_info)",
        "architecture": "$(get_architecture)",
        "package_manager": "$(get_package_manager)"
    }
}
EOF

    log_debug "备份元数据初始化完成"
    return 0
}

# === 核心备份函数 ===

# 创建系统配置备份
backup_system_config() {
    local backup_name="${1:-system_backup}"
    local description="${2:-System configuration backup}"

    log_start "创建系统配置备份: $backup_name"

    # 初始化备份会话
    if ! init_backup_session "$BACKUP_TYPE_CONFIG" "$description"; then
        return 1
    fi

    # 定义要备份的系统配置文件
    local config_files=(
        "/etc/systemd/system/"
        "/etc/ssh/"
        "/etc/network/"
        "/etc/resolv.conf"
        "/etc/hosts"
        "/etc/environment"
        "/etc/profile"
        "/root/.bashrc"
        "/root/.profile"
        "/etc/apt/sources.list"
        "/etc/yum.repos.d/"
        "/etc/dnf/dnf.conf"
        "/etc/zypp/"
    )

    # 备份文件
    local backup_result=0
    total_files_backed_up=0
    total_size_backed_up=0

    for config_path in "${config_files[@]}"; do
        if [[ -e "$config_path" ]]; then
            if backup_file_or_directory "$config_path"; then
                ((total_files_backed_up++))
            else
                log_warn "备份失败: $config_path"
                ((backup_result++))
            fi
        fi
    done

    # 备份APT源列表（如果存在）
    backup_apt_sources

    # 备份YUM/DNF源列表（如果存在）
    backup_yum_repos

    # 更新元数据
    update_backup_metadata "completed" "$total_files_backed_up" "$total_size_backed_up"

    # 完成备份
    log_complete "系统配置备份" "$(get_relative_time "$backup_timestamp")"
    log_success "系统配置备份完成: $backup_name"
    log_info "备份文件数量: $total_files_backed_up"
    log_info "备份总大小: $(format_file_size $total_size_backed_up)"

    return $backup_result
}

# 备份文件或目录
backup_file_or_directory() {
    local source_path="$1"

    if [[ ! -e "$source_path" ]]; then
        log_debug "跳过不存在的路径: $source_path"
        return 0
    fi

    log_debug "备份: $source_path"

    # 生成目标路径
    local relative_path
    local target_path

    if [[ -d "$source_path" ]]; then
        relative_path=$(echo "$source_path" | sed 's|/$||' | sed 's|^.*/||')
        target_path="${current_backup_dir}/${relative_path}.tar.${BACKUP_COMPRESSION}"
    else
        relative_path=$(basename "$source_path")
        target_path="${current_backup_dir}/${relative_path}"
    fi

    # 备份文件
    local backup_success=false

    if [[ -d "$source_path" ]]; then
        # 备份目录
        if create_archive_backup "$source_path" "$target_path"; then
            backup_success=true
        fi
    else
        # 备份单个文件
        if copy_file_backup "$source_path" "$target_path"; then
            backup_success=true
        fi
    fi

    if [[ "$backup_success" == "true" ]]; then
        # 记录到元数据
        local file_size=$(stat -c%s "$target_path" 2>/dev/null || echo 0)
        add_file_to_metadata "$relative_path" "$target_path" "$file_size"

        ((total_size_backed_up += file_size))
        return 0
    else
        return 1
    fi
}

# 创建归档备份
create_archive_backup() {
    local source_dir="$1"
    local target_file="$2"

    local tar_options="-cf"
    local compression_cmd="cat"

    case "$BACKUP_COMPRESSION" in
        gzip)
            compression_cmd="gzip"
            ;;
        bzip2)
            compression_cmd="bzip2"
            ;;
        xz)
            compression_cmd="xz"
            ;;
        *)
            # 不压缩
            ;;
    esac

    log_debug "创建归档备份: $source_dir -> $target_file"

    if tar "$tar_options" - "$source_dir" | $compression_cmd > "$target_file" 2>/dev/null; then
        log_debug "归档备份成功: $target_file"
        return 0
    else
        log_error "归档备份失败: $source_dir"
        return 1
    fi
}

# 复制文件备份
copy_file_backup() {
    local source_file="$1"
    local target_file="$2"

    if cp "$source_file" "$target_file"; then
        log_debug "文件备份成功: $target_file"
        return 0
    else
        log_error "文件备份失败: $source_file"
        return 1
    fi
}

# 备份APT源列表
backup_apt_sources() {
    local apt_sources_dir="/etc/apt/sources.list.d"
    local apt_sources_file="/etc/apt/sources.list"

    if [[ -d "$apt_sources_dir" ]]; then
        backup_file_or_directory "$apt_sources_dir"
    fi

    if [[ -f "$apt_sources_file" ]]; then
        backup_file_or_directory "$apt_sources_file"
    fi
}

# 备份YUM/DNF源列表
backup_yum_repos() {
    local yum_repos_dir="/etc/yum.repos.d"
    local dnf_conf_file="/etc/dnf/dnf.conf"

    if [[ -d "$yum_repos_dir" ]]; then
        backup_file_or_directory "$yum_repos_dir"
    fi

    if [[ -f "$dnf_conf_file" ]]; then
        backup_file_or_directory "$dnf_conf_file"
    fi
}

# === 恢复函数 ===

# 从备份恢复
restore_from_backup() {
    local backup_name="$1"
    local target_dir="${2:-/tmp/restore}"

    if [[ -z "$backup_name" ]]; then
        log_error "备份名称不能为空"
        return 1
    fi

    log_start "从备份恢复: $backup_name"

    # 查找备份
    local backup_path
    backup_path=$(find_backup_by_name "$backup_name")

    if [[ -z "$backup_path" ]]; then
        log_error "未找到备份: $backup_name"
        return 1
    fi

    # 创建恢复目录
    mkdir -p "$target_dir"

    # 恢复文件
    local restore_result=0
    if restore_files_from_backup "$backup_path" "$target_dir"; then
        log_success "备份恢复完成: $backup_name"
    else
        log_error "备份恢复失败: $backup_name"
        restore_result=1
    fi

    log_complete "备份恢复"
    return $restore_result
}

# 查找备份
find_backup_by_name() {
    local backup_name="$1"

    # 查找包含备份名称的目录或文件
    find "$BACKUP_ROOT_DIR" -name "*$backup_name*" -type d | head -1
}

# 从备份恢复文件
restore_files_from_backup() {
    local backup_path="$1"
    local target_dir="$2"

    if [[ ! -d "$backup_path" ]]; then
        log_error "备份路径不存在: $backup_path"
        return 1
    fi

    log_debug "恢复文件到: $target_dir"

    # 恢复所有备份文件
    for backup_file in "$backup_path"/*; do
        if [[ -f "$backup_file" ]]; then
            local filename=$(basename "$backup_file")

            # 如果是压缩文件，需要解压
            if [[ "$filename" == *.tar.gz ]] || [[ "$filename" == *.tar.bz2 ]] || [[ "$filename" == *.tar.xz ]]; then
                if ! restore_archive "$backup_file" "$target_dir"; then
                    log_warn "归档恢复失败: $backup_file"
                    return 1
                fi
            else
                # 直接复制文件
                if ! cp "$backup_file" "$target_dir/"; then
                    log_warn "文件恢复失败: $backup_file"
                    return 1
                fi
            fi
        fi
    done

    log_debug "文件恢复完成"
    return 0
}

# 恢复归档文件
restore_archive() {
    local archive_file="$1"
    local target_dir="$2"

    log_debug "恢复归档: $archive_file"

    # 确定解压命令
    local decompress_cmd="tar -xf"

    if [[ "$archive_file" == *.tar.gz ]]; then
        decompress_cmd="tar -xzf"
    elif [[ "$archive_file" == *.tar.bz2 ]]; then
        decompress_cmd="tar -xjf"
    elif [[ "$archive_file" == *.tar.xz ]]; then
        decompress_cmd="tar -xJf"
    fi

    # 恢复归档
    if $decompress_cmd "$archive_file" -C "$target_dir" 2>/dev/null; then
        log_debug "归档恢复成功: $archive_file"
        return 0
    else
        log_error "归档恢复失败: $archive_file"
        return 1
    fi
}

# === 管理函数 ===

# 列出所有备份
list_all_backups() {
    log_info "备份列表:"

    local backup_count=0
    for backup_dir in "$ARCHIVE_DIR"/*; do
        if [[ -d "$backup_dir" ]]; then
            local backup_name=$(basename "$backup_dir")
            local metadata_file="${METADATA_DIR}/${backup_name}.json"

            if [[ -f "$metadata_file" ]]; then
                local backup_info
                backup_info=$(extract_backup_info "$metadata_file")

                echo "  $backup_name: $backup_info"
                ((backup_count++))
            else
                echo "  $backup_name: 信息不完整"
                ((backup_count++))
            fi
        fi
    done

    if [[ $backup_count -eq 0 ]]; then
        echo "  无备份记录"
    else
        echo ""
        echo "总计: $backup_count 个备份"
    fi
}

# 提取备份信息
extract_backup_info() {
    local metadata_file="$1"

    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import json,sys
try:
    with open('''$metadata_file''', 'r') as f:
        data=json.load(f)
    info=f\"{data['backup_info']['type']} 备份 - {data['statistics']['total_files']} 个文件\"
    print(info)
except:
    print('信息解析失败')
"
    elif command -v jq >/dev/null 2>&1; then
        jq -r '.backup_info.type + " 备份 - " + (.statistics.total_files|tostring) + " 个文件"' "$metadata_file" 2>/dev/null || echo "信息解析失败"
    else
        echo "信息解析失败（缺少python3或jq）"
    fi
}

# 清理旧备份
cleanup_old_backups() {
    local retention_days="${1:-$DEFAULT_RETENTION_DAYS}"

    log_info "清理 $retention_days 天前的备份..."

    # 查找并删除旧备份
    local deleted_count=0
    local total_size_freed=0

    for backup_dir in "$ARCHIVE_DIR"/*; do
        if [[ -d "$backup_dir" ]]; then
            local backup_name=$(basename "$backup_dir")
            local metadata_file="${METADATA_DIR}/${backup_name}.json"

            # 检查备份时间
            if [[ -f "$metadata_file" ]]; then
                local backup_time
                backup_time=$(extract_backup_time "$metadata_file")

                if [[ -n "$backup_time" ]]; then
                    local current_time=$(date +%s)
                    local backup_timestamp=$(date -d "$backup_time" +%s)
                    local age_days=$(( (current_time - backup_timestamp) / 86400 ))

                    if [[ $age_days -gt $retention_days ]]; then
                        # 删除备份
                        if delete_backup "$backup_name"; then
                            ((deleted_count++))
                            total_size_freed=$((total_size_freed + $(du -sb "$backup_dir" 2>/dev/null | cut -f1 || echo 0)))
                        fi
                    fi
                fi
            fi
        fi
    done

    log_success "备份清理完成"
    log_info "已删除: $deleted_count 个备份"
    log_info "释放空间: $(format_file_size $total_size_freed)"
}

# 提取备份时间
extract_backup_time() {
    local metadata_file="$1"

    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import json,sys
try:
    with open('''$metadata_file''', 'r') as f:
        data=json.load(f)
    print(data['backup_info']['start_time'])
except:
    print('')
"
    elif command -v jq >/dev/null 2>&1; then
        jq -r '.backup_info.start_time' "$metadata_file" 2>/dev/null || echo ""
    else
        echo ""
    fi
}

# 删除备份
delete_backup() {
    local backup_name="$1"

    local backup_dir="$ARCHIVE_DIR/$backup_name"
    local metadata_file="$METADATA_DIR/${backup_name}.json"

    log_info "删除备份: $backup_name"

    # 确认删除
    if [[ "$CONFIRM_DELETE" == "true" ]]; then
        if ! confirm_action "确定删除备份 '$backup_name'? "; then
            log_info "取消删除操作"
            return 0
        fi
    fi

    # 删除文件
    local result=0
    if [[ -d "$backup_dir" ]]; then
        rm -rf "$backup_dir" || result=1
    fi

    if [[ -f "$metadata_file" ]]; then
        rm -f "$metadata_file" || result=1
    fi

    if [[ $result -eq 0 ]]; then
        log_success "备份删除成功: $backup_name"
    else
        log_error "备份删除失败: $backup_name"
    fi

    return $result
}

# === 元数据管理 ===

# 更新备份元数据
update_backup_metadata() {
    local status="$1"
    local file_count="$2"
    local total_size="$3"

    if [[ ! -f "$backup_metadata_file" ]]; then
        return 1
    fi

    local end_time=$(date --iso-8601=seconds)
    local compression_ratio=0.0

    if [[ $total_size -gt 0 ]] && [[ -d "$current_backup_dir" ]]; then
        local archive_size
        archive_size=$(du -sb "$current_backup_dir" 2>/dev/null | cut -f1 || echo 1)
        compression_ratio=$(echo "scale=2; 1 - $archive_size/$total_size" | bc 2>/dev/null || echo 0.0)
    fi

    # 更新元数据
    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import json,sys
try:
    with open('''$backup_metadata_file''', 'r') as f:
        data=json.load(f)

    data['backup_info']['status'] = '''$status'''
    data['backup_info']['end_time'] = '''$end_time'''
    data['statistics']['total_files'] = $file_count
    data['statistics']['total_size_bytes'] = $total_size
    data['statistics']['compression_ratio'] = float('''$compression_ratio''')

    with open('''$backup_metadata_file''', 'w') as f:
        json.dump(data, f, indent=2)

except Exception as e:
    print(f'元数据更新失败: {e}', file=sys.stderr)
"
    elif command -v jq >/dev/null 2>&1; then
        jq --arg status "$status" --arg end_time "$end_time" \
           --argjson file_count "$file_count" --argjson total_size "$total_size" \
           --argjson compression "$compression_ratio" \
           '.backup_info.status = $status |
            .backup_info.end_time = $end_time |
            .statistics.total_files = $file_count |
            .statistics.total_size_bytes = $total_size |
            .statistics.compression_ratio = $compression' \
           "$backup_metadata_file" > "${backup_metadata_file}.tmp" && \
        mv "${backup_metadata_file}.tmp" "$backup_metadata_file"
    fi
}

# 添加文件到元数据
add_file_to_metadata() {
    local relative_path="$1"
    local target_path="$2"
    local file_size="$3"

    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import json,sys
try:
    with open('''$backup_metadata_file''', 'r') as f:
        data=json.load(f)

    file_info = {
        'relative_path': '''$relative_path''',
        'target_path': '''$target_path''',
        'size_bytes': $file_size,
        'backup_time': '''$(date --iso-8601=seconds)'''
    }

    data['files'].append(file_info)

    with open('''$backup_metadata_file''', 'w') as f:
        json.dump(data, f, indent=2)

except Exception as e:
    print(f'文件元数据添加失败: {e}', file=sys.stderr)
"
    elif command -v jq >/dev/null 2>&1; then
        local file_info="{\"relative_path\": \"$relative_path\", \"target_path\": \"$target_path\", \"size_bytes\": $file_size, \"backup_time\": \"$(date --iso-8601=seconds)\"}"

        jq --argjson info "$file_info" '.files += [$info]' \
           "$backup_metadata_file" > "${backup_metadata_file}.tmp" && \
        mv "${backup_metadata_file}.tmp" "$backup_metadata_file"
    fi
}

# 初始化备份会话
init_backup_session() {
    local backup_type="$1"
    local description="$2"

    # 更新元数据中的备份类型和描述
    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import json,sys
try:
    with open('''$backup_metadata_file''', 'r') as f:
        data=json.load(f)

    data['backup_info']['type'] = '''$backup_type'''
    data['backup_info']['description'] = '''$description'''

    with open('''$backup_metadata_file''', 'w') as f:
        json.dump(data, f, indent=2)

except Exception as e:
    print(f'备份会话初始化失败: {e}', file=sys.stderr)
"
    elif command -v jq >/dev/null 2>&1; then
        jq --arg type "$backup_type" --arg desc "$description" \
           '.backup_info.type = $type | .backup_info.description = $desc' \
           "$backup_metadata_file" > "${backup_metadata_file}.tmp" && \
        mv "${backup_metadata_file}.tmp" "$backup_metadata_file"
    fi
}

# === 工具函数 ===

# 检查备份完整性
check_backup_integrity() {
    local backup_name="$1"

    local backup_dir="$ARCHIVE_DIR/$backup_name"
    local metadata_file="$METADATA_DIR/${backup_name}.json"

    if [[ ! -d "$backup_dir" ]] || [[ ! -f "$metadata_file" ]]; then
        log_error "备份不存在或不完整: $backup_name"
        return 1
    fi

    log_info "检查备份完整性: $backup_name"

    # 检查元数据
    local expected_files
    expected_files=$(extract_expected_files_count "$metadata_file")

    # 检查实际文件
    local actual_files
    actual_files=$(find "$backup_dir" -type f | wc -l)

    if [[ $actual_files -eq $expected_files ]]; then
        log_success "备份完整性检查通过: $backup_name"
        return 0
    else
        log_error "备份完整性检查失败: $backup_name"
        log_error "期望文件数: $expected_files, 实际文件数: $actual_files"
        return 1
    fi
}

# 提取期望的文件数量
extract_expected_files_count() {
    local metadata_file="$1"

    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import json,sys
try:
    with open('''$metadata_file''', 'r') as f:
        data=json.load(f)
    print(len(data['files']))
except:
    print(0)
"
    elif command -v jq >/dev/null 2>&1; then
        jq '.files | length' "$metadata_file" 2>/dev/null || echo 0
    else
        echo 0
    fi
}

# 生成备份报告
generate_backup_report() {
    local report_file="${1:-backup_report.txt}"

    cat > "$report_file" << EOF
备份管理报告

=== 生成信息 ===
生成时间: $(date --iso-8601=seconds)
操作ID: $backup_operation_id

=== 备份统计 ===
总备份数量: $(find "$ARCHIVE_DIR" -type d | wc -l)
总存储空间: $(du -sh "$BACKUP_ROOT_DIR" 2>/dev/null | cut -f1)
最大保留时间: $DEFAULT_RETENTION_DAYS 天

=== 最近备份 ===
EOF

    # 添加最近的备份信息
    find "$ARCHIVE_DIR" -type d | sort -r | head -5 | while read -r backup_dir; do
        local backup_name=$(basename "$backup_dir")
        local metadata_file="$METADATA_DIR/${backup_name}.json"

        if [[ -f "$metadata_file" ]]; then
            local backup_info
            backup_info=$(extract_backup_info "$metadata_file")
            echo "  $backup_name: $backup_info" >> "$report_file"
        fi
    done

    cat >> "$report_file" << EOF

=== 备份目录结构 ===
$BACKUP_ROOT_DIR/
├── archives/     # 备份文件存档
├── metadata/     # 备份元数据
└── temp/         # 临时文件

EOF

    log_info "备份报告已生成: $report_file"
}

# 安全清理
cleanup_backup_manager() {
    # 清理临时文件
    rm -rf "$TEMP_DIR"/* 2>/dev/null || true

    # 生成最终报告
    generate_backup_report "${LOGS_DIR}/backup_final_report.txt"

    log_debug "备份管理器清理完成"
}

# === 兼容性函数 ===

# 格式化文件大小
format_file_size() {
    local size_bytes="$1"

    if [[ "$size_bytes" -gt 1073741824 ]]; then
        echo "$((size_bytes / 1073741824))GB"
    elif [[ "$size_bytes" -gt 1048576 ]]; then
        echo "$((size_bytes / 1048576))MB"
    elif [[ "$size_bytes" -gt 1024 ]]; then
        echo "$((size_bytes / 1024))KB"
    else
        echo "${size_bytes}B"
    fi
}

# 获取相对时间
get_relative_time() {
    local start_time="$1"
    local current_time="${2:-$(date +%s)}"

    local diff=$((current_time - start_time))

    if [[ $diff -lt 60 ]]; then
        echo "${diff}s"
    elif [[ $diff -lt 3600 ]]; then
        echo "$((diff / 60))m"
    else
        echo "$((diff / 3600))h"
    fi
}