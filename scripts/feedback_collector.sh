#!/usr/bin/env bash
# Project Sentinel - Feedback Collector
# 功能：收集用户反馈并保存到日志

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
FEEDBACK_LOG="${REPO_ROOT}/logs/feedback.log"

PROMPT_MESSAGE="请简要描述体验 (直接回车跳过): "
RATING=""
COMMENT=""

log_info() { printf '[INFO] %s\n' "$*"; }

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --rating)
                RATING="$2"
                shift 2
                ;;
            --comment)
                COMMENT="$2"
                shift 2
                ;;
            --prompt)
                PROMPT_MESSAGE="$2"
                shift 2
                ;;
            --help|-h)
                cat <<'EOF'
反馈收集脚本

Usage: feedback_collector.sh [OPTIONS]

Options:
  --rating N          直接提供评分 (1-5)
  --comment TEXT      直接提供文字反馈
  --prompt TEXT       自定义提示语
  --help              显示帮助信息

示例:
  ./scripts/feedback_collector.sh --rating 5 --comment "安装体验良好"
EOF
                exit 0
                ;;
            *)
                log_info "未知参数: $1"
                exit 1
                ;;
        esac
    done
}

read_interactive_feedback() {
    if [[ -z "$RATING" ]]; then
        read -r -p "请为本次操作打分 (1-5，可跳过): " RATING || true
    fi
    if [[ -z "$COMMENT" ]]; then
        read -r -p "$PROMPT_MESSAGE" COMMENT || true
    fi
}

write_feedback() {
    mkdir -p "$(dirname "$FEEDBACK_LOG")"
    printf '%s\trating=%s\tcomment=%s\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        "${RATING:-n/a}" \
        "${COMMENT:-}" >> "$FEEDBACK_LOG"
    log_info "感谢反馈！记录已保存。"
}

main() {
    parse_args "$@"
    if [[ -z "$COMMENT" && -z "$RATING" ]]; then
        read_interactive_feedback
    fi
    write_feedback
}

main "$@"
