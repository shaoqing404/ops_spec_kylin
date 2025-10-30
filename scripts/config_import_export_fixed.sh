#!/usr/bin/env bash
# Project Sentinel: 配置导入导出工具
# 功能：在JSON/YAML格式之间导入导出配置，支持批量操作和验证

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SCRIPT_TEMP_DIR="${REPO_ROOT}/configs"

# 变量（可被修改）
DEFAULT_CONFIG_DIR="${DEFAULT_CONFIG_DIR:-${REPO_ROOT}/configs}"
DEFAULT_EXPORT_DIR="${DEFAULT_EXPORT_DIR:-${REPO_ROOT}/exports}"
DEFAULT_BACKUP_DIR="${DEFAULT_BACKUP_DIR:-${REPO_ROOT}/configs/backup}"

# 支持的格式
SUPPORTED_FORMATS=("json" "yaml" "yml")
DEFAULT_FORMAT="json"

# === 全局变量 ===
declare -g verbose_mode=false
declare -g dry_run_mode=false
declare -g force_mode=false
declare -g operation_mode=""

# 默认文件名
DEFAULT_CONFIG_FILE="project-config.json"
DEFAULT_EXPORT_FILE="exported-config"

# === 依赖检测 ===
check_dependencies() {
    local missing_deps=()

    # 检查 jq (JSON 处理)
    if ! command -v jq &> /dev/null; then
        missing_deps+=("jq")
    fi

    # 检查 yq (YAML 处理) - 优先使用 yq，其次 python-yaml
    if ! command -v yq &> /dev/null && ! python3 -c "import yaml" 2>/dev/null; then
        missing_deps+=("yq 或 python3-yaml")
    fi

    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        echo "缺少依赖工具: ${missing_deps[*]}"
        echo "安装建议:"
        echo "  Ubuntu/Debian: sudo apt install -y jq yq python3-yaml"
        echo "  CentOS/RHEL: sudo yum install -y jq yq python3-PyYAML"
        echo "  openSUSE: sudo zypper install -y jq yq python3-PyYAML"
        return 1
    fi

    return 0
}

# === 工具函数 ===

# 日志函数
log_info() {
    echo "ℹ️  $1"
}

log_debug() {
    if [[ "$verbose_mode" == "true" ]]; then
        echo "🔍 $1"
    fi
}

log_success() {
    echo "✅ $1"
}

log_error() {
    echo "❌ $1" >&2
}

log_warning() {
    echo "⚠️  $1"
}

# 显示错误并退出
error_exit() {
    local error_msg="$1"
    local exit_code="${2:-1}"
    log_error "$error_msg"
    exit "$exit_code"
}

# 创建目录
create_dir() {
    local dir_path="$1"
    if [[ -z "$dir_path" ]]; then
        error_exit "目录路径不能为空"
    fi

    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 创建目录 $dir_path"
        return 0
    fi

    if [[ ! -d "$dir_path" ]]; then
        mkdir -p "$dir_path" || error_exit "无法创建目录: $dir_path"
        log_debug "创建目录: $dir_path"
    fi
}

# 检查文件是否存在
check_file_exists() {
    local file_path="$1"
    if [[ ! -f "$file_path" ]]; then
        error_exit "文件不存在: $file_path"
    fi
}

# 检查目录是否存在
check_dir_exists() {
    local dir_path="$1"
    if [[ ! -d "$dir_path" ]]; then
        error_exit "目录不存在: $dir_path"
    fi
}

# 验证格式
validate_format() {
    local format="$1"
    for supported_format in "${SUPPORTED_FORMATS[@]}"; do
        if [[ "$format" == "$supported_format" ]]; then
            return 0
        fi
    done
    error_exit "不支持的格式: $format。支持的格式: ${SUPPORTED_FORMATS[*]}"
}

# 检测文件格式
detect_file_format() {
    local file_path="$1"
    local extension="${file_path##*.}"

    case "$extension" in
        json|JSON)
            echo "json"
            ;;
        yaml|yml|YAML|YML)
            echo "yaml"
            ;;
        *)
            # 尝试检测内容
            if head -n 1 "$file_path" | grep -q "^{"; then
                echo "json"
            elif head -n 1 "$file_path" | grep -q "^---"; then
                echo "yaml"
            else
                error_exit "无法自动检测文件格式: $file_path"
            fi
            ;;
    esac
}

# === JSON 操作 ===

# 验证 JSON 格式
validate_json() {
    local file_path="$1"
    if ! jq empty "$file_path" 2>/dev/null; then
        error_exit "JSON 格式错误: $file_path"
    fi
}

# 读取 JSON 文件
read_json_file() {
    local file_path="$1"
    check_file_exists "$file_path"
    validate_json "$file_path"
    cat "$file_path"
}

# 写入 JSON 文件
write_json_file() {
    local content="$1"
    local output_path="$2"
    local pretty="${3:-true}"

    create_dir "$(dirname "$output_path")"

    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 写入 JSON 文件 $output_path"
        return 0
    fi

    if [[ "$pretty" == "true" ]]; then
        echo "$content" | jq . > "$output_path" || error_exit "写入 JSON 失败: $output_path"
    else
        echo "$content" > "$output_path" || error_exit "写入文件失败: $output_path"
    fi

    log_debug "写入 JSON 文件: $output_path"
}

# === YAML 操作 ===

# 验证 YAML 格式
validate_yaml() {
    local file_path="$1"

    if command -v yq &> /dev/null; then
        if ! yq eval "$file_path" &> /dev/null; then
            error_exit "YAML 格式错误: $file_path"
        fi
    else
        # 使用 python 验证
        if ! python3 -c "
import yaml, sys
try:
    with open('$file_path', 'r') as f:
        yaml.safe_load(f)
except Exception as e:
    print(f'YAML 格式错误: {e}')
    sys.exit(1)
"; then
            error_exit "YAML 格式错误: $file_path"
        fi
    fi
}

# 读取 YAML 文件
read_yaml_file() {
    local file_path="$1"
    check_file_exists "$file_path"
    validate_yaml "$file_path"

    if command -v yq &> /dev/null; then
        yq eval "$file_path"
    else
        # 使用 python 读取
        python3 -c "
import yaml
with open('$file_path', 'r') as f:
    data = yaml.safe_load(f)
    import json
    print(json.dumps(data, indent=2, ensure_ascii=False))
"
    fi
}

# 写入 YAML 文件
write_yaml_file() {
    local content="$1"
    local output_path="$2"

    create_dir "$(dirname "$output_path")"

    if [[ "$dry_run_mode" == "true" ]]; then
        echo "干运行: 写入 YAML 文件 $output_path"
        return 0
    fi

    if command -v yq &> /dev/null; then
        echo "$content" | yq eval -P - > "$output_path" || error_exit "写入 YAML 失败: $output_path"
    else
        # 使用 python 写入
        python3 -c "
import yaml, json, sys
try:
    data = json.loads('''$content''')
    with open('$output_path', 'w') as f:
        yaml.dump(data, f, default_flow_style=False, allow_unicode=True)
    print('YAML 文件写入成功')
except Exception as e:
    print(f'写入 YAML 失败: {e}')
    sys.exit(1)
"
    fi

    log_debug "写入 YAML 文件: $output_path"
}

# === 转换功能 ===

# JSON 转 YAML
json_to_yaml() {
    local json_content="$1"
    local output_path="$2"

    if command -v yq &> /dev/null; then
        echo "$json_content" | yq eval -P - > "$output_path" || error_exit "JSON 转 YAML 失败"
    else
        python3 -c "
import json, yaml
try:
    data = json.loads('''$json_content''')
    with open('$output_path', 'w') as f:
        yaml.dump(data, f, default_flow_style=False, allow_unicode=True)
except Exception as e:
    print(f'JSON 转 YAML 失败: {e}')
    import sys
    sys.exit(1)
"
    fi

    log_debug "JSON 转换为 YAML: $output_path"
}

# YAML 转 JSON
yaml_to_json() {
    local yaml_content="$1"
    local output_path="$2"

    if command -v yq &> /dev/null; then
        echo "$yaml_content" | yq eval -j - > "$output_path" || error_exit "YAML 转 JSON 失败"
    else
        python3 -c "
import yaml, json
try:
    data = yaml.safe_load('''$yaml_content''')
    with open('$output_path', 'w') as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
except Exception as e:
    print(f'YAML 转 JSON 失败: {e}')
    import sys
    sys.exit(1)
"
    fi

    log_debug "YAML 转换为 JSON: $output_path"
}

# === 核心功能 ===

# 导入配置
import_config() {
    local input_path="$1"
    local target_format="${2:-$DEFAULT_FORMAT}"
    local output_path="${3:-$DEFAULT_CONFIG_FILE}"

    log_info "开始导入配置..."
    log_debug "  输入文件: $input_path"
    log_debug "  目标格式: $target_format"
    log_debug "  输出路径: $output_path"

    # 验证格式
    validate_format "$target_format"

    # 检测输入文件格式
    local input_format
    input_format=$(detect_file_format "$input_path")
    log_debug "检测到输入格式: $input_format"

    # 读取源文件
    local content
    if [[ "$input_format" == "json" ]]; then
        content=$(read_json_file "$input_path")
    else
        content=$(read_yaml_file "$input_path")
    fi

    # 创建输出目录
    create_dir "$(dirname "$output_path")"

    # 转换并写入目标格式
    case "$target_format" in
        json)
            write_json_file "$content" "$output_path"
            ;;
        yaml|yml)
            write_yaml_file "$content" "$output_path"
            ;;
    esac

    log_success "配置导入完成: $output_path"
    return 0
}

# 导出配置
export_config() {
    local input_path="$1"
    local target_format="${2:-$DEFAULT_FORMAT}"
    local output_path="$3"

    if [[ -z "$output_path" ]]; then
        output_path="${DEFAULT_EXPORT_DIR}/${DEFAULT_EXPORT_FILE}.${target_format}"
    fi

    log_info "开始导出配置..."
    log_debug "  输入文件: $input_path"
    log_debug "  目标格式: $target_format"
    log_debug "  输出路径: $output_path"

    # 验证格式
    validate_format "$target_format"

    # 检测输入文件格式
    local input_format
    input_format=$(detect_file_format "$input_path")
    log_debug "检测到输入格式: $input_format"

    # 读取源文件
    local content
    if [[ "$input_format" == "json" ]]; then
        content=$(read_json_file "$input_path")
    else
        content=$(read_yaml_file "$input_path")
    fi

    # 创建输出目录
    create_dir "$(dirname "$output_path")"

    # 转换并写入目标格式
    case "$target_format" in
        json)
            write_json_file "$content" "$output_path"
            ;;
        yaml|yml)
            write_yaml_file "$content" "$output_path"
            ;;
    esac

    log_success "配置导出完成: $output_path"
    return 0
}

# 列出配置文件
list_configs() {
    local config_dir="${1:-$DEFAULT_CONFIG_DIR}"
    local format_filter="${2:-all}"

    log_debug "列出配置文件: $config_dir (格式: $format_filter)"

    if [[ ! -d "$config_dir" ]]; then
        log_warning "配置目录不存在: $config_dir"
        return 0
    fi

    echo "配置文件列表:"
    echo "================"

    local found_files=false
    for format in "${SUPPORTED_FORMATS[@]}"; do
        if [[ "$format_filter" != "all" && "$format_filter" != "$format" ]]; then
            continue
        fi

        local pattern="*.$format"
        local files=($(find "$config_dir" -name "$pattern" -type f 2>/dev/null))

        if [[ ${#files[@]} -gt 0 ]]; then
            echo
            echo "$format 格式文件:"
            for file in "${files[@]}"; do
                local size=$(stat -c%s "$file" 2>/dev/null || echo "未知")
                local modified=$(stat -c%y "$file" 2>/dev/null | cut -d'.' -f1 || echo "未知")
                printf "  %-50s %8s  %s\n" "$(basename "$file")" "${size}B" "$modified"
                found_files=true
            done
        fi
    done

    if [[ "$found_files" == "false" ]]; then
        echo "  未找到配置文件"
    fi

    return 0
}

# 批量转换
batch_convert() {
    local source_dir="$1"
    local target_format="$2"
    local output_dir="${3:-$DEFAULT_EXPORT_DIR}"

    log_info "开始批量转换..."
    log_debug "  源目录: $source_dir"
    log_debug "  目标格式: $target_format"
    log_debug "  输出目录: $output_dir"

    # 验证格式
    validate_format "$target_format"

    check_dir_exists "$source_dir"
    create_dir "$output_dir"

    local converted_count=0
    local total_files=0

    # 遍历所有支持格式的文件
    for format in "${SUPPORTED_FORMATS[@]}"; do
        if [[ "$format" == "$target_format" ]]; then
            continue
        fi

        local pattern="*.$format"
        local files=($(find "$source_dir" -name "$pattern" -type f 2>/dev/null))

        for file in "${files[@]}"; do
            ((total_files++))
            local filename=$(basename "$file" ".$format")
            local output_path="$output_dir/${filename}.${target_format}"

            log_debug "转换: $(basename "$file") -> ${filename}.${target_format}"

            if [[ "$dry_run_mode" == "true" ]]; then
                echo "干运行: 转换 $(basename "$file") 为 $target_format 格式"
            else
                if [[ "$target_format" == "json" ]]; then
                    # 从 YAML 转 JSON
                    if [[ "$format" == "yaml" || "$format" == "yml" ]]; then
                        local content
                        content=$(read_yaml_file "$file")
                        write_json_file "$content" "$output_path"
                    else
                        export_config "$file" "json" "$output_path"
                    fi
                else
                    # 从 JSON 转 YAML
                    if [[ "$format" == "json" ]]; then
                        local content
                        content=$(read_json_file "$file")
                        write_yaml_file "$content" "$output_path"
                    else
                        export_config "$file" "$target_format" "$output_path"
                    fi
                fi
            fi

            ((converted_count++))
        done
    done

    log_success "批量转换完成: $converted_count/$total_files 个文件"
    return 0
}

# 验证配置
validate_config() {
    local config_path="$1"
    local expected_format="${2:-auto}"

    log_info "验证配置文件..."
    log_debug "  文件路径: $config_path"

    check_file_exists "$config_path"

    # 检测格式
    local detected_format
    detected_format=$(detect_file_format "$config_path")

    if [[ "$expected_format" != "auto" && "$detected_format" != "$expected_format" ]]; then
        error_exit "格式不匹配: 期望 $expected_format，检测到 $detected_format"
    fi

    # 验证格式正确性
    case "$detected_format" in
        json)
            validate_json "$config_path"
            ;;
        yaml|yml)
            validate_yaml "$config_path"
            ;;
    esac

    # 验证JSON 数据结构（基本检查）
    if [[ "$detected_format" == "json" ]]; then
        local content
        content=$(cat "$config_path")

        # 检查是否为空对象
        if echo "$content" | jq -e 'if type=="object" then . else empty end' > /dev/null; then
            local keys
            keys=$(echo "$content" | jq -r 'keys[]' 2>/dev/null | wc -l)
            if [[ "$keys" -eq 0 ]]; then
                log_warning "配置文件为空对象"
            fi
        fi
    fi

    log_success "配置文件验证通过"
    return 0
}

# 生成示例配置
generate_example() {
    local format="${1:-json}"
    local output_path="${2:-example-config.${format}}"

    log_info "生成示例配置..."
    log_debug "  格式: $format"
    log_debug "  输出路径: $output_path"

    local example_content='{
  "project": {
    "name": "Project Sentinel",
    "version": "1.0.0",
    "description": "国产桌面开发者发行版一键开发环境配置工具"
  },
  "system": {
    "supported_distributions": ["deepin", "ubuntu", "debian", "centos", "fedora"],
    "supported_architectures": ["x86_64", "arm64"],
    "package_managers": ["apt", "dnf", "yum", "zypper"]
  },
  "mirrors": {
    "default": "tuna",
    "backup": "ustc",
    "custom": []
  },
  "python": {
    "miniconda_enabled": true,
    "pip_mirror": "tuna",
    "conda_mirror": "tuna"
  },
  "toolchain": {
    "gcc_enabled": true,
    "cmake_enabled": true,
    "build_tools": ["make", "ninja"]
  }
}'

    create_dir "$(dirname "$output_path")"

    if [[ "$format" == "json" ]]; then
        write_json_file "$example_content" "$output_path"
    else
        json_to_yaml "$example_content" "$output_path"
    fi

    log_success "示例配置已生成: $output_path"
    return 0
}

# === 参数解析 ===

# 显示帮助信息
show_help() {
    cat << 'EOF'
配置导入导出工具

Usage: config_import_export.sh [OPTIONS] COMMAND [ARGS...]

功能：在JSON/YAML格式之间导入导出配置，支持批量操作和验证。

全局选项:
  --verbose, -v          启用详细输出模式
  --dry-run, -n          干运行模式，显示将要执行的操作而不实际执行
  --force, -f           强制模式，覆盖现有文件而不提示
  --config-dir DIR       配置文件目录 (默认: ./configs，可通过环境变量 DEFAULT_CONFIG_DIR 覆盖)
  --export-dir DIR       导出文件目录 (默认: ./exports，可通过环境变量 DEFAULT_EXPORT_DIR 覆盖)
  --help, -h            显示此帮助信息

命令:
  import INPUT_FILE [TARGET_FORMAT] [OUTPUT_PATH]
                        导入配置文件，可指定目标格式和输出路径
  export INPUT_FILE [TARGET_FORMAT] [OUTPUT_PATH]
                        导出配置文件，可指定目标格式和输出路径
  list [CONFIG_DIR] [FORMAT]
                        列出配置文件，可指定目录和格式过滤
  convert SOURCE_DIR TARGET_FORMAT [OUTPUT_DIR]
                        批量转换目录中的配置文件
  validate CONFIG_FILE [FORMAT]
                        验证配置文件的格式和内容
  generate [FORMAT] [OUTPUT_PATH]
                        生成示例配置文件

格式说明:
  支持 json, yaml, yml 格式
  自动检测文件格式，也可手动指定

示例:
  # 导入 YAML 配置为 JSON 格式
  ./config_import_export.sh import config.yaml json ./new-config.json

  # 导出 JSON 配置为 YAML 格式
  ./config_import_export.sh export project.json yaml

  # 列出所有配置文件
  ./config_import_export.sh list

  # 批量转换目录中的文件为 JSON 格式
  ./config_import_export.sh convert ./configs json ./converted

  # 验证配置文件
  ./config_import_export.sh validate ./configs/project.json

  # 生成示例配置
  ./config_import_export.sh generate yaml ./example.yaml

EOF
}

# 解析全局选项
parse_global_options() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
                ;;
            --force|-f)
                force_mode=true
                shift
                ;;
            --config-dir)
                if [[ -n "$2" ]]; then
                    DEFAULT_CONFIG_DIR="$2"
                    shift 2
                else
                    error_exit "缺少 --config-dir 参数"
                fi
                ;;
            --export-dir)
                if [[ -n "$2" ]]; then
                    DEFAULT_EXPORT_DIR="$2"
                    shift 2
                else
                    error_exit "缺少 --export-dir 参数"
                fi
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            --)
                shift
                break
                ;;
            *)
                break
                ;;
        esac
    done
}

# === 主函数 ===

# 初始化检查
initialize() {
    log_debug "初始化配置导入导出工具..."

    # 检查依赖
    if ! check_dependencies; then
        error_exit "依赖检查失败"
    fi

    # 创建默认目录
    create_dir "$DEFAULT_CONFIG_DIR"
    create_dir "$DEFAULT_EXPORT_DIR"

    log_debug "初始化完成"
}

# 主函数
main() {
    local start_time=$(date +%s)

    # 初始化
    initialize

    # 解析全局选项
    parse_global_options "$@"
    shift $((OPTIND - 1))

    # 检查是否提供命令
    if [[ $# -eq 0 ]]; then
        echo "错误: 未提供命令"
        show_help
        exit 1
    fi

    # 获取命令
    operation_mode="$1"
    shift

    # 执行相应命令
    case "$operation_mode" in
        import)
            if [[ $# -lt 1 ]]; then
                echo "错误: import 命令需要输入文件"
                show_help
                exit 1
            fi
            import_config "$@"
            ;;
        export)
            if [[ $# -lt 1 ]]; then
                echo "错误: export 命令需要输入文件"
                show_help
                exit 1
            fi
            export_config "$@"
            ;;
        list)
            list_configs "$@"
            ;;
        convert)
            if [[ $# -lt 2 ]]; then
                echo "错误: convert 命令需要源目录和目标格式"
                show_help
                exit 1
            fi
            batch_convert "$@"
            ;;
        validate)
            if [[ $# -lt 1 ]]; then
                echo "错误: validate 命令需要配置文件"
                show_help
                exit 1
            fi
            validate_config "$@"
            ;;
        generate)
            generate_example "$@"
            ;;
        *)
            echo "错误: 未知命令 '$operation_mode'"
            show_help
            exit 1
            ;;
    esac

    local end_time=$(date +%s)
    log_debug "操作完成，耗时: $((end_time - start_time))秒"
}

# === 脚本入口点 ===
# 如果被 source，则不执行主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi