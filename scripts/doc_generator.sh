#!/usr/bin/env bash
# Project Sentinel: 文档生成器
# 功能：自动为脚本生成 README 片段和文档内容

set -Eeuo pipefail

# === 路径与常量 ===
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly CONFIG_DIR="${REPO_ROOT}/configs"
readonly LOG_DIR="${REPO_ROOT}/logs"
readonly DOCS_DIR="${REPO_ROOT}/docs"
readonly SCRIPTS_DIR="${REPO_ROOT}/scripts"

# 支持的文档格式
readonly SUPPORTED_FORMATS=("markdown" "html" "text")
DEFAULT_FORMAT="markdown"
DEFAULT_LANGUAGE="zh-CN"
DEFAULT_VERSION="1.0.0"

# 模板文件路径
readonly TEMPLATE_DIR="${SCRIPT_DIR}/templates"

# === 全局变量 ===
declare -g verbose_mode=false
declare -g dry_run_mode=false
declare -g format="${DEFAULT_FORMAT}"
declare -g language="${DEFAULT_LANGUAGE}"
declare -g version="${DEFAULT_VERSION}"
declare -g output_dir="${DOCS_DIR}"
declare -g include_examples=true
declare -g include_usage=true
declare -g include_parameters=true
declare -g include_dependencies=true
declare -g include_configuration=true
declare -g force_overwrite=false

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
    if [[ ! -d "$dir_path" ]]; then
        mkdir -p "$dir_path" || error_exit "无法创建目录: $dir_path"
    fi
}

# 检查文件是否存在
check_file_exists() {
    local file_path="$1"
    if [[ ! -f "$file_path" ]]; then
        error_exit "文件不存在: $file_path"
    fi
}

# 从脚本中提取函数注释
extract_function_comments() {
    local script_file="$1"
    local function_name="$2"

    if [[ ! -f "$script_file" ]]; then
        return 1
    fi

    # 搜索函数定义和注释
    local start_line=$(grep -n "^${function_name}()" "$script_file" 2>/dev/null | cut -d: -f1)

    if [[ -z "$start_line" ]]; then
        return 1
    fi

    # 向前搜索函数注释
    local comment_start=$((start_line - 10))
    if [[ $comment_start -lt 1 ]]; then
        comment_start=1
    fi

    local comments=$(sed -n "${comment_start},${start_line}p" "$script_file" | grep -E "^# |^#[^!]" | sed 's/^# //')

    if [[ -n "$comments" ]]; then
        echo "$comments"
        return 0
    else
        return 1
    fi
}

# 从脚本中提取帮助信息
extract_help_content() {
    local script_file="$1"

    # 查找帮助函数
    local help_function=$(grep -oE "function [a-zA-Z_][a-zA-Z0-9_]*\(\)" "$script_file" | grep -i "help" | head -1 | cut -d' ' -f2)

    if [[ -n "$help_function" ]]; then
        # 如果找到帮助函数名，尝试提取其内容
        local help_content=$(grep -A 20 "function ${help_function}" "$script_file" 2>/dev/null | grep -E "^# " | sed 's/^# //')
        if [[ -n "$help_content" ]]; then
            echo "$help_content"
            return 0
        fi
    fi

    # 查找内联帮助
    local help_section=$(grep -A 30 "Usage:" "$script_file" 2>/dev/null | head -15)
    if [[ -n "$help_section" ]]; then
        echo "$help_section"
        return 0
    fi

    return 1
}

# 从脚本中提取参数信息
extract_parameter_info() {
    local script_file="$1"

    local params=()

    # 查找 getopts 使用
    local getopts=$(grep -E "getopts|OPTIND" "$script_file" 2>/dev/null)
    if [[ -n "$getopts" ]]; then
        params+=("使用 getopts 参数解析")
    fi

    # 查找 -- 参数
    local long_opts=$(grep -E "--[a-zA-Z_]" "$script_file" 2>/dev/null | grep -oE "--[a-zA-Z_][a-zA-Z0-9_]*" | sort -u)
    for opt in $long_opts; do
        params+=("$opt")
    done

    # 查找特定参数变量
    local param_vars=$(grep -E "OPT_|ARG_|param_|option_" "$script_file" 2>/dev/null | grep -oE "[a-zA-Z_][a-zA-Z0-9_]*=" | sed 's/=$//' | sort -u)

    echo "${params[@]}"
    return 0
}

# 从脚本中提取依赖信息
extract_dependencies() {
    local script_file="$1"

    local dependencies=()

    # 查找 command -v 使用
    local commands=$(grep -E "command -v " "$script_file" | grep -oE "command -v [a-zA-Z0-9_-]+" | sed 's/command -v //')

    for cmd in $commands; do
        dependencies+=("$cmd")
    done

    # 查找特定工具使用
    local tools=("curl" "wget" "jq" "yq" "grep" "sed" "awk" "find" "tar" "gzip" "bzip2")
    for tool in "${tools[@]}"; do
        if grep -q "$tool" "$script_file" 2>/dev/null; then
            dependencies+=("$tool")
        fi
    done

    # 去重
    local unique_deps=($(printf '%s\n' "${dependencies[@]}" | sort -u))
    echo "${unique_deps[@]}"
    return 0
}

# 从脚本中提取配置信息
extract_configuration() {
    local script_file="$1"

    local configs=()

    # 查找配置文件路径
    local config_paths=$(grep -E "/config|\.conf|\.json|\.yaml" "$script_file" 2>/dev/null | grep -oE "[^[:space:]]*config[^[:space:]]*" | sort -u)

    for path in $config_paths; do
        configs+=("$path")
    done

    # 查找环境变量
    local env_vars=$(grep -E "^export [A-Z_]" "$script_file" | grep -oE "export [A-Z_][A-Z0-9_]*" | sed 's/export //')

    for var in $env_vars; do
        configs+=("\$$var - 环境变量")
    done

    echo "${configs[@]}"
    return 0
}

# 生成 Markdown 格式的文档
generate_markdown_documentation() {
    local script_file="$1"
    local script_name=$(basename "$script_file" .sh)
    local output_file="$2"

    local title="## $script_name 脚本文档"
    local description="### 功能描述"
    local usage="### 使用方法"
    local parameters="### 参数说明"
    local dependencies="### 依赖工具"
    local configuration="### 配置信息"
    local examples="### 使用示例"
    local notes="### 注意事项"

    # 提取脚本信息
    local help_content=""
    if extract_help_content "$script_file"; then
        help_content=$(extract_help_content "$script_file")
    fi

    local param_info=""
    local param_list=($(extract_parameter_info "$script_file"))
    if [[ ${#param_list[@]} -gt 0 ]]; then
        for param in "${param_list[@]}"; do
            param_info+="  - $param\n"
        done
    fi

    local dep_info=""
    local dep_list=($(extract_dependencies "$script_file"))
    if [[ ${#dep_list[@]} -gt 0 ]]; then
        for dep in "${dep_list[@]}"; do
            dep_info+="  - $dep\n"
        done
    fi

    local config_info=""
    local config_list=($(extract_configuration "$script_file"))
    if [[ ${#config_list[@]} -gt 0 ]]; then
        for config in "${config_list[@]}"; do
            config_info+="  - $config\n"
        done
    fi

    # 生成文档内容
    local doc_content="# $script_name

$(date '+最后更新: %Y年%m月%d日')

$(if [[ -n "$help_content" ]]; then
    echo "$help_content"
else
    echo "本脚本用于 Project Sentinel 项目，提供自动化运维功能。"
fi)

---

## 使用方法

\`\`\`bash
$ $script_name [OPTIONS]
\`\`\`

---

## 参数说明

$(if [[ -n "$param_info" ]]; then
    echo "$param_info"
else
    echo "暂无详细参数说明"
fi)

---

## 依赖工具

$(if [[ -n "$dep_info" ]]; then
    echo "$dep_info"
else
    echo "基础工具: bash, grep, sed, awk"
fi)

---

## 配置信息

$(if [[ -n "$config_info" ]]; then
    echo "$config_info"
else
    echo "默认配置路径: \`$config_dir\`"
fi)

---

## 使用示例

\`\`\`bash
# 基本用法
$script_name --help

# 详细模式
$script_name --verbose

# 干运行模式
$script_name --dry-run
\`\`\`

---

## 注意事项

- 本脚本需要 Bash 5.0+ 环境
- 部分功能需要 root 权限
- 建议在生产环境使用前先在测试环境验证
- 自动化操作可能修改系统配置，请谨慎使用

---

## 版本信息

- 版本: $version
- 语言: $language
- 生成时间: $(date '+%Y-%m-%d %H:%M:%S')

---

*文档由 Project Sentinel 文档生成器自动创建*
"

    # 写入文档文件
    echo "$doc_content" > "$output_file"

    log_debug "Markdown 文档已生成: $output_file"
    return 0
}

# 生成 HTML 格式的文档
generate_html_documentation() {
    local script_file="$1"
    local script_name=$(basename "$script_file" .sh)
    local output_file="$2"

    # 由于 HTML 生成相对复杂，这里先生成一个简单的 HTML 版本
    local basic_content=$(generate_markdown_documentation "$script_file" "/dev/stdout" 2>/dev/null)

    cat > "$output_file" << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>脚本文档</title>
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            line-height: 1.6;
            margin: 0;
            padding: 20px;
            background-color: #f5f5f5;
        }
        .container {
            max-width: 800px;
            margin: 0 auto;
            background: white;
            padding: 30px;
            border-radius: 8px;
            box-shadow: 0 2px 10px rgba(0,0,0,0.1);
        }
        h1, h2, h3 {
            color: #333;
        }
        pre {
            background: #f8f9fa;
            padding: 15px;
            border-radius: 4px;
            overflow-x: auto;
            border-left: 4px solid #007acc;
        }
        ul {
            padding-left: 20px;
        }
        footer {
            margin-top: 30px;
            padding-top: 20px;
            border-top: 1px solid #eee;
            color: #666;
            font-size: 0.9em;
        }
    </style>
</head>
<body>
    <div class="container">
EOF

    # 将 Markdown 转换为简单的 HTML
    echo "$basic_content" | \
    sed 's/^# /<h1>/g; s/^## /<h2>/g; s/^### /<h3>/g' | \
    sed 's/```bash/```/g' | \
    sed 's/```$/<\/pre>/g; s/```/<pre>/g' | \
    sed 's/^  - /<li>/g; s/$/<\/li>/g; /^<li>/i\<ul>; /^<\/li>/a\</ul>' \
    >> "$output_file"

    cat >> "$output_file" << 'EOF'

        <footer>
            <p>文档由 Project Sentinel 自动文档生成器创建</p>
            <p><small>最后更新时间: $(date '+%Y-%m-%d %H:%M:%S')</small></p>
        </footer>
    </div>
</body>
</html>
EOF

    log_debug "HTML 文档已生成: $output_file"
    return 0
}

# 为脚本生成自述文档
generate_script_readme() {
    local script_file="$1"

    if [[ ! -f "$script_file" ]]; then
        log_error "脚本文件不存在: $script_file"
        return 1
    fi

    local script_name=$(basename "$script_file" .sh)
    local output_file="${output_dir}/${script_name}-readme.md"

    create_dir "$output_dir"

    # 检查是否已存在且不需要覆盖
    if [[ -f "$output_file" && "$force_overwrite" != "true" ]]; then
        if [[ "$dry_run_mode" == "true" ]]; then
            log_info "干运行: 跳过 $output_file (已存在)"
            return 0
        fi

        log_warning "文档已存在: $output_file (使用 --force 覆盖)"
        return 1
    fi

    log_info "为 $script_name 生成文档..."

    case "$format" in
        "markdown")
            generate_markdown_documentation "$script_file" "$output_file"
            ;;
        "html")
            generate_html_documentation "$script_file" "${output_file%.md}.html"
            ;;
        *)
            log_error "不支持的格式: $format"
            return 1
            ;;
    esac

    log_success "文档生成完成: $output_file"
    return 0
}

# 为所有脚本生成文档
generate_all_documentation() {
    local script_files=()
    local generated_count=0

    if [[ -d "$SCRIPTS_DIR" ]]; then
        while IFS= read -r -d '' file; do
            script_files+=("$file")
        done < <(find "$SCRIPTS_DIR" -name "*.sh" -type f -print0)
    fi

    if [[ ${#script_files[@]} -eq 0 ]]; then
        log_warning "没有找到脚本文件"
        return 0
    fi

    log_info "为 ${#script_files[@]} 个脚本生成文档..."

    for script_file in "${script_files[@]}"; do
        if [[ "$dry_run_mode" == "true" ]]; then
            log_info "干运行: 生成 $(basename "$script_file" .sh) 的文档"
        else
            if generate_script_readme "$script_file"; then
                ((generated_count++))
            fi
        fi
    done

    log_success "成功为 $generated_count 个脚本生成了文档"

    # 生成索引文件
    generate_index_file "${script_files[@]}"
    return 0
}

# 生成文档索引文件
generate_index_file() {
    local script_files=("$@")
    local index_file="${output_dir}/readme-index.md"

    log_info "生成文档索引文件..."

    cat > "$index_file" << EOF
# Project Sentinel 文档索引

$(date '+最后更新: %Y年%m月%d日')

## 概述

本文档索引列出了 Project Sentinel 项目中所有脚本的自动生成文档。

## 脚本列表

EOF

    for script_file in "${script_files[@]}"; do
        local script_name=$(basename "$script_file" .sh)
        local doc_file="${output_dir}/${script_name}-readme.md"

        if [[ -f "$doc_file" ]]; then
            local title_line=$(head -1 "$doc_file" | sed 's/^# //')
            echo "- [$script_name](${script_name}-readme.md) - $title_line" >> "$index_file"
        else
            echo "- $script_name (文档未生成)" >> "$index_file"
        fi
    done

    cat >> "$index_file" << 'EOF'

## 文档说明

- 文档由 Project Sentinel 自动文档生成器创建
- 支持 Markdown 和 HTML 格式
- 包含使用方法、参数说明、依赖信息等
- 定期自动更新

## 生成器配置

- 语言: zh-CN (中文)
- 版本: 1.0.0
- 格式: markdown, html
- 更新频率: 每次脚本修改后

## 联系方式

如有问题，请联系开发团队。
EOF

    log_success "文档索引已生成: $index_file"
}

# 生成项目概览文档
generate_project_overview() {
    local overview_file="${output_dir}/project-overview.md"

    log_info "生成项目概览文档..."

    cat > "$overview_file" << EOF
# Project Sentinel 项目概览

$(date '+最后更新: %Y年%m月%d日')

## 项目简介

Project Sentinel 是一个国产桌面开发者发行版的一键开发环境配置工具，旨在为开发者提供自动化的系统配置和运维解决方案。

## 核心功能

- **环境初始化**: 快速配置开发环境
- **源管理**: 国内镜像源探测和切换
- **包管理**: 跨发行版的包管理抽象层
- **Python 开发**: Miniconda 和 pip/conda 镜像配置
- **C/C++ 开发**: 工具链自动安装
- **监控工具**: 常用监控和安全工具安装

## 目录结构

\`\`\`
$REPO_ROOT/
├── scripts/     # 可执行脚本
├── configs/     # 配置和备份
├── logs/        # 运行日志
├── docs/        # 文档
├── tests/       # 测试
└── templates/   # 模板
\`\`\`

## 技术栈

- **脚本语言**: Bash 5.0+ (POSIX 兼容)
- **配置格式**: JSON, YAML
- **测试框架**: bats-core
- **静态分析**: shellcheck
- **目标平台**: Linux 桌面发行版

## 宪法原则

- ✅ **幂等性**: 支持重复执行和回滚
- ✅ **安全性**: 最小权限和 GPG 验证
- ✅ **可观测性**: 结构化日志和错误处理
- ✅ **离线优先**: 提供离线和降级方案

## 快速开始

\`\`\`bash
# 查看可用命令
./bootstrap.sh --help

# 执行一键初始化
sudo ./bootstrap.sh

# 检查系统状态
./distro_detect.sh

# 切换到国内镜像
sudo ./switch_mirrors.sh --auto
\`\`\`

## 文档导航

$(if [[ -d "$output_dir" ]]; then
    find "$output_dir" -name "*.md" -not -name "readme-index.md" -not -name "project-overview.md" | \
    while read -r doc_file; do
        local doc_name=$(basename "$doc_file" .md)
        local doc_title=$(head -1 "$doc_file" 2>/dev/null | sed 's/^# //')
        echo "- [$doc_name]($doc_name.md) - $doc_title"
    done
else
    echo "暂无详细文档"
fi)

## 开发指南

### 添加新功能

1. 遵循宪法原则
2. 编写 Bats 测试
3. 添加函数注释
4. 更新文档
5. 运行质量检查

### 测试

\`\`\`bash
# 运行所有测试
./test_runner.sh

# 生成测试报告
./quality_check.sh --verbose
\`\`\`

## 贡献指南

欢迎贡献代码和文档：

- 修复 Bug
- 添加新功能
- 改进文档
- 优化性能

## 许可证

项目遵循指定许可证。

## 联系方式

- 邮箱: contact@example.com
- 仓库: https://github.com/example/project-sentinel
EOF

    log_success "项目概览已生成: $overview_file"
}

# === 参数解析与主函数 ===

# 显示帮助信息
show_help() {
    cat << 'EOF'
文档生成器

Usage: doc_generator.sh [OPTIONS] [SCRIPT_FILE]

功能：为脚本自动生成 README 文档和项目文档。

选项:
  --format FORMAT        输出格式 (markdown, html, text)
  --language LANG        文档语言 (zh-CN, en-US)
  --version VERSION      文档版本号
  --output-dir DIR       输出目录 (默认: ./docs)
  --include EXAMPLES     包含的文档类型 (examples, usage, parameters, dependencies, configuration)
  --force                强制覆盖现有文档
  --all                  为所有脚本生成文档
  --index                生成文档索引
  --project              生成项目概览文档
  --verbose, -v          详细输出模式
  --dry-run, -n          干运行模式，显示将要执行的操作而不实际生成
  --help, -h             显示此帮助信息

示例:
  ./doc_generator.sh script.sh                # 为单个脚本生成文档
  ./doc_generator.sh --all                   # 为所有脚本生成文档
  ./doc_generator.sh --project --format html # 生成项目 HTML 概览
  ./doc_generator.sh --all --verbose        # 详细模式生成所有文档

文档类型:
  examples      自动生成使用示例
  usage         自动生成使用方法
  parameters    自动生成参数说明
  dependencies  自动生成依赖信息
  configuration 自动生成配置信息

EOF
}

# 解析参数
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --format)
                format="$2"
                shift 2
                ;;
            --language)
                language="$2"
                shift 2
                ;;
            --version)
                version="$2"
                shift 2
                ;;
            --output-dir)
                output_dir="$2"
                shift 2
                ;;
            --include)
                case "$2" in
                    examples)
                        include_examples=true
                        ;;
                    usage)
                        include_usage=true
                        ;;
                    parameters)
                        include_parameters=true
                        ;;
                    dependencies)
                        include_dependencies=true
                        ;;
                    configuration)
                        include_configuration=true
                        ;;
                    *)
                        log_warning "未知的包含类型: $2"
                        ;;
                esac
                shift 2
                ;;
            --force)
                force_overwrite=true
                shift
                ;;
            --all)
                GENERATE_ALL=true
                shift
                ;;
            --index)
                GENERATE_INDEX=true
                shift
                ;;
            --project)
                GENERATE_PROJECT_OVERVIEW=true
                shift
                ;;
            --verbose|-v)
                verbose_mode=true
                shift
                ;;
            --dry-run|-n)
                dry_run_mode=true
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                if [[ -f "$1" ]]; then
                    SCRIPT_FILE="$1"
                else
                    echo "错误：未知参数或文件不存在: $1"
                    show_help
                    exit 1
                fi
                shift
                ;;
        esac
    done
}

# 主函数
main() {
    local start_time=$(date +%s)

    # 清理全局变量
    GENERATE_ALL=false
    GENERATE_INDEX=false
    GENERATE_PROJECT_OVERVIEW=false
    SCRIPT_FILE=""

    # 解析参数
    parse_arguments "$@"

    # 创建必要目录
    create_dir "$output_dir"

    # 验证格式
    if [[ ! " ${SUPPORTED_FORMATS[@]} " =~ " ${format} " ]]; then
        log_error "不支持的输出格式: $format"
        log_info "支持的格式: ${SUPPORTED_FORMATS[*]}"
        exit 1
    fi

    # 执行文档生成任务
    if [[ "$GENERATE_ALL" == "true" ]]; then
        generate_all_documentation
    elif [[ "$GENERATE_PROJECT_OVERVIEW" == "true" ]]; then
        generate_project_overview
    elif [[ -n "$SCRIPT_FILE" ]]; then
        generate_script_readme "$SCRIPT_FILE"
    else
        log_error "必须指定一个操作：--all, --project, 或者提供脚本文件"
        show_help
        exit 1
    fi

    local end_time=$(date +%s)
    log_info "文档生成完成，耗时: $((end_time - start_time))秒"

    exit 0
}

# === 脚本入口点 ===
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
