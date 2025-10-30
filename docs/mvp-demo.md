# Project Sentinel - MVP演示文档

## 概述

Project Sentinel是一个国产桌面开发者发行版的一键开发环境配置工具。它通过AI驱动的运维框架，让用户可以用自然语言完成专业的运维操作。

## 核心功能

### 1. 系统检测与识别
- **发行版检测**: 自动识别Deepin、UOS、Kylin等国产发行版
- **包管理器适配**: 支持apt、dnf、zypper等主流包管理器
- **架构检测**: 支持x86_64、arm64等架构

### 2. 国内镜像源配置
- **TUNA镜像**: 清华大学开源软件镜像站
- **USTC镜像**: 中国科学技术大学镜像站
- **自动测试**: 网络连接和镜像源健康检测

### 3. 开发环境配置
- **Miniconda安装**: 自动安装并配置国内pip/conda镜像
- **C/C++工具链**: 一键安装完整的开发工具
- **开发工具**: 安装htop、tmux等常用工具

### 4. 安全与监控
- **ClamAV安装**: 开源杀毒软件
- **系统监控工具**: 实时监控系统状态

## 快速开始

### 环境要求

- **操作系统**: Deepin 23、UOS、Kylin、Ubuntu、Debian等
- **架构**: x86_64、arm64
- **网络**: 需要互联网连接（支持离线模式）
- **权限**: 需要root权限执行某些操作

### 安装依赖

```bash
# 安装开发工具（推荐）
sudo apt install -y shellcheck bats jq python3

# 验证环境
shellcheck --version
bats --version
python3 --version
```

### 运行引导脚本

```bash
# 标准模式运行
./scripts/bootstrap.sh

# 专家模式（启用高级功能）
./scripts/bootstrap.sh --expert

# 安全模式（限制高风险操作）
./scripts/bootstrap.sh --safe

# 离线模式（使用本地缓存）
./scripts/bootstrap.sh --offline

# 模拟执行（不实际修改系统）
./scripts/bootstrap.sh --dry-run

# 详细输出模式
./scripts/bootstrap.sh --verbose
```

## 使用示例

### 1. 基本检测
```bash
# 检测系统信息
./scripts/distro_detect.sh

# 输出JSON格式
./scripts/distro_detect.sh --format json

# 输出到文件
./scripts/distro_detect.sh --format json --output system_info.json
```

### 2. 包管理器操作
```bash
# 初始化包管理器
./scripts/package_manager.sh

# 列出支持的操作
./scripts/package_manager.sh

# 更新包列表
./scripts/package_manager.sh update

# 安装包
./scripts/package_manager.sh install curl wget git

# 生成报告
./scripts/package_manager.sh --report package_report.json
```

### 3. 镜像源切换
```bash
# 切换到TUNA镜像（自动检测）
./scripts/switch_mirrors.sh --auto

# 手动指定镜像
./scripts/switch_mirrors.sh --mirror tuna

# 恢复原始配置（功能开发中，请关注 T023 任务状态）
# 目前可通过备份目录手动恢复，后续会新增专用脚本
```

### 4. Python环境配置
```bash
# 初始化Python环境框架
./scripts/python_env.sh --init

# 创建名为dev的虚拟环境（自动匹配系统Python版本）
./scripts/python_env.sh --create-venv dev

# 生成配置模板（示例：通用开发环境）
./scripts/python_env.sh --template general-development ./configs/python/general-dev.json
```

### 5. 工具链安装
```bash
# 安装C/C++工具链
./scripts/cpp_toolchain.sh --init

# 自定工具列表
./scripts/cpp_toolchain.sh --manage install-tools
```

## 配置文件说明

### default-config.json

主要配置项：

```json
{
  "bootstrap": {
    "default_mode": "safe",
    "enable_offline_detection": true,
    "gpg_verification": true
  },
  "mirrors": {
    "default_provider": "tuna",
    "test_timeout": 3
  },
  "conda": {
    "install_if_missing": true,
    "default_mirror": "tuna"
  }
}
```

## 日志和监控

### 日志文件位置
- **引导日志**: `./logs/bootstrap_*.log`
- **错误日志**: `./logs/error_*.log`
- **GPG验证日志**: `./logs/gpg_verification_*.log`

### 查看日志
```bash
# 查看最近的引导日志
ls -la logs/bootstrap_*.log | tail -1 | xargs cat

# 查看实时日志
tail -f logs/bootstrap_*.log
```

## 故障排除

### 常见问题

1. **权限错误**
   ```bash
   # 确保脚本有执行权限
   chmod +x scripts/*.sh

   # 使用sudo执行需要权限的操作
   sudo ./scripts/bootstrap.sh
   ```

2. **网络连接问题**
   ```bash
   # 测试网络连接
   ping 8.8.8.8

   # 使用离线模式
   ./scripts/bootstrap.sh --offline
   ```

3. **依赖缺失**
   ```bash
   # 安装缺少的依赖
   sudo apt install -y shellcheck bats jq python3
   ```

4. **脚本执行失败**
   ```bash
   # 查看详细错误信息
   ./scripts/bootstrap.sh --verbose

   # 检查日志文件
   cat logs/error_*.log
   ```

### 调试模式

```bash
# 启用调试模式
bash -x ./scripts/bootstrap.sh

# 检查语法错误
shellcheck ./scripts/bootstrap.sh
```

## 安全注意事项

### 宪法原则遵循

1. **幂等性**: 所有脚本支持重复执行，不会造成系统损害
2. **安全性**: 所有网络操作前进行GPG验证
3. **最小权限**: 仅在必要时请求提权
4. **可观测性**: 详细的日志记录和状态报告
5. **离线优先**: 提供离线模式和本地缓存

### 备份和恢复

```bash
# 创建系统备份
./scripts/backup_manager.sh

# 列出所有备份
./scripts/backup_manager.sh list

# 从备份恢复
./scripts/backup_manager.sh restore backup_name
```

## 性能和优化

### 执行时间
- **完整引导**: 约10分钟（取决于网络和系统）
- **镜像切换**: 约2分钟
- **工具链安装**: 约5分钟

### 优化建议

1. **网络优化**: 使用国内镜像源
2. **缓存策略**: 启用离线模式减少重复下载
3. **并行执行**: 在支持的情况下并行执行任务

## 扩展开发

### 添加新发行版支持

1. 在`distro_detect.sh`中添加发行版映射
2. 在配置文件中添加对应的包管理器设置
3. 测试兼容性并更新文档

### 添加新工具

1. 创建对应的安装脚本
2. 添加到工具链配置中
3. 更新文档和测试

## 联系和支持

### 问题反馈
- 创建Issue报告问题
- 提供详细的错误信息和日志
- 包含系统信息和网络环境

### 贡献代码
- Fork项目并创建特性分支
- 遵循编码规范和测试要求
- 提交Pull Request并等待审核

## 版本信息

- **当前版本**: 1.0.0 (MVP)
- **发布日期**: 2025-10-29
- **开发状态**: 活跃开发中

---

*本演示文档基于Project Sentinel MVP版本，功能和接口可能在后续版本中有所调整。*
