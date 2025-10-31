#!/usr/bin/env bash
# Project Sentinel - Backup Verifier
# 功能：自动校验备份完整性并输出诊断结果

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BACKUP_ROOT="${BACKUP_ROOT:-${REPO_ROOT}/configs/backup}"
METADATA_DIR="${METADATA_DIR:-${BACKUP_ROOT}/metadata}"
ARCHIVE_DIR="${ARCHIVE_DIR:-${BACKUP_ROOT}/archives}"
OUTPUT_FORMAT="text"
TARGET_TIMESTAMP=""

log_info()  { printf '[INFO] %s\n' "$*"; }
log_warn()  { printf '[WARN] %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        log_error "jq 未安装，无法校验备份"
        exit 1
    fi
}

list_backups() {
    require_jq
    find "$METADATA_DIR" -maxdepth 1 -type f -name "*.json" -printf '%f\n' | sort
}

verify_metadata_file() {
    local metadata_file="$1"
    local issues=0
    local timestamp
    timestamp="$(basename "$metadata_file" .json)"

    local status
    status=$(jq -r '.backup_info.status // "unknown"' "$metadata_file")
    if [[ "$status" != "completed" ]]; then
        log_warn "备份 $timestamp 状态为 $status"
        ((issues++))
    fi

    local total_files recorded_files
    total_files=$(jq -r '.statistics.total_files // 0' "$metadata_file")
    recorded_files=$(jq -r '.files | length' "$metadata_file")
    if [[ "$total_files" -gt 0 && "$recorded_files" -ne "$total_files" ]]; then
        log_warn "备份 $timestamp 文件数量不一致 (统计: $total_files, 记录: $recorded_files)"
        ((issues++))
    fi

    local archive_dir="${ARCHIVE_DIR}/${timestamp}"
    if [[ ! -d "$archive_dir" ]]; then
        log_warn "备份 $timestamp 缺少归档目录: $archive_dir"
        ((issues++))
    fi

    local files_missing=0
    mapfile -t recorded_paths < <(jq -r '.files[].path? // empty' "$metadata_file")
    for rel_path in "${recorded_paths[@]}"; do
        [[ -z "$rel_path" ]] && continue
        if [[ ! -e "${archive_dir}/${rel_path}" ]]; then
            log_warn "备份 $timestamp 缺少文件: $rel_path"
            files_missing=1
        fi
    done
    if [[ $files_missing -eq 1 ]]; then
        ((issues++))
    fi

    if [[ "$OUTPUT_FORMAT" == "json" ]]; then
        jq --arg ts "$timestamp" --arg status "$status" '
            .backup_info.timestamp = $ts
        ' "$metadata_file"
    else
        if [[ $issues -eq 0 ]]; then
            log_info "备份 $timestamp 校验通过"
        else
            log_warn "备份 $timestamp 校验发现 $issues 个问题"
        fi
    fi

    return $issues
}

verify_all() {
    local failures=0
    local metadata_files=()
    while IFS= read -r file; do
        metadata_files+=("$file")
    done < <(find "$METADATA_DIR" -maxdepth 1 -type f -name "*.json" | sort)

    if [[ ${#metadata_files[@]} -eq 0 ]]; then
        log_warn "未找到备份元数据文件"
        return 1
    fi

    local file
    for file in "${metadata_files[@]}"; do
        if ! verify_metadata_file "$file"; then
            ((failures++))
        fi
    done

    return $failures
}

print_help() {
    cat <<'EOF'
备份校验脚本

Usage: backup_verifier.sh [OPTIONS]

Options:
  --verify [TIMESTAMP]  校验指定备份（默认全部）
  --list                列出可用备份时间戳
  --json                以JSON格式输出校验结果
  --help                显示帮助信息

示例:
  ./scripts/backup_verifier.sh --list
  ./scripts/backup_verifier.sh --verify 20251030_101500
  ./scripts/backup_verifier.sh --verify --json
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --verify)
                if [[ -n "${2:-}" && "$2" != "--"* ]]; then
                    TARGET_TIMESTAMP="$2"
                    shift 2
                else
                    TARGET_TIMESTAMP="ALL"
                    shift
                fi
                ;;
            --list)
                list_backups
                exit 0
                ;;
            --json)
                OUTPUT_FORMAT="json"
                shift
                ;;
            --help|-h)
                print_help
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                print_help
                exit 1
                ;;
        esac
    done
}

main() {
    parse_args "$@"
    require_jq

    if [[ ! -d "$METADATA_DIR" ]]; then
        log_warn "未找到元数据目录: $METADATA_DIR"
        exit 1
    fi

    if [[ "$TARGET_TIMESTAMP" == "ALL" || -z "$TARGET_TIMESTAMP" ]]; then
        verify_all
        exit $?
    else
        local metadata_file="${METADATA_DIR}/${TARGET_TIMESTAMP}.json"
        if [[ ! -f "$metadata_file" ]]; then
            log_error "未找到指定时间戳的元数据文件: $metadata_file"
            exit 1
        fi
        verify_metadata_file "$metadata_file"
        exit $?
    fi
}

main "$@"
