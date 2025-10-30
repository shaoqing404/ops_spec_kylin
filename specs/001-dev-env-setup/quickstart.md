# Phase 1: Quickstart Guide

## 快速开始

### 环境要求

- **操作系统**: 国产桌面发行版 (deepin/UOS/Kylin/NeoKylin) 或主流Linux发行版
- **权限**: 需要管理员权限 (sudo或root)
- **网络**: 需要互联网连接 (支持离线模式)
- **Shell**: Bash 4.0+ (推荐Bash 5.0+)

### 安装前提

```bash
# 确保系统更新
sudo apt update && sudo apt upgrade -y  # Debian/Ubuntu系
# 或
sudo dnf update -y                     # RHEL/CentOS/Fedora系

# 安装基本依赖
sudo apt install -y curl wget git jq     # Debian/Ubuntu系
# 或
sudo dnf install -y curl wget git jq     # RHEL/CentOS/Fedora系
```

### 快速启动

```bash
# 克隆项目
git clone https://github.com/your-org/project-sentinel.git
cd project-sentinel

# 运行主引导脚本
sudo ./scripts/bootstrap.sh

# 或使用专家模式
sudo ./scripts/bootstrap.sh --expert
```

## 核心命令

### 1. 系统检测

```bash
# 检测当前系统信息
./scripts/distro_detect.sh --format json

# 输出示例
{
  "distribution": "deepin",
  "version": "23",
  "package_manager": "apt",
  "architecture": "x86_64"
}
```

### 2. 镜像源切换

```bash
# 测试镜像源可用性
./scripts/mirror_probe.sh --distribution deepin --test-all

# 切换到TUNA镜像
sudo ./scripts/switch_mirrors.sh --mirror tuna --distribution auto

# 恢复默认源（功能开发中，参考 T023/T025）
# 当前可从 configs/backup/ 手动恢复Apt/Yum配置
```

### 3. Python环境配置

```bash
# 初始化Python环境管理组件
./scripts/python_env.sh --init

# 创建虚拟环境并安装基础依赖
./scripts/python_env.sh --create-venv dev

# 生成通用开发环境模板
./scripts/python_env.sh --template general-development ./configs/python/general-dev.json
```

### 4. C/C++工具链安装

```bash
# 初始化工具链管理器并安装常用工具
./scripts/cpp_toolchain.sh --init
sudo ./scripts/cpp_toolchain.sh --manage install-tools

# 验证编译器安装
gcc --version
g++ --version
make --version
```

### 5. 开发工具安装

```bash
# 初始化监控与安全工具管理器
./scripts/monitoring_security.sh --init

# 安装推荐的监控与安全工具
sudo ./scripts/monitoring_security.sh --install-tools
```

## 配置文件使用

### 创建自定义配置

```bash
cat > custom-config.json << 'EOF'
{
  "version": "1.0",
  "mode": "safe",
  "mirrors": {
    "profile": "ustc",
    "backup_before_change": true
  },
  "conda": {
    "enable": true,
    "mirror": "tuna",
    "install_dir": "~/miniconda3"
  },
  "toolchain": {
    "enable": true,
    "languages": ["c", "cpp"]
  }
}
EOF
```

### 使用自定义配置

```bash
sudo ./scripts/bootstrap.sh --config custom-config.json
```

## 专家模式

### 解锁专家模式

```bash
# 直接启用专家模式
sudo ./scripts/bootstrap.sh --expert

# 亦可在配置文件中设置 "mode": "expert"（待T048实现安全校验）
```

### 专家模式功能

- 系统级配置修改
- 内核参数调整
- 高级网络配置
- 自定义包源添加

## 质量检查

### 语法检查

```bash
# 检查Shell脚本语法
shellcheck scripts/*.sh

# 运行单元测试
bats tests/*.bats
```

### 功能验证

```bash
# 干运行检查
sudo ./scripts/bootstrap.sh --dry-run

# 验证安装结果
./scripts/distro_detect.sh
./scripts/setup_conda.sh --check
```

## 故障排除

### 常见问题

**权限错误**
```bash
# 确保以管理员身份运行
sudo ./scripts/bootstrap.sh

# 检查文件权限
ls -la scripts/
chmod +x scripts/*.sh
```

**网络连接问题**
```bash
# 测试网络连接
ping -c 3 mirrors.tuna.tsinghua.edu.cn

# 使用离线模式
sudo ./scripts/bootstrap.sh --offline
```

**包安装失败**
```bash
# 更新包列表
sudo apt update    # Debian/Ubuntu系
# 或
sudo dnf check-update  # RHEL/CentOS/Fedora系
```

### 日志查看

```bash
# 查看最近的日志
tail -f logs/bootstrap.log

# 查看详细调试信息
export LOG_LEVEL=DEBUG
sudo ./scripts/bootstrap.sh
```

## 下一步

完成基础配置后，您可以：

1. **查看完整文档**: `docs/ops-cookbook.md`
2. **自定义配置**: 参考 `configs/` 目录的示例配置
3. **扩展功能**: 添加新的工具链或配置选项
4. **贡献代码**: 参与项目开发，遵循 `CONTRIBUTING.md`

## 获得帮助

- **项目文档**: `docs/` 目录
- **问题反馈**: 提交GitHub Issue
- **社区支持**: 参考项目Wiki和FAQ

---

**提示**: 始终建议先使用 `--dry-run` 选项测试脚本，确保了解将要执行的操作。
