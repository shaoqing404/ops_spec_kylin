# Phase 1: API Contracts

## Command Line Interface (CLI) Contracts

### 主引导命令

```bash
# 基本用法
bootstrap.sh [--mode <mode>] [--config <file>] [--dry-run] [--verbose]

# 专家模式解锁
bootstrap.sh --unlock-expert [--password <password>]

# 模式说明
--mode <mode>        # safe|expert (默认: safe)
--config <file>      # 指定配置文件路径
--dry-run            # 仅显示将要执行的操作，不实际执行
--verbose            # 输出详细日志
--help              # 显示帮助信息
```

### 发行版检测命令

```bash
# 检测系统信息
distro_detect.sh [--format <format>] [--output <file>]

# 参数说明
--format <format>    # json|text (默认: json)
--output <file>      # 输出文件路径
```

### 镜像源管理命令

```bash
# 测试镜像源可用性
mirror_probe.sh [--distro <distro>] [--mirrors <list>]

# 切换镜像源
switch_mirrors.sh --profile <profile> [--backup] [--force]

# 恢复源配置
restore_sources.sh [--backup-file <file>]

# 参数说明
--profile <profile>  # tuna|ustc|official|aliyun
--backup            # 强制创建备份
--force             # 忽略测试结果直接切换
```

### Python环境配置命令

```bash
# 安装Miniconda
setup_conda.sh [--mirror <mirror>] [--dir <directory>] [--version <version>]

# 检查安装状态
setup_conda.sh --check

# 参数说明
--mirror <mirror>    # auto|tuna|ustc|official
--dir <directory>    # 安装目录 (默认: ~/miniconda3)
--version <version>  # Miniconda版本
```

### 工具链安装命令

```bash
# 安装C/C++工具链
toolchain_install.sh [--lang <lang>] [--packages <list>] [--yes]

# 参数说明
--lang <lang>        # cpp|c (默认: cpp)
--packages <list>   # 指定额外包列表
--yes                # 自动确认安装
```

## 脚本接口规范

### 返回码规范

| 返回码 | 含义 | 说明 |
|--------|------|------|
| 0 | SUCCESS | 操作成功完成 |
| 1 | GENERAL_ERROR | 一般错误 |
| 2 | CONFIG_ERROR | 配置错误 |
| 3 | NETWORK_ERROR | 网络连接错误 |
| 4 | PERMISSION_ERROR | 权限不足 |
| 5 | PACKAGE_ERROR | 包管理器错误 |
| 6 | VALIDATION_ERROR | 验证失败 |
| 7 | INTERRUPTED | 用户中断 |

### 环境变量接口

```bash
# 系统检测相关
export DETECTED_DISTRO="deepin"
export DETECTED_VERSION="23"
export PACKAGE_MANAGER="apt"

# 配置相关
export CONFIG_MODE="safe"
export CONFIG_FILE="/path/to/config.json"

# 日志相关
export LOG_LEVEL="INFO"
export LOG_DIR="./logs"

# 网络相关
export MIRROR_TIMEOUT="3"
export HTTP_PROXY=""
```

## 配置文件格式

### 主配置文件 (config.json)

```json
{
  "version": "1.0",
  "mode": "safe",
  "system": {
    "distribution": "auto",
    "package_manager": "auto",
    "architecture": "auto"
  },
  "mirrors": {
    "profile": "tuna",
    "backup_before_change": true,
    "test_timeout": 3
  },
  "conda": {
    "enable": true,
    "mirror": "tuna",
    "install_dir": "~/miniconda3"
  },
  "toolchain": {
    "enable": true,
    "languages": ["c", "cpp"],
    "extra_packages": []
  },
  "monitoring": {
    "enable": true,
    "tools": ["top", "htop", "ps"]
  },
  "security": {
    "enable": true,
    "tools": ["clamav"]
  }
}
```

### 系统信息输出格式

```json
{
  "id": "uuid",
  "distribution": "deepin",
  "version": "23",
  "codename": "beethoven",
  "package_manager": "apt",
  "architecture": "x86_64",
  "kernel_version": "6.6.0",
  "detected_at": "2025-10-27T12:00:00Z"
}
```

## 错误处理规范

### 错误输出格式

```json
{
  "error": {
    "code": "NETWORK_ERROR",
    "message": "Failed to connect to mirror server",
    "details": "Connection timeout after 3 seconds",
    "timestamp": "2025-10-27T12:00:00Z",
    "suggestion": "Check network connection or try another mirror"
  }
}
```

### 日志格式规范

```text
[2025-10-27 12:00:00] INFO: Starting system detection
[2025-10-27 12:00:01] DEBUG: Reading /etc/os-release
[2025-10-27 12:00:01] INFO: Detected distribution: deepin 23
[2025-10-27 12:00:01] ERROR: Failed to connect to mirror: timeout
```

## 测试接口

### 单元测试框架

```bash
# 运行所有测试
bats tests/*.bats

# 运行特定测试
bats tests/distro_detect.bats

# 输出详细信息
bats -t tests/*.bats
```

### 测试用例示例

```bash
# distro_detect.bats
@test "detect deepin distribution" {
  run ./distro_detect.sh --format text
  [ "$status" -eq 0 ]
  [[ "$output" == *"deepin"* ]]
}

@test "validate mirror connectivity" {
  run ./mirror_probe.sh --distro deepin --mirrors tuna
  [ "$status" -eq 0 ]
  [[ "$output" == *"tuna successful"* ]]
}
```

## 兼容性要求

### Shell版本要求
- 最低要求: Bash 4.0+
- 推荐版本: Bash 5.0+
- POSIX兼容模式支持

### 系统要求
- Linux内核: 4.0+
- 包管理器: apt, dnf, yum, zypper
- 网络工具: curl, wget, ping

### 依赖要求
- curl 或 wget (网络请求)
- gpg (签名验证)
- jq (JSON处理，可选)
- lsb-release (系统信息，可选)