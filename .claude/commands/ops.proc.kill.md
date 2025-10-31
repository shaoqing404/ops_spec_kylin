---
description: Safely terminate processes by name or PID with confirmation and resource cleanup.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 安全地终止进程, 提供二次确认和资源清理机制

**Usage**:
```
/ops.proc.kill [--name=<process>] [--pid=<pid>] [--port=<port>] [--signal=TERM|KILL] [--force] [--dry-run]
```

**参数**:
- `--name`: 进程名称 (模糊匹配)
- `--pid`: 进程 ID (精确匹配)
- `--port`: 占用端口号 (查找并终止)
- `--signal`: 终止信号 (TERM/KILL/HUP/INT, 默认 TERM)
- `--force`: 跳过确认直接终止
- `--dry-run`: 仅显示匹配的进程, 不终止

**先决条件**:
- 一般进程: 普通用户权限
- 系统进程: 管理员权限 (sudo/root)

**步骤**:

1. **进程查找**:
   - **按名称**: `ps aux | grep <name>`
   - **按 PID**: 验证 PID 是否存在
   - **按端口**: `lsof -i :<port>` 或 `netstat -tulpn`
   - 显示匹配进程的详细信息

2. **进程信息展示**:
   ```
   找到 3 个匹配的进程:

   PID    USER     CPU%  MEM%  COMMAND
   12345  user     2.5   1.2   /usr/bin/firefox
   12346  user     0.8   0.5   firefox --new-tab
   12347  user     1.1   0.9   firefox --private-window
   ```

3. **安全确认 (非 --force 模式)**:
   - 显示进程详情和运行时间
   - 提示潜在风险 (如系统关键进程)
   - 要求用户输入 "yes" 确认
   - 30 秒超时自动取消

4. **信号发送**:
   - **TERM (默认)**: 优雅终止, 允许清理资源
   - **INT**: 中断信号 (Ctrl+C 效果)
   - **HUP**: 挂起信号, 重载配置
   - **KILL**: 强制终止, 立即结束

5. **结果验证**:
   - 验证进程是否已终止
   - 等待 3 秒后再次检查
   - 如果 TERM 失败, 提示使用 KILL

6. **日志记录**:
   - 记录终止操作到审计日志
   - 包含时间、用户、进程信息、信号类型

**输出示例**:
```json
{
  "status": "success",
  "action": "kill",
  "processes_found": 3,
  "processes_terminated": 3,
  "signal_used": "TERM",
  "details": [
    {"pid": 12345, "name": "firefox", "status": "terminated"},
    {"pid": 12346, "name": "firefox", "status": "terminated"},
    {"pid": 12347, "name": "firefox", "status": "terminated"}
  ],
  "audit_log": "logs/audit.log"
}
```

**质量要求**:
- 默认启用二次确认
- 优先使用优雅终止 (TERM)
- 清晰显示将被终止的进程
- 记录所有终止操作

**安全**:
- 禁止终止 PID 1 (init/systemd)
- 系统关键进程需要显式 --force
- 记录审计日志
- 防止误杀同名进程

**危险操作警告**:
```
⚠️  警告: 以下进程是系统关键服务:
- systemd (PID 1)
- sshd (PID 1234)
- cron (PID 5678)

终止这些进程可能导致系统不稳定或无法远程访问!
是否确认终止? [yes/NO]:
```

**示例**:
```bash
# 按名称终止进程 (安全模式)
/ops.proc.kill --name=firefox

# 按 PID 强制终止
/ops.proc.kill --pid=12345 --signal=KILL --force

# 终止占用 8080 端口的进程
/ops.proc.kill --port=8080

# 干运行查看匹配的进程
/ops.proc.kill --name=nginx --dry-run

# 优雅重启 nginx
/ops.proc.kill --name=nginx --signal=HUP
```

**常见使用场景**:
1. **释放端口**: 终止占用端口的僵尸进程
2. **结束卡死程序**: 强制终止无响应应用
3. **重启服务**: 使用 HUP 信号重载配置
4. **清理资源**: 批量终止测试进程

**对应脚本**: 需要新建 scripts/proc_manager.sh
