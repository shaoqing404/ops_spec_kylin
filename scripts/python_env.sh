#!/usr/bin/env bash
# Python Environment Configuration - Project Sentinel
# Python开发环境配置管理系统
# 为国产桌面开发者发行版提供Python虚拟环境和深度学习依赖配置

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# Python环境配置
PYTHON_ENV_DIR="${PYTHON_ENV_DIR:-$HOME/.ops_spec_kylin/python}"
PYTHON_VENV_DIR="${PYTHON_VENV_DIR:-$HOME/.ops_spec_kylin/venvs}"
PYTHON_LOG_DIR="${PYTHON_LOG_DIR:-$HOME/.ops_spec_kylin/python/logs}"
PYTHON_BACKUP_DIR="${PYTHON_BACKUP_DIR:-$HOME/.ops_spec_kylin/python/backups}"

# 支持的Python版本
SUPPORTED_PYTHON_VERSIONS=("3.8" "3.9" "3.10" "3.11" "3.12")

# PyTorch安装配置
declare -A PYTORCH_CONFIGS=(
    ["cpu"]="https://download.pytorch.org/whl/torch_stable.html"
    ["cu118"]="https://download.pytorch.org/whl/cu118"
    ["cu121"]="https://download.pytorch.org/whl/cu121"
)

# CUDA支持检测
CUDA_DETECTION_SCRIPT='/tmp/check_cuda.sh'

# 初始化Python环境系统
init_python_environment() {
    log_info "初始化Python环境系统..."

    # 创建目录结构
    create_dir "$PYTHON_ENV_DIR"
    create_dir "$PYTHON_VENV_DIR"
    create_dir "$PYTHON_LOG_DIR"
    create_dir "$PYTHON_BACKUP_DIR"

    # 检测系统Python版本
    local system_python
    system_python=$(get_system_python_version)

    if [[ -n "$system_python" ]]; then
        log_success "检测到系统Python版本: $system_python"
        export SYSTEM_PYTHON_VERSION="$system_python"
    else
        log_warning "未检测到Python或版本未知"
    fi

    # 检查pip和virtualenv
    check_python_tools

    log_success "Python环境系统初始化完成"
    return 0
}

# 检测系统Python版本
get_system_python_version() {
    local python_cmd
    local version

    # 优先检测python3
    for cmd in "python3" "python"; do
        if command -v "$cmd" >/dev/null 2>&1; then
            python_cmd="$cmd"
            break
        fi
    done

    if [[ -n "$python_cmd" ]]; then
        version=$($python_cmd --version 2>&1 | grep -o '[0-9]\+\.[0-9]\+' | head -1)
        echo "$version"
        return 0
    else
        return 1
    fi
}

# 检查Python工具链
check_python_tools() {
    log_info "检查Python工具链..."

    local tools=("pip" "virtualenv")
    local missing_tools=()

    for tool in "${tools[@]}"; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            missing_tools+=("$tool")
        fi
    done

    if [[ ${#missing_tools[@]} -eq 0 ]]; then
        log_success "Python工具链完整"
        return 0
    else
        log_warning "缺少以下工具: ${missing_tools[*]}"
        # 尝试安装缺失工具
        install_missing_python_tools "${missing_tools[@]}"
        return 0
    fi
}

# 安装缺失的Python工具
install_missing_python_tools() {
    local tools=("$@")

    log_info "尝试安装缺失的Python工具: ${tools[*]}"

    if command -v apt >/dev/null 2>&1; then
        apt install -y python3-pip python3-venv python3-virtualenv >/dev/null 2>&1 || true
        log_success "APT方式安装Python工具完成"
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y python3-pip python3-virtualenv >/dev/null 2>&1 || true
        log_success "DNF方式安装Python工具完成"
    elif command -v yum >/dev/null 2>&1; then
        yum install -y python3-pip python3-virtualenv >/dev/null 2>&1 || true
        log_success "YUM方式安装Python工具完成"
    else
        log_warning "无法自动安装Python工具，请手动安装"
    fi
}

# 创建Python虚拟环境
create_python_virtualenv() {
    local venv_name="$1"
    local python_version="${2:-auto}"
    local requirements_file="${3:-}"

    require_param "$venv_name" "虚拟环境名称"

    log_info "创建Python虚拟环境: $venv_name"

    # 确定使用的Python版本
    local python_cmd
    if [[ "$python_version" == "auto" ]]; then
        python_version="${SYSTEM_PYTHON_VERSION:-3.8}"
    fi

    if command -v "python$python_version" >/dev/null 2>&1; then
        python_cmd="python$python_version"
    else
        python_cmd="python3"
    fi

    local venv_path="$PYTHON_VENV_DIR/$venv_name"
    local log_file="$PYTHON_LOG_DIR/venv_create_$(date +%Y%m%d_%H%M%S).log"

    # 创建虚拟环境
    if $python_cmd -m venv "$venv_path" 2>"$log_file"; then
        log_success "虚拟环境创建成功: $venv_path"

        # 激活并安装基础包
        if activate_and_install_requirements "$venv_path" "$requirements_file"; then
            log_success "虚拟环境初始化和依赖安装完成"
            return 0
        else
            log_error "虚拟环境依赖安装失败"
            return 1
        fi
    else
        log_error "虚拟环境创建失败，查看日志: $log_file"
        return 1
    fi
}

# 激活虚拟环境并安装依赖
activate_and_install_requirements() {
    local venv_path="$1"
    local requirements_file="$2"

    if [[ -z "$requirements_file" ]]; then
        # 安装基础包
        "$venv_path/bin/pip" install -U pip setuptools wheel >/dev/null 2>&1
        log_debug "基础包安装完成"
        return 0
    fi

    if [[ -f "$requirements_file" ]]; then
        "$venv_path/bin/pip" install -r "$requirements_file" >/dev/null 2>&1
        log_debug "依赖文件安装完成"
        return 0
    else
        log_warning "依赖文件不存在，只安装基础包"
        "$venv_path/bin/pip" install -U pip setuptools wheel >/dev/null 2>&1
        return 0
    fi
}

# 配置深度学习环境（PyTorch）
configure_pytorch_environment() {
    local venv_name="$1"
    local cuda_support="${2:-cpu}"
    local torch_version="${3:-stable}"

    require_param "$venv_name" "虚拟环境名称"

    log_info "配置深度学习环境: $venv_name (CUDA: $cuda_support)"

    local venv_path="$PYTHON_VENV_DIR/$venv_name"
    if [[ ! -d "$venv_path" ]]; then
        log_error "虚拟环境不存在: $venv_name"
        return 1
    fi

    local whl_source="${PYTORCH_CONFIGS[$cuda_support]:-$PYTORCH_CONFIGS[cpu]}"
    local log_file="$PYTHON_LOG_DIR/pytorch_install_$(date +%Y%m%d_%H%M%S).log"

    # 检测CUDA支持
    local cuda_version
    cuda_version=$(detect_cuda_version)

    if [[ "$cuda_support" != "cpu" ]] && [[ -n "$cuda_version" ]]; then
        log_info "检测到CUDA版本: $cuda_version"
        # 选择匹配的PyTorch版本
        case "$cuda_version" in
            "11."*) cuda_support="cu118" ;;
            "12."*) cuda_support="cu121" ;;
            *) cuda_support="cpu" ;;
        esac
        whl_source="${PYTORCH_CONFIGS[$cuda_support]}"
    fi

    # 安装PyTorch
    if install_pytorch "$venv_path" "$whl_source" "$log_file"; then
        log_success "PyTorch安装完成 (CUDA: $cuda_support)"
        return 0
    else
        log_error "PyTorch安装失败，查看日志: $log_file"
        return 1
    fi
}

# 检测CUDA版本
detect_cuda_version() {
    # 创建CUDA检测脚本
    cat > "$CUDA_DETECTION_SCRIPT" << 'EOF'
#!/usr/bin/env bash
if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1 | cut -d'.' -f1,2 || echo "unknown"
elif [[ -f /proc/driver/nvidia/version ]]; then
    grep "NVIDIA" /proc/driver/nvidia/version 2>/dev/null | head -1 | grep -o 'Kernel Module.*' | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown"
else
    echo "none"
fi
EOF

    chmod +x "$CUDA_DETECTION_SCRIPT"

    # 执行检测
    local cuda_version
    cuda_version=$("$CUDA_DETECTION_SCRIPT" 2>/dev/null || echo "unknown")

    # 清理检测脚本
    rm "$CUDA_DETECTION_SCRIPT" >/dev/null 2>&1 || true

    if [[ "$cuda_version" == "none" ]] || [[ "$cuda_version" == "unknown" ]]; then
        return 1
    fi

    echo "$cuda_version"
    return 0
}

# 安装PyTorch
install_pytorch() {
    local venv_path="$1"
    local whl_source="$2"
    local log_file="$3"

    # 安装PyTorch和相关包
    local packages=(
        "torch"
        "torchvision"
        "torchaudio"
    )

    for package in "${packages[@]}"; do
        if ! "$venv_path/bin/pip" install "$package" -f "$whl_source" --no-cache-dir >/dev/null 2>&1; then
            echo "安装$package失败" >> "$log_file"
            return 1
        else
            echo "成功安装$package" >> "$log_file"
        fi
    done

    return 0
}

# 管理Python虚拟环境
manage_python_venvs() {
    local action="$1"
    local venv_name="$2"

    require_param "$action" "操作类型"

    case "$action" in
        "list")
            list_virtualenvs
            ;;
        "remove")
            remove_virtualenv "$venv_name"
            ;;
        "backup")
            backup_virtualenv "$venv_name"
            ;;
        "restore")
            restore_virtualenv "$venv_name"
            ;;
        *)
            log_error "不支持的操作: $action"
            return 1
            ;;
    esac

    return 0
}

# 列出所有虚拟环境
list_virtualenvs() {
    log_info "列出所有Python虚拟环境..."

    if [[ -d "$PYTHON_VENV_DIR" ]]; then
        local venv_count=0
        for venv in "$PYTHON_VENV_DIR"/*; do
            if [[ -d "$venv" ]]; then
                local venv_name=$(basename "$venv")
                local python_version=$("$venv/bin/python" --version 2>&1 | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
                local pip_list_count=$(("$venv/bin/pip" list 2>/dev/null | wc -l) -2 || echo "unknown")

                printf "  %s (Python %s, %s 个包)\n" "$venv_name" "$python_version" "$pip_list_count"
                ((venv_count++))
            fi
        done

        echo "总计: $venv_count 个虚拟环境"
    else
        echo "未找到虚拟环境目录"
    fi

    return 0
}

# 删除虚拟环境
remove_virtualenv() {
    local venv_name="$1"

    require_param "$venv_name" "虚拟环境名称"

    local venv_path="$PYTHON_VENV_DIR/$venv_name"

    if [[ -d "$venv_path" ]]; then
        # 确认删除
        echo "警告：此操作将删除虚拟环境 '$venv_name'！"
        read -p "是否继续？(y/N): " confirm
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            log_info "操作已取消"
            return 1
        fi

        rm -rf "$venv_path"
        log_success "虚拟环境删除完成: $venv_name"
        return 0
    else
        log_error "虚拟环境不存在: $venv_name"
        return 1
    fi
}

# 备份虚拟环境
backup_virtualenv() {
    local venv_name="$1"

    require_param "$venv_name" "虚拟环境名称"

    local venv_path="$PYTHON_VENV_DIR/$venv_name"
    if [[ -d "$venv_path" ]]; then
        local timestamp
        timestamp=$(date +%Y%m%d_%H%M%S)
        local backup_path="$PYTHON_BACKUP_DIR/${venv_name}_backup_$timestamp"

        create_dir "$backup_path"

        # 备份虚拟环境
        cp -r "$venv_path" "$backup_path/" 2>/dev/null || {
            log_error "虚拟环境备份失败"
            return 1
        }

        # 生成备份清单
        "$venv_path/bin/pip" freeze > "$backup_path/requirements.txt" 2>/dev/null ||
            echo "# 无法导出包列表" > "$backup_path/requirements.txt"

        echo "# Backup Information" > "$backup_path/backup_info.txt"
        echo "# Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$backup_path/backup_info.txt"
        echo "# Source: $venv_name" >> "$backup_path/backup_info.txt"
        echo "# Python Version: $("$venv_path/bin/python" --version 2>&1)" >> "$backup_path/backup_info.txt"

        log_success "虚拟环境备份完成: $backup_path"
        return 0
    else
        log_error "虚拟环境不存在: $venv_name"
        return 1
    fi
}

# 恢复虚拟环境
restore_virtualenv() {
    local backup_name="$1"

    require_param "$backup_name" "备份名称"

    local backup_path="$PYTHON_BACKUP_DIR/$backup_name"
    if [[ -d "$backup_path" ]]; then
        # 提取虚拟环境名称
        local venv_name=$(echo "$backup_name" | sed 's/_backup_.*$//')

        echo "警告：此操作将恢复虚拟环境 '$venv_name'！"
        read -p "是否继续？(y/N): " confirm
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            log_info "操作已取消"
            return 1
        fi

        # 检查是否已存在同名环境
        local venv_path="$PYTHON_VENV_DIR/$venv_name"
        if [[ -d "$venv_path" ]]; then
            log_warning "虚拟环境已存在，建议先删除后恢复"
            return 1
        fi

        # 恢复虚拟环境
        cp -r "$backup_path" "$PYTHON_VENV_DIR/" 2>/dev/null || {
            log_error "虚拟环境恢复失败"
            return 1
        }

        # 重命名目录
        mv "$PYTHON_VENV_DIR/$backup_name" "$venv_path" 2>/dev/null || {
            log_error "虚拟环境重命名失败"
            return 1
        }

        log_success "虚拟环境恢复完成: $venv_name"
        return 0
    else
        log_error "备份不存在: $backup_name"
        return 1
    fi
}

# 创建Python环境配置模板
create_python_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "deep-learning")
            template_content='{
  "template": {
    "name": "Deep Learning Environment Configuration",
    "version": "1.0.0",
    "description": "深度学习环境配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "python_versions": ["3.8", "3.9", "3.10", "3.11", "3.12"]
    },
    "environment": {
      "python_version": "3.9",
      "virtualenv_name": "pytorch-env",
      "cuda_support": "auto",
      "pytorch_config": {
        "cpu": "https://download.pytorch.org/whl/torch_stable.html",
        "cu118": "https://download.pytorch.org/whl/cu118",
        "cu121": "https://download.pytorch.org/whl/cu121"
      }
    },
    "dependencies": {
      "core": [
        "torch",
        "torchvision",
        "torchaudio"
      ],
      "development": [
        "jupyter",
        "matplotlib",
        "numpy",
        "pandas",
        "scikit-learn"
      ],
      "deployment": [
        "flask",
        "gunicorn",
        "uvicorn"
      ]
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "web-development")
            template_content='{
  "template": {
    "name": "Web Development Environment Configuration",
    "version": "1.0.0",
    "description": "Web开发环境配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "python_versions": ["3.8", "3.9", "3.10", "3.11"]
    },
    "environment": {
      "python_version": "3.9",
      "virtualenv_name": "web-dev-env",
      "package_manager": "pip"
    },
    "dependencies": {
      "core": [
        "flask",
        "django",
        "fastapi"
      ],
      "frontend": [
        "requests",
        "beautifulsoup4",
        "selenium"
      ],
      "database": [
        "sqlalchemy",
        "pymongo",
        "psycopg2-binary"
      ],
      "testing": [
        "pytest",
        "unittest",
        "coverage"
      ]
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "general-development")
            template_content='{
  "template": {
    "name": "General Development Environment Configuration",
    "version": "1.0.0",
    "description": "通用开发环境配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "python_versions": ["3.8", "3.9", "3.10", "3.11", "3.12"]
    },
    "environment": {
      "python_version": "3.9",
      "virtualenv_name": "general-dev-env",
      "installation_strategy": "latest_stable"
    },
    "dependencies": {
      "essential": [
        "pip",
        "setuptools",
        "wheel"
      ],
      "development": [
        "jupyter",
        "ipython",
        "pylint",
        "black"
      ],
      "scientific": [
        "numpy",
        "scipy",
        "matplotlib",
        "pandas"
      ]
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
        log_success "Python环境配置模板创建成功: $output_path"
        return 0
    else
        log_error "Python环境配置模板创建失败: $output_path"
        return 1
    fi
}

# 生成Python环境报告
generate_python_report() {
    local report_file="${1:-$PYTHON_LOG_DIR/python_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    local total_venvs=0
    local total_backups=0
    local system_python="unknown"

    # 统计虚拟环境数量
    if [[ -d "$PYTHON_VENV_DIR" ]]; then
        total_venvs=$(find "$PYTHON_VENV_DIR" -type d -name "*" ! -name "$(basename "$PYTHON_VENV_DIR")" | wc -l)
    fi

    # 统计备份数量
    if [[ -d "$PYTHON_BACKUP_DIR" ]]; then
        total_backups=$(find "$PYTHON_BACKUP_DIR" -type d -name "*" ! -name "$(basename "$PYTHON_BACKUP_DIR")" | wc -l)
    fi

    # 获取系统Python版本
    system_python=$(get_system_python_version)

    local report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "python_environment": {
      "system_python_version": "$system_python",
      "total_virtualenvs": $total_venvs,
      "total_backups": $total_backups,
      "supported_versions": $(printf '%s\n' "${SUPPORTED_PYTHON_VERSIONS[@]}" | jq -R . | jq -s .),
      "pytorch_configurations": {
        "cpu": "${PYTORCH_CONFIGS[cpu]}",
        "cuda_118": "${PYTORCH_CONFIGS[cu118]}",
        "cuda_121": "${PYTORCH_CONFIGS[cu121]}"
      }
    },
    "statistics": {
      "log_files": $(find "$PYTHON_LOG_DIR" -name "*.log" 2>/dev/null | wc -l),
      "config_templates": $(find "$PYTHON_ENV_DIR" -name "*.json" 2>/dev/null | wc -l)
    },
    "locations": {
      "env_dir": "$PYTHON_ENV_DIR",
      "venv_dir": "$PYTHON_VENV_DIR",
      "log_dir": "$PYTHON_LOG_DIR",
      "backup_dir": "$PYTHON_BACKUP_DIR"
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "Python环境报告生成成功: $report_file"

    # 格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示Python环境系统信息
main() {
    echo "Python环境配置系统初始化完成"
    echo "功能包括:"
    echo "  - Python虚拟环境管理"
    echo "  - 深度学习环境配置 (PyTorch)"
    echo "  - CUDA支持检测"
    echo "  - 依赖包管理"
    echo "  - 环境备份与恢复"
    echo "  - 配置模板生成"
    echo "  - 环境报告生成"
    echo ""
    echo "支持的Python版本:"
    for version in "${SUPPORTED_PYTHON_VERSIONS[@]}"; do
        echo "  - $version"
    done
    echo ""
    echo "PyTorch配置:"
    for config in "${!PYTORCH_CONFIGS[@]}"; do
        echo "  - $config: ${PYTORCH_CONFIGS[$config]}"
    done
}

# 参数解析（主要用于测试和调试）
case "${1:-}" in
    --init)
        init_python_environment
        exit $?
        ;;
    --create-venv)
        require_param "${2:-}" "虚拟环境名称"
        create_python_virtualenv "$2" "${3:-auto}" "${4:-}"
        exit $?
        ;;
    --configure-torch)
        require_param "${2:-}" "虚拟环境名称"
        configure_pytorch_environment "$2" "${3:-cpu}" "${4:-stable}"
        exit $?
        ;;
    --manage)
        require_param "${2:-}" "操作类型"
        manage_python_venvs "$2" "${3:-}"
        exit $?
        ;;
    --template)
        require_param "${2:-}" "模板类型"
        require_param "${3:-}" "输出路径"
        create_python_config_template "$2" "$3"
        exit $?
        ;;
    --report)
        generate_python_report "$2"
        exit $?
        ;;
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --init                      初始化Python环境系统"
        echo "  --create-venv NAME [PYVER] [REQ]  创建Python虚拟环境"
        echo "  --configure-torch VENV [CUDA] [VERSION]  配置深度学习环境"
        echo "  --manage ACTION [NAME]      管理虚拟环境 (list|remove|backup|restore)"
        echo "  --template TYPE PATH        创建配置模板"
        echo "  --report [FILE]             生成环境报告"
        echo "  --help, -h                  显示帮助"
        exit 0
        ;;
    *)
        error_exit "未知参数: $1"
        ;;
esac

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_python_environment

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi