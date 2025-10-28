#!/usr/bin/env bash
# JSON Configuration Manager - Project Sentinel
# JSON配置文件读写和管理核心函数库
# 提供安全的配置文件操作、验证和备份功能

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 检查 jq 是否可用
check_jq_available() {
    if ! command -v jq &> /dev/null; then
        error_exit "jq 工具未找到，请先安装"
    fi
}

# 创建默认配置目录
ensure_config_dir() {
    local config_dir="$1"
    if [[ -z "$config_dir" ]]; then
        config_dir="configs/"
    fi
    create_dir "$config_dir"
}

# 读取 JSON 配置文件
read_config() {
    local config_file="$1"
    require_param "$config_file" "配置文件路径"

    if [[ ! -f "$config_file" ]]; then
        error_exit "配置文件不存在: $config_file"
    fi

    log_info "读取配置文件: $config_file"
    jq . "$config_file"
}

# 写入 JSON 配置文件（带备份）
write_config() {
    local config_file="$1"
    local json_data="$2"
    require_param "$config_file" "配置文件路径"
    require_param "$json_data" "JSON数据"

    # 确保目录存在
    ensure_config_dir "$(dirname "$config_file")"

    # 如果文件存在，先备份
    if [[ -f "$config_file" ]]; then
        backup_file "$config_file" > /dev/null
    fi

    # 验证 JSON 格式
    if ! echo "$json_data" | jq empty &> /dev/null; then
        error_exit "无效的 JSON 格式"
    fi

    # 写入文件
    echo "$json_data" > "$config_file"
    log_success "配置文件写入成功: $config_file"
    return 0
}

# 获取配置项
get_config_value() {
    local config_file="$1"
    local jq_path="$2"
    require_param "$config_file" "配置文件路径"
    require_param "$jq_path" "JQ路径"

    if [[ ! -f "$config_file" ]]; then
        error_exit "配置文件不存在: $config_file"
    fi

    log_debug "获取配置项: $config_file -> $jq_path"
    local value
    if value=$(jq -r "$jq_path" "$config_file" 2>/dev/null) && [[ "$value" != "null" ]]; then
        echo "$value"
        return 0
    else
        log_warning "配置项未找到: $jq_path"
        return 1
    fi
}

# 设置配置项
set_config_value() {
    local config_file="$1"
    local jq_path="$2"
    local value="$3"
    require_param "$config_file" "配置文件路径"
    require_param "$jq_path" "JQ路径"
    require_param "$value" "配置值"

    # 读取现有配置
    local config_data
    if [[ -f "$config_file" ]]; then
        config_data=$(cat "$config_file")
    else
        config_data="{}"
    fi

    # 更新配置
    local updated_config
    if updated_config=$(echo "$config_data" | jq "$jq_path = \"$value\"" 2>/dev/null); then
        write_config "$config_file" "$updated_config"
        return 0
    else
        error_exit "配置更新失败"
    fi
}

# 删除配置项
delete_config_value() {
    local config_file="$1"
    local jq_path="$2"
    require_param "$config_file" "配置文件路径"
    require_param "$jq_path" "JQ路径"

    if [[ ! -f "$config_file" ]]; then
        error_exit "配置文件不存在: $config_file"
    fi

    # 读取现有配置
    local config_data
    config_data=$(cat "$config_file")

    # 删除配置项
    local updated_config
    if updated_config=$(echo "$config_data" | jq "del($jq_path)" 2>/dev/null); then
        write_config "$config_file" "$updated_config"
        return 0
    else
        error_exit "配置删除失败"
    fi
}

# 验证配置文件格式
validate_config_format() {
    local config_file="$1"
    require_param "$config_file" "配置文件路径"

    if [[ ! -f "$config_file" ]]; then
        error_exit "配置文件不存在: $config_file"
    fi

    log_info "验证配置文件格式: $config_file"

    # 使用 jq 验证 JSON 格式
    if jq empty "$config_file" &> /dev/null; then
        log_success "配置文件格式验证通过"
        return 0
    else
        log_error "配置文件格式验证失败"
        return 1
    fi
}

# 创建安全配置模板
create_secure_template() {
    local template_name="$1"
    local template_path="$2"
    require_param "$template_name" "模板名称"
    require_param "$template_path" "模板路径"

    local template_content

    case "$template_name" in
        "mirror-config")
            template_content=$(cat <<EOF
{
  "mirrors": {
    "default": "https://mirror.example.com",
    "china": "https://mirrors.tuna.tsinghua.edu.cn",
    "backup": "https://mirror.bjtu.edu.cn"
  },
  "security": {
    "gpg_verify": true,
    "backup_before_switch": true,
    "max_backup_files": 5
  },
  "logging": {
    "level": "info",
    "log_file": "logs/mirror_switch.log",
    "rotate_days": 7
  }
}
EOF
)
            ;;
        "system-config")
            template_content=$(cat <<EOF
{
  "system": {
    "os_type": "auto",
    "package_manager": "auto",
    "architecture": "auto"
  },
  "network": {
    "proxy": "",
    "timeout": 30
  },
  "security": {
    "run_as_root": false,
    "verify_signatures": true
  }
}
EOF
)
            ;;
        "conda-config")
            template_content=$(cat <<EOF
{
  "conda": {
    "install_path": "/opt/conda",
    "channels": ["defaults", "conda-forge"],
    "mirrors": {
      "china": "https://mirrors.tuna.tsinghua.edu.cn/anaconda"
    }
  },
  "pip": {
    "index_url": "https://pypi.tuna.tsinghua.edu.cn/simple",
    "trusted_hosts": ["pypi.tuna.tsinghua.edu.cn"]
  }
}
EOF
)
            ;;
        *)
            error_exit "未知的模板类型: $template_name"
            ;;
    esac

    # 写入模板
    ensure_config_dir "$(dirname "$template_path")"
    if write_config "$template_path" "$template_content"; then
        log_success "模板创建成功: $template_path"
        return 0
    else
        return 1
    fi
}

# 合并配置文件
merge_configs() {
    local base_config="$1"
    local overlay_config="$2"
    local output_config="$3"
    require_param "$base_config" "基础配置文件"
    require_param "$overlay_config" "覆盖配置文件"
    require_param "$output_config" "输出配置文件"

    # 读取配置文件
    if [[ ! -f "$base_config" ]] || [[ ! -f "$overlay_config" ]]; then
        error_exit "配置文件不存在"
    fi

    # 合并配置
    local merged
    if merged=$(jq -s 'reduce .[] as $item ({}; . * $item)' "$base_config" "$overlay_config"); then
        write_config "$output_config" "$merged"
        return 0
    else
        error_exit "配置合并失败"
    fi
}

# 导出配置为环境变量
export_config_to_env() {
    local config_file="$1"
    require_param "$config_file" "配置文件路径"

    if [[ ! -f "$config_file" ]]; then
        error_exit "配置文件不存在: $config_file"
    fi

    log_info "导出配置到环境变量: $config_file"

    # 将 JSON 配置转换为环境变量
    local env_vars
    if env_vars=$(jq -r 'paths as $p | @base64 $p as $encoded | "export \($encoded)=\(.[$p] | @base64)"' "$config_file" 2>/dev/null); then
        echo "$env_vars"
        return 0
    else
        error_exit "配置导出失败"
    fi
}

# 主函数 - 显示配置管理帮助
main() {
    echo "JSON配置管理库初始化完成"
    echo "支持的功能:"
    echo "  read_config <文件>           - 读取配置文件"
    echo "  write_config <文件> <JSON>    - 写入配置文件"
    echo "  get_config_value <文件> <路径> - 获取配置项"
    echo "  set_config_value <文件> <路径> <值> - 设置配置项"
    echo "  validate_config_format <文件> - 验证配置格式"
    echo "  create_secure_template <类型> <路径> - 创建安全模板"
}

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # 参数解析（主要用于测试和调试）
    while [[ $# -gt 0 ]]; do
        case $1 in
            -r|--read)
                read_config "$2"
                shift 2
                ;;
            -w|--write)
                write_config "$2" "$3"
                shift 3
                ;;
            -g|--get)
                get_config_value "$2" "$3"
                shift 3
                ;;
            -s|--set)
                set_config_value "$2" "$3" "$4"
                shift 4
                ;;
            -v|--validate)
                validate_config_format "$2"
                shift 2
                ;;
            -t|--template)
                create_secure_template "$2" "$3"
                shift 3
                ;;
            -h|--help)
                main
                exit 0
                ;;
            *)
                error_exit "未知参数: $1"
                ;;
        esac
    done

    # 如果没有参数，显示默认帮助
    if [[ $# -eq 0 ]]; then
        main
    fi
fi