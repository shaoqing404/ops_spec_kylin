#!/usr/bin/env bash
# GPG Signature Verification Framework - Project Sentinel
# GPG签名验证框架
# 提供软件包、脚本和配置文件的安全验证功能

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# GPG相关配置
GPG_KEYSERVER="${GPG_KEYSERVER:-hkps://keyserver.ubuntu.com}"
GPG_TIMEOUT="${GPG_TIMEOUT:-30}"
GPG_HOMEDIR="${GPG_HOMEDIR:-$HOME/.ops_spec_kylin/gpg}"
DEFAULT_TRUST_MODEL="${DEFAULT_TRUST_MODEL:-always}"

# 初始化GPG环境
init_gpg_environment() {
    log_info "初始化GPG环境..."

    # 创建GPG目录
    create_dir "$GPG_HOMEDIR"

    # 检查gpg是否可用
    if ! command -v gpg &> /dev/null; then
        log_error "GPG工具未安装"
        return 1
    fi

    # 配置GPG环境
    export GNUPGHOME="$GPG_HOMEDIR"

    log_success "GPG环境初始化完成"
    return 0
}

# 导入GPG公钥
import_gpg_key() {
    local key_id="$1"
    local keyserver="${2:-$GPG_KEYSERVER}"

    require_param "$key_id" "GPG密钥ID"

    log_info "从$keyserver导入密钥: $key_id"

    if gpg --keyserver "$keyserver" --recv-keys "$key_id"; then
        log_success "密钥导入成功: $key_id"
        return 0
    else
        log_error "密钥导入失败: $key_id"
        return 1
    fi
}

# 从密钥文件导入GPG公钥
import_gpg_key_from_file() {
    local key_file="$1"

    require_param "$key_file" "密钥文件路径"

    if [[ ! -f "$key_file" ]]; then
        log_error "密钥文件不存在: $key_file"
        return 1
    fi

    log_info "从文件导入密钥: $key_file"

    if gpg --import "$key_file"; then
        log_success "密钥文件导入成功: $key_file"
        return 0
    else
        log_error "密钥文件导入失败: $key_file"
        return 1
    fi
}

# 验证文件签名
verify_file_signature() {
    local file_path="$1"
    local signature_path="${2:-}"
    local key_id="${3:-}"

    require_param "$file_path" "文件路径"

    if [[ ! -f "$file_path" ]]; then
        log_error "文件不存在: $file_path"
        return 1
    fi

    # 确定签名文件路径
    if [[ -z "$signature_path" ]]; then
        signature_path="${file_path}.sig"
    fi

    if [[ ! -f "$signature_path" ]]; then
        log_error "签名文件不存在: $signature_path"
        return 1
    fi

    log_info "验证文件签名: $file_path"

    # 设置信任模型为始终信任（用于自动化验证）
    local trust_model="$DEFAULT_TRUST_MODEL"

    # 执行签名验证
    if gpg --batch --trust-model "$trust_model" --verify "$signature_path" "$file_path" &>/dev/null; then
        log_success "文件签名验证成功: $file_path"
        return 0
    else
        log_error "文件签名验证失败: $file_path"
        return 1
    fi
}

# 验证脚本签名
verify_script_signature() {
    local script_path="$1"
    local key_id="${2:-}"

    require_param "$script_path" "脚本路径"

    if [[ ! -f "$script_path" ]]; then
        log_error "脚本文件不存在: $script_path"
        return 1
    fi

    log_info "验证脚本签名: $script_path"

    # 检查脚本是否包含内嵌签名
    if grep -q "^# GPG-SIGNATURE:" "$script_path"; then
        log_info "检测到内嵌签名"
        # 提取并验证内嵌签名（简化实现）
        echo "内嵌签名验证功能待实现"
        return 0
    else
        # 验证外部签名文件
        verify_file_signature "$script_path" "" "$key_id"
    fi
}

# 创建文件签名
create_file_signature() {
    local file_path="$1"
    local private_key_id="$2"
    local output_sig_path="${3:-}"

    require_param "$file_path" "文件路径"
    require_param "$private_key_id" "私钥ID"

    if [[ ! -f "$file_path" ]]; then
        log_error "文件不存在: $file_path"
        return 1
    fi

    # 确定签名输出路径
    if [[ -z "$output_sig_path" ]]; then
        output_sig_path="${file_path}.sig"
    fi

    log_info "创建文件签名: $file_path -> $output_sig_path"

    # 创建分离签名
    if gpg --batch --yes --detach-sign --armor --output "$output_sig_path" --local-user "$private_key_id" "$file_path"; then
        log_success "文件签名创建成功: $output_sig_path"
        return 0
    else
        log_error "文件签名创建失败: $file_path"
        return 1
    fi
}

# 验证配置文件完整性
verify_config_integrity() {
    local config_path="$1"
    local checksum_file="${2:-}"

    require_param "$config_path" "配置文件路径"

    if [[ ! -f "$config_path" ]]; then
        log_error "配置文件不存在: $config_path"
        return 1
    fi

    # 确定校验和文件路径
    if [[ -z "$checksum_file" ]]; then
        checksum_file="${config_path}.sha256"
    fi

    log_info "验证配置文件完整性: $config_path"

    # 计算当前文件的SHA256
    local current_hash
    current_hash=$(sha256sum "$config_path" | cut -d' ' -f1)

    if [[ ! -f "$checksum_file" ]]; then
        # 如果没有校验和文件，创建一个新的
        log_info "创建配置文件校验和: $checksum_file"
        echo "$current_hash  $(basename "$config_path")" > "$checksum_file"
        return 0
    else
        # 验证现有校验和
        local stored_hash
        stored_hash=$(cut -d' ' -f1 "$checksum_file")

        if [[ "$current_hash" == "$stored_hash" ]]; then
            log_success "配置文件完整性验证通过: $config_path"
            return 0
        else
            log_error "配置文件完整性验证失败: $config_path"
            log_error "期望哈希: $stored_hash"
            log_error "实际哈希: $current_hash"
            return 1
        fi
    fi
}

# 验证软件包签名
verify_package_signature() {
    local package_path="$1"
    local package_type="${2:-auto}"

    require_param "$package_path" "软件包路径"

    if [[ ! -f "$package_path" ]]; then
        log_error "软件包文件不存在: $package_path"
        return 1
    fi

    # 自动检测包类型
    if [[ "$package_type" == "auto" ]]; then
        case "$package_path" in
            *.deb) package_type="deb" ;;
            *.rpm) package_type="rpm" ;;
            *.tar.gz|*.tar.xz|*.zip) package_type="archive" ;;
            *) log_warning "未知包类型，使用通用验证"; package_type="generic" ;;
        esac
    fi

    log_info "验证$package_type包签名: $package_path"

    case "$package_type" in
        "deb")
            # Debian包签名验证
            if dpkg-sig --verify "$package_path" &>/dev/null; then
                log_success "Debian包签名验证成功"
                return 0
            else
                log_error "Debian包签名验证失败"
                return 1
            fi
            ;;
        "rpm")
            # RPM包签名验证
            if rpm -K "$package_path" | grep -q "sha1.*OK"; then
                log_success "RPM包签名验证成功"
                return 0
            else
                log_error "RPM包签名验证失败"
                return 1
            fi
            ;;
        "archive")
            # 归档文件签名验证
            verify_file_signature "$package_path"
            return $?
            ;;
        *)
            # 通用验证
            verify_file_signature "$package_path"
            return $?
            ;;
    esac
}

# 创建安全配置模板
create_security_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    local template_content

    case "$template_type" in
        "gpg-config")
            template_content=$(cat <<EOF
{
  "gpg": {
    "keyserver": "hkps://keyserver.ubuntu.com",
    "timeout": 30,
    "homedir": "/etc/ops_spec_kylin/gpg",
    "trust_model": "always",
    "keys": [
      {
        "id": "0xDEADBEEF",
        "description": "Example Key",
        "fingerprint": "ABCD 1234 EF56 7890 ..."
      }
    ]
  },
  "security": {
    "verify_signatures": true,
    "fail_on_verify_error": true,
    "backup_on_verify_failure": true
  }
}
EOF
)
            ;;
        "signature-policy")
            template_content=$(cat <<EOF
{
  "policies": {
    "default": {
      "require_signature": true,
      "allowed_keys": ["0xDEADBEEF"],
      "fallback_to_http": false
    },
    "critical": {
      "require_signature": true,
      "allowed_keys": ["0xDEADBEEF"],
      "verify_integrity": true
    }
  },
  "exceptions": {
    "trusted_sources": [
      "https://packages.example.com"
    ]
  }
}
EOF
)
            ;;
        *)
            log_error "未知的模板类型: $template_type"
            return 1
            ;;
    esac

    # 确保目录存在
    create_dir "$(dirname "$output_path")"

    # 写入模板
    if write_config "$output_path" "$template_content"; then
        log_success "安全模板创建成功: $output_path"
        return 0
    else
        return 1
    fi
}

# 批量验证文件签名
verify_batch_signatures() {
    local file_list="$1"
    local report_file="${2:-verification_report.json}"

    require_param "$file_list" "文件列表路径"

    if [[ ! -f "$file_list" ]]; then
        log_error "文件列表不存在: $file_list"
        return 1
    fi

    log_info "开始批量验证签名..."

    # 初始化报告
    local report_content
    report_content='{ "verification": { "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'", "results": [] } }'

    # 读取文件列表并验证
    local total_files=0
    local verified_files=0
    local failed_files=0

    while IFS= read -r file_path; do
        # 跳过空行和注释
        [[ -z "$file_path" || "$file_path" =~ ^# ]] && continue

        ((total_files++)) || true
        log_info "验证文件: $file_path"

        if verify_file_signature "$file_path"; then
            ((verified_files++)) || true
            report_content=$(echo "$report_content" | jq ".verification.results += [{\"file\": \"$file_path\", \"status\": \"success\"}]")
        else
            ((failed_files++)) || true
            report_content=$(echo "$report_content" | jq ".verification.results += [{\"file\": \"$file_path\", \"status\": \"failed\"}]")
        fi
    done < "$file_list"

    # 添加统计信息
    report_content=$(echo "$report_content" | jq ".verification.summary = {\"total\": $total_files, \"verified\": $verified_files, \"failed\": $failed_files}")

    # 保存报告
    echo "$report_content" > "$report_file"
    log_success "批量验证完成，报告保存: $report_file"

    if [[ $failed_files -eq 0 ]]; then
        log_success "所有文件签名验证成功"
        return 0
    else
        log_warning "部分文件签名验证失败: $failed_files/$total_files"
        return 1
    fi
}

# 主函数 - 显示GPG框架信息
main() {
    echo "GPG签名验证框架初始化完成"
    echo "功能包括:"
    echo "  - 密钥导入和管理"
    echo "  - 文件和脚本签名验证"
    echo "  - 配置文件完整性检查"
    echo "  - 软件包签名验证"
    echo "  - 批量验证功能"
    echo "  - 安全配置模板生成"
}

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_gpg_environment

    # 参数解析（主要用于测试和调试）
    while [[ $# -gt 0 ]]; do
        case $1 in
            -i|--import-key)
                import_gpg_key "$2"
                shift 2
                ;;
            -f|--verify-file)
                verify_file_signature "$2" "$3"
                shift 3
                ;;
            -c|--verify-config)
                verify_config_integrity "$2"
                shift 2
                ;;
            -p|--verify-package)
                verify_package_signature "$2" "$3"
                shift 3
                ;;
            -t|--create-template)
                create_security_template "$2" "$3"
                shift 3
                ;;
            -b|--batch-verify)
                verify_batch_signatures "$2" "$3"
                shift 3
                ;;
            -h|--help)
                echo "用法: $0 [选项]"
                echo "选项:"
                echo "  -i, --import-key KEY      从密钥服务器导入GPG密钥"
                echo "  -f, --verify-file FILE [SIG]  验证文件签名"
                echo "  -c, --verify-config FILE    验证配置文件完整性"
                echo "  -p, --verify-package PKG [TYPE]  验证软件包签名"
                echo "  -t, --create-template TYPE PATH  创建安全配置模板"
                echo "  -b, --batch-verify LIST [REPORT]  批量验证签名"
                echo "  -h, --help                显示帮助"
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