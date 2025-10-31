---
description: Install and configure Miniconda with domestic mirror sources (TUNA/USTC) for Python development environment.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 安装 Miniconda 并配置国内 pip/conda 镜像源, 提供完整的 Python 开发环境

**Usage**:
```
/ops.conda [--action=install|check|update] [--mirror=tuna|ustc|auto] [--yes] [--dry-run]
```

**参数**:
- `--action`: 操作类型 (install/check/update, 默认 install)
- `--mirror`: 镜像源选择 (tuna/ustc/auto, 默认 auto)
- `--yes`: 自动确认所有提示
- `--dry-run`: 干运行, 不实际执行

**先决条件**: 管理员权限 (sudo/root) 用于系统级安装

**步骤**:

1. **环境检测**:
   - 检查是否已安装 Miniconda/Anaconda
   - 检测系统架构 (x86_64/arm64)
   - 验证磁盘空间 (至少 5GB)

2. **Miniconda 安装 (--action=install)**:
   - 下载 Miniconda 安装包 (使用清华镜像)
   - 验证安装包完整性 (SHA256)
   - 执行静默安装到 /opt/miniconda3 或 ~/miniconda3
   - 配置环境变量到 ~/.bashrc

3. **镜像源配置**:
   - 配置 pip 镜像: 生成 ~/.pip/pip.conf
   - 配置 conda 镜像: 生成 ~/.condarc
   - 测试镜像源连通性

4. **环境验证 (--action=check)**:
   - 验证 conda 命令可用
   - 检查 Python 版本
   - 测试 pip/conda 镜像源工作正常
   - 显示已安装的包列表

5. **更新与维护 (--action=update)**:
   - 更新 conda 自身
   - 更新 base 环境
   - 清理缓存

**输出示例**:
```json
{
  "status": "success",
  "conda_version": "24.1.2",
  "python_version": "3.11.7",
  "install_path": "/opt/miniconda3",
  "mirror_source": "tuna",
  "environments": ["base"],
  "pip_config": "~/.pip/pip.conf",
  "conda_config": "~/.condarc"
}
```

**质量要求**:
- 支持重复执行, 已安装则跳过或验证
- 镜像源切换不影响现有环境
- 关键步骤输出中文友好信息
- 记录详细日志到 logs/conda_setup.log

**安全**:
- 验证安装包 SHA256 签名
- 使用官方或可信镜像源
- 不修改系统 Python 环境

**产物**:
- Miniconda 安装: /opt/miniconda3/ 或 ~/miniconda3/
- pip 配置: ~/.pip/pip.conf
- conda 配置: ~/.condarc
- 安装日志: logs/conda_setup.log

**示例**:
```bash
# 自动安装 Miniconda 并配置清华镜像
/ops.conda --action=install --mirror=tuna --yes

# 检查当前 Python 环境
/ops.conda --action=check

# 更新 conda 和 base 环境
/ops.conda --action=update
```

**对应脚本**: scripts/python_env.sh, scripts/python_mirror_config.sh
