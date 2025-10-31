---
description: Install and configure system monitoring tools (htop, iotop, nethogs) with usage quick reference.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 安装常用系统监控工具, 提供性能监控和资源管理能力

**Usage**:
```
/ops.monitor [--tools=htop,iotop,nethogs] [--install-all] [--generate-guide] [--dry-run]
```

**参数**:
- `--tools`: 指定工具列表 (htop/iotop/nethogs/sysstat, 逗号分隔)
- `--install-all`: 安装所有监控工具
- `--generate-guide`: 生成使用速查手册
- `--dry-run`: 干运行, 不实际安装

**先决条件**: 管理员权限 (sudo/root)

**支持的监控工具**:

| 工具 | 功能 | 使用场景 |
|------|------|---------|
| **htop** | 交互式进程查看器 | 实时监控 CPU/内存使用 |
| **iotop** | I/O 监控工具 | 查看磁盘读写占用 |
| **nethogs** | 网络流量监控 | 按进程显示网络带宽 |
| **sysstat** | 系统性能统计 (sar/iostat/mpstat) | 历史性能数据收集 |
| **glances** | 全面系统监控 | 一屏查看所有资源 |

**步骤**:

1. **工具检测**:
   - 检查已安装的监控工具
   - 识别包管理器
   - 验证工具可用性

2. **批量安装**:
   - 根据 --tools 参数或 --install-all 安装
   - 自动适配包名 (Debian/RHEL/SUSE)
   - 验证安装成功

3. **配置优化**:
   - 配置 htop 显示模式
   - 设置 iotop 权限
   - 配置 sysstat 数据收集 (cron)

4. **生成速查手册 (--generate-guide)**:
   - 创建 docs/monitoring-cheatsheet.md
   - 包含每个工具的常用命令
   - 提供实际使用场景示例

5. **功能验证**:
   - 测试每个工具能否正常运行
   - 生成验证报告

**输出示例**:
```json
{
  "status": "success",
  "installed_tools": [
    {"name": "htop", "version": "3.2.1", "status": "verified"},
    {"name": "iotop", "version": "0.6", "status": "verified"},
    {"name": "nethogs", "version": "0.8.6", "status": "verified"}
  ],
  "guide_generated": "docs/monitoring-cheatsheet.md",
  "total_installed": 3
}
```

**质量要求**:
- 支持重复执行, 已安装则跳过
- 自动适配不同发行版的包名
- 生成中文友好的使用手册
- 记录详细日志

**安全**:
- 仅安装官方源中的工具
- iotop 需要 root 权限运行
- nethogs 需要特定权限访问网络

**产物**:
- 监控工具: /usr/bin/htop, /usr/bin/iotop, /usr/bin/nethogs
- 速查手册: docs/monitoring-cheatsheet.md
- 配置文件: configs/tools/monitoring.json
- 安装日志: logs/monitoring_install.log

**速查示例** (生成到 docs/monitoring-cheatsheet.md):
```markdown
# 系统监控工具速查

## htop - 进程监控
- 启动: `htop`
- F5: 树状视图
- F6: 排序方式
- F9: 杀死进程

## iotop - I/O 监控
- 启动: `sudo iotop`
- -o: 仅显示有 I/O 的进程
- -P: 显示进程而非线程

## nethogs - 网络监控
- 启动: `sudo nethogs`
- m: 切换单位 (KB/MB/GB)
- r: 刷新速率
```

**示例**:
```bash
# 安装所有监控工具
/ops.monitor --install-all --generate-guide

# 仅安装 htop 和 iotop
/ops.monitor --tools=htop,iotop

# 生成使用手册
/ops.monitor --generate-guide
```

**对应脚本**: scripts/monitoring.sh, scripts/tool_validation.sh
