---
description: Initialize Project Sentinel directory structure and system snapshot for desktop Linux developers.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 完成项目初始化, 创建目录结构, 记录系统快照, 建立基础框架

**默认行为**: 幂等执行, 缺什么补什么, 不重复注入

**Usage**:
```
/ops.init [--config-only] [--force]
```

**参数**:
- `--config-only`: 仅创建配置目录结构
- `--force`: 跳过检查, 强制重新初始化

**先决条件**: 在项目根目录执行 (包含 .specify/ 和 specs/ 目录)

**步骤**:

1. **验证项目结构**:
   - 检查是否存在 .specify/ 目录
   - 验证是否存在 specs/ 目录和 spec.md
   - 确认 .claude/commands/ 目录存在

2. **创建项目目录结构**:
   ```
   mkdir -p scripts/      # 可执行脚本
   mkdir -p configs/      # 配置与备份
   mkdir -p configs/backup/  # 配置备份目录
   mkdir -p logs/         # 运行日志
   mkdir -p docs/         # 文档与速查
   ```

3. **初始化占位文件**:
   - 创建 scripts/.gitkeep
   - 创建 configs/.gitkeep
   - 创建 logs/.gitkeep
   - 创建 docs/README.md 占位符

4. **系统信息快照**:
   - 执行系统检测 (类似 /ops.detect)
   - 记录主机名、OS版本、架构到 logs/sysinfo.json
   - 检测网络连接状态和基础工具可用性

5. **验证初始化结果**:
   - 检查所有目录是否创建成功
   - 验证系统信息是否正确记录
   - 输出初始化报告

**产物**:
- 目录结构: scripts/, configs/, logs/, docs/
- 系统快照: logs/sysinfo.json
- 基础文档: docs/README.md

**质量要求**:
- 支持重复执行无副作用
- 错误时提供清晰的错误信息和解决建议
- 关键步骤输出到终端和日志

**回滚**: 如需清理初始化结果, 手动删除创建的目录和文件
