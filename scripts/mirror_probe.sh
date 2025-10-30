#!/usr/bin/env bash
# Project Sentinel: 镜像源探测脚本
# 功能：探测常用镜像站连通性、响应时间，并给出推荐

set -euo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly LOG_DIR="${REPO_ROOT}/logs"

declare -Ag MIRROR_CONFIGS=(
    [tuna]="https://mirrors.tuna.tsinghua.edu.cn"
    [ustc]="https://mirrors.ustc.edu.cn"
    [aliyun]="https://mirrors.aliyun.com"
    [huawei]="https://mirrors.huaweicloud.com"
)

declare -Ag DISTRIBUTION_PATHS=(
    [ubuntu]="ubuntu/"
    [debian]="debian/"
    [centos]="centos/"
    [rocky]="rocky/"
    [fedora]="fedora/"
    [opensuse]="opensuse/"
)

readonly ORDERED_MIRRORS=(tuna ustc aliyun huawei)
readonly ORDERED_DISTRIBUTIONS=(ubuntu debian centos rocky fedora opensuse)

readonly DEFAULT_TIMEOUT=3
readonly DEFAULT_RETRIES=3
readonly DEFAULT_CONCURRENCY=3

# === 全局变量 ===
REQUEST_TIMEOUT=$DEFAULT_TIMEOUT
RETRY_COUNT=$DEFAULT_RETRIES
MAX_CONCURRENCY=$DEFAULT_CONCURRENCY
VERBOSE=false
OUTPUT_FILE=""
TARGET_DISTRIBUTION=""
TARGET_MIRROR=""
TEST_ALL=false
HTTP_CLIENT=""
HTTP_CLIENT_ARGS=()
RESULTS=()
TMP_RESULT_DIR=""

# === 清理 ===
cleanup() {
    if [[ -n "${TMP_RESULT_DIR:-}" && -d "$TMP_RESULT_DIR" ]]; then
        rm -rf "$TMP_RESULT_DIR"
    fi
}
trap cleanup EXIT

# === 日志函数（ASCII） ===
log_info()   { printf '[INFO] %s\n' "$*"; }
log_warn()   { printf '[WARN] %s\n' "$*" >&2; }
log_error()  { printf '[ERROR] %s\n' "$*" >&2; }
log_debug()  { if [[ "$VERBOSE" == "true" ]]; then printf '[DEBUG] %s\n' "$*"; fi; }
log_success(){ printf '[OK] %s\n' "$*"; }

# === 帮助信息 ===
show_help() {
    cat <<'EOF'
镜像源探测脚本

用法:
  mirror_probe.sh [OPTIONS]

主要选项:
  --distribution DISTRO   指定发行版 (ubuntu|debian|centos|rocky|fedora|opensuse)
  --mirror MIRROR         指定镜像站 (tuna|ustc|aliyun|huawei)
  --test-all              测试全部镜像站
  --timeout SECONDS       设置超时时间 (默认: 3)
  --retries COUNT         重试次数 (默认: 3)
  --concurrent COUNT      并发测试的最大数量 (默认: 3)
  --output FILE           以JSON格式保存结果
  --verbose               输出详细调试信息
  --help                  显示本帮助

示例:
  ./mirror_probe.sh --distribution ubuntu
  ./mirror_probe.sh --mirror tuna --test-all
  ./mirror_probe.sh --distribution rocky --timeout 5 --verbose
EOF
}

# === 工具函数 ===
determine_http_client() {
    if command -v curl >/dev/null 2>&1; then
        HTTP_CLIENT="curl"
        HTTP_CLIENT_ARGS=(--silent --show-error --fail --location --connect-timeout "$REQUEST_TIMEOUT" --max-time "$REQUEST_TIMEOUT" --output /dev/null)
    elif command -v wget >/dev/null 2>&1; then
        HTTP_CLIENT="wget"
        HTTP_CLIENT_ARGS=(--quiet --spider "--timeout=$REQUEST_TIMEOUT")
    else
        HTTP_CLIENT=""
    fi
}

perform_http_probe() {
    local url="$1"
    if [[ -z "$HTTP_CLIENT" ]]; then
        return 1
    fi

    if [[ "$HTTP_CLIENT" == "curl" ]]; then
        curl "${HTTP_CLIENT_ARGS[@]}" "$url"
    else
        wget "${HTTP_CLIENT_ARGS[@]}" "$url"
    fi
}

validate_positive_int() {
    local value="$1"
    local name="$2"
    if ! [[ "$value" =~ ^[0-9]+$ ]] || (( value <= 0 )); then
        log_error "$name 必须为正整数"
        exit 1
    fi
}

ensure_logs_dir() {
    mkdir -p "$LOG_DIR"
}

write_summary_log() {
    ensure_logs_dir
    local log_file="${LOG_DIR}/mirror_probe.log"
    local timestamp
    timestamp=$(date --iso-8601=seconds)
    local summary="$1"
    printf '[%s] %s\n' "$timestamp" "$summary" >>"$log_file"
}

normalize_distribution_key() {
    local key="$1"
    if [[ -n "${DISTRIBUTION_PATHS[$key]:-}" ]]; then
        echo "$key"
    else
        echo ""
    fi
}

detect_default_distribution() {
    local detected=""
    local detect_script="${REPO_ROOT}/scripts/distro_detect.sh"

    if [[ -x "$detect_script" ]]; then
        local json_output
        if json_output=$("$detect_script" --format json 2>/dev/null); then
            detected=$(printf '%s\n' "$json_output" | python3 - <<'PY' 2>/dev/null
import json,sys
try:
    data=json.load(sys.stdin)
    print(data.get("distribution",""))
except Exception:
    pass
PY
)
        fi
    fi

    if [[ -z "$detected" && -f /etc/os-release ]]; then
        detected=$(grep '^ID=' /etc/os-release | head -n1 | cut -d'=' -f2 | tr -d '"')
    fi

    detected=${detected,,}
    if [[ -z "$(normalize_distribution_key "$detected")" ]]; then
        log_warn "无法识别当前发行版，默认使用 ubuntu"
        detected="ubuntu"
    fi

    echo "$detected"
}

# === 参数解析 ===
parse_arguments() {
    local args=("$@")
    while [[ ${#args[@]} -gt 0 ]]; do
        case "${args[0]}" in
            --distribution)
                [[ ${#args[@]} -ge 2 ]] || { log_error "--distribution 缺少参数"; exit 1; }
                TARGET_DISTRIBUTION="${args[1],,}"
                args=("${args[@]:2}")
                ;;
            --mirror)
                [[ ${#args[@]} -ge 2 ]] || { log_error "--mirror 缺少参数"; exit 1; }
                TARGET_MIRROR="${args[1],,}"
                args=("${args[@]:2}")
                ;;
            --test-all)
                TEST_ALL=true
                args=("${args[@]:1}")
                ;;
            --timeout)
                [[ ${#args[@]} -ge 2 ]] || { log_error "--timeout 缺少参数"; exit 1; }
                validate_positive_int "${args[1]}" "超时时间"
                REQUEST_TIMEOUT="${args[1]}"
                args=("${args[@]:2}")
                ;;
            --retries)
                [[ ${#args[@]} -ge 2 ]] || { log_error "--retries 缺少参数"; exit 1; }
                validate_positive_int "${args[1]}" "重试次数"
                RETRY_COUNT="${args[1]}"
                args=("${args[@]:2}")
                ;;
            --concurrent)
                [[ ${#args[@]} -ge 2 ]] || { log_error "--concurrent 缺少参数"; exit 1; }
                validate_positive_int "${args[1]}" "并发数量"
                MAX_CONCURRENCY="${args[1]}"
                args=("${args[@]:2}")
                ;;
            --output)
                [[ ${#args[@]} -ge 2 ]] || { log_error "--output 缺少参数"; exit 1; }
                OUTPUT_FILE="${args[1]}"
                args=("${args[@]:2}")
                ;;
            --verbose)
                VERBOSE=true
                args=("${args[@]:1}")
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                log_error "未知参数: ${args[0]}"
                show_help
                exit 1
                ;;
        esac
    done
}

# === 测试执行 ===
probe_single() {
    local mirror="$1"
    local distribution="$2"
    local base_url="${MIRROR_CONFIGS[$mirror]:-}"
    local path="${DISTRIBUTION_PATHS[$distribution]:-${distribution}/}"

    if [[ -z "$base_url" ]]; then
        log_error "未知镜像站: $mirror"
        printf '%s|%s|failed|0|0|%s\n' "$mirror" "$distribution" "$mirror"
        return 1
    fi

    if [[ -z "$HTTP_CLIENT" ]]; then
        log_error "缺少 curl 或 wget，无法执行网络探测"
        printf '%s|%s|failed|0|0|%s\n' "$mirror" "$distribution" "$base_url/$path"
        return 1
    fi

    local successes=0
    local total_ms=0

    for (( attempt=1; attempt<=RETRY_COUNT; attempt++ )); do
        log_debug "镜像 ${mirror} 第 ${attempt}/${RETRY_COUNT} 次探测 -> ${base_url}/${path}"
        local start_ns
        start_ns=$(date +%s%N 2>/dev/null || echo 0)

        if perform_http_probe "${base_url%/}/${path}"; then
            local end_ns duration_ms
            end_ns=$(date +%s%N 2>/dev/null || echo "$((start_ns + REQUEST_TIMEOUT * 1000000000))")
            if [[ "$start_ns" =~ ^[0-9]+$ ]] && [[ "$end_ns" =~ ^[0-9]+$ ]] && (( end_ns >= start_ns )); then
                duration_ms=$(((end_ns - start_ns) / 1000000))
            else
                duration_ms=$((REQUEST_TIMEOUT * 1000))
            fi
            total_ms=$((total_ms + duration_ms))
            ((successes++))
            log_debug "成功 (耗时 ${duration_ms}ms)"
        else
            log_debug "失败 (超时或无法连接)"
        fi
    done

    local status="failed"
    local success_rate=$((successes * 100 / RETRY_COUNT))
    local average_ms=$((successes > 0 ? total_ms / successes : REQUEST_TIMEOUT * 1000))
    if (( successes > 0 )); then
        status="success"
    fi

    printf '%s|%s|%s|%d|%d|%s\n' \
        "$mirror" "$distribution" "$status" "$average_ms" "$success_rate" "${base_url%/}/${path}"

    if [[ "$status" == "success" ]]; then
        return 0
    fi
    return 1
}

run_probe_job() {
    local mirror="$1"
    local distribution="$2"
    local target_file="$3"

    # shellcheck disable=SC2155
    local result_line
    result_line=$(probe_single "$mirror" "$distribution" || true)
    printf '%s\n' "$result_line" >"$target_file"
}

wait_and_collect_oldest() {
    local -n _pids_ref=$1
    local -n _files_ref=$2

    if (( ${#_pids_ref[@]} == 0 )); then
        return
    fi

    local pid="${_pids_ref[0]}"
    local file="${_files_ref[0]}"

    wait "$pid" || true
    if [[ -f "$file" ]]; then
        local line
        line=$(<"$file")
        if [[ -n "$line" ]]; then
            RESULTS+=("$line")
        fi
        rm -f "$file"
    fi

    _pids_ref=("${_pids_ref[@]:1}")
    _files_ref=("${_files_ref[@]:1}")
}

flush_all_jobs() {
    local -n _pids_ref=$1
    local -n _files_ref=$2
    while (( ${#_pids_ref[@]} > 0 )); do
        wait_and_collect_oldest "$1" "$2"
    done
}

execute_job_matrix() {
    local -a job_specs=("$@")
    TMP_RESULT_DIR=$(mktemp -d)
    local -a running_pids=()
    local -a running_files=()

    for spec in "${job_specs[@]}"; do
        IFS='|' read -r mirror distribution <<<"$spec"
        local job_file="${TMP_RESULT_DIR}/${mirror}_${distribution}_$$.txt"
        run_probe_job "$mirror" "$distribution" "$job_file" &
        running_pids+=("$!")
        running_files+=("$job_file")

        if (( ${#running_pids[@]} >= MAX_CONCURRENCY )); then
            wait_and_collect_oldest running_pids running_files
        fi
    done

    flush_all_jobs running_pids running_files
}

build_job_matrix() {
    local -a jobs=()
    local distribution="$TARGET_DISTRIBUTION"

    if [[ -z "$distribution" ]]; then
        distribution=$(detect_default_distribution)
    fi

    if [[ -n "$TARGET_MIRROR" && -z "${MIRROR_CONFIGS[$TARGET_MIRROR]:-}" ]]; then
        log_error "不支持的镜像站: $TARGET_MIRROR"
        exit 1
    fi

    if [[ -n "$distribution" && -z "${DISTRIBUTION_PATHS[$distribution]:-}" ]]; then
        log_error "不支持的发行版: $distribution"
        log_info "支持的发行版: ${!DISTRIBUTION_PATHS[*]}"
        exit 1
    fi

    if [[ "$TEST_ALL" == "true" ]]; then
        if [[ -n "$TARGET_MIRROR" ]]; then
            for dist in "${ORDERED_DISTRIBUTIONS[@]}"; do
                jobs+=("$TARGET_MIRROR|$dist")
            done
        else
            for mirror in "${ORDERED_MIRRORS[@]}"; do
                jobs+=("$mirror|$distribution")
            done
        fi
    elif [[ -n "$TARGET_MIRROR" ]]; then
        jobs+=("$TARGET_MIRROR|${distribution:-ubuntu}")
    else
        for mirror in "${ORDERED_MIRRORS[@]}"; do
            jobs+=("$mirror|${distribution:-ubuntu}")
        done
    fi

    echo "${jobs[@]}"
}

# === 结果处理 ===
display_results() {
    if [[ ${#RESULTS[@]} -eq 0 ]]; then
        log_warn "没有可用的测试结果"
        return
    fi

    printf '\n%-12s %-12s %-10s %-12s %-10s\n' "Mirror" "Distribution" "Status" "Avg(ms)" "Success%"
    printf '%-12s %-12s %-10s %-12s %-10s\n' "------------" "------------" "----------" "------------" "----------"

    for entry in "${RESULTS[@]}"; do
        IFS='|' read -r mirror distribution status avg success url <<<"$entry"
        printf '%-12s %-12s %-10s %-12s %-10s\n' "$mirror" "$distribution" "$status" "$avg" "$success"
    done
    printf '\n'
}

select_best_result() {
    local preferred_distribution="$1"
    local best_entry=""
    local best_success=-1
    local best_latency=999999

    for entry in "${RESULTS[@]}"; do
        IFS='|' read -r mirror distribution status avg success url <<<"$entry"
        if [[ "$status" != "success" ]]; then
            continue
        fi
        if [[ -n "$preferred_distribution" && "$distribution" != "$preferred_distribution" ]]; then
            continue
        fi
        if (( success > best_success )) || { (( success == best_success )) && (( avg < best_latency )); }; then
            best_success=$success
            best_latency=$avg
            best_entry="$entry"
        fi
    done

    echo "$best_entry"
}

format_json_output() {
    local recommendation="$1"
    printf '{\n'
    printf '  "timestamp": "%s",\n' "$(date --iso-8601=seconds)"
    printf '  "settings": {\n'
    printf '    "distribution": "%s",\n' "${TARGET_DISTRIBUTION:-auto}"
    printf '    "mirror": "%s",\n' "${TARGET_MIRROR:-auto}"
    printf '    "timeout_seconds": %d,\n' "$REQUEST_TIMEOUT"
    printf '    "retries": %d,\n' "$RETRY_COUNT"
    printf '    "concurrency": %d\n' "$MAX_CONCURRENCY"
    printf '  },\n'
    printf '  "mirror_tests": [\n'

    local index=0
    local total="${#RESULTS[@]}"
    for entry in "${RESULTS[@]}"; do
        IFS='|' read -r mirror distribution status avg success url <<<"$entry"
        printf '    {"mirror": "%s", "distribution": "%s", "status": "%s", "response_time_ms": %d, "success_rate": %d, "url": "%s"}' \
            "$mirror" "$distribution" "$status" "$avg" "$success" "$url"
        index=$((index + 1))
        if (( index < total )); then
            printf ','
        fi
        printf '\n'
    done
    printf '  ]'

    if [[ -n "$recommendation" ]]; then
        IFS='|' read -r mirror distribution status avg success url <<<"$recommendation"
        printf ',\n  "recommendation": {\n'
        printf '    "mirror": "%s",\n' "$mirror"
        printf '    "distribution": "%s",\n' "$distribution"
        printf '    "response_time_ms": %d,\n' "$avg"
        printf '    "success_rate": %d,\n' "$success"
        printf '    "url": "%s"\n' "$url"
        printf '  }'
    fi

    printf '\n}\n'
}

# === 主流程 ===
main() {
    parse_arguments "$@"
    determine_http_client

    if [[ -z "$TARGET_DISTRIBUTION" ]]; then
        TARGET_DISTRIBUTION="$(detect_default_distribution)"
    fi

    if [[ -n "$TARGET_MIRROR" && -z "${MIRROR_CONFIGS[$TARGET_MIRROR]:-}" ]]; then
        log_error "不支持的镜像站: $TARGET_MIRROR"
        exit 1
    fi

    local job_specs
    job_specs=$(build_job_matrix)
    read -r -a job_array <<<"$job_specs"

    log_info "开始镜像源探测 (发行版: ${TARGET_DISTRIBUTION:-auto}, 镜像: ${TARGET_MIRROR:-auto})"
    if [[ -z "$HTTP_CLIENT" ]]; then
        log_error "未检测到 curl 或 wget，无法执行探测"
    fi

    execute_job_matrix "${job_array[@]}"
    display_results

    local recommendation
    recommendation=$(select_best_result "$TARGET_DISTRIBUTION")
    if [[ -n "$recommendation" ]]; then
        IFS='|' read -r rec_mirror rec_distro rec_status rec_avg rec_success rec_url <<<"$recommendation"
        log_success "推荐镜像: ${rec_mirror} (distribution=${rec_distro}, avg=${rec_avg}ms, success=${rec_success}%)"
    else
        log_warn "未找到可用的镜像推荐"
    fi

    if [[ -n "$OUTPUT_FILE" ]]; then
        format_json_output "$recommendation" >"$OUTPUT_FILE"
        log_info "JSON结果已写入: $OUTPUT_FILE"
    fi

    write_summary_log "distribution=${TARGET_DISTRIBUTION} mirror=${TARGET_MIRROR:-auto} jobs=${#RESULTS[@]} recommended=$(echo "$recommendation" | cut -d'|' -f1)"

    if [[ -n "$recommendation" ]]; then
        exit 0
    fi
    exit 1
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
