---
description: Install, update, and run ClamAV antivirus scanner with automated virus database updates.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 安装和配置 ClamAV 病毒扫描工具, 提供系统安全防护能力

**Usage**:
```
/ops.sec.clamav [--action=install|update|scan] [--path=<dir>] [--quick] [--quarantine] [--dry-run]
```

**参数**:
- `--action`: 操作类型 (install/update/scan, 默认 install)
- `--path`: 扫描路径 (默认 /home)
- `--quick`: 快速扫描 (仅扫描常见位置)
- `--quarantine`: 隔离感染文件 (默认仅报告)
- `--dry-run`: 干运行, 不实际执行

**先决条件**: 管理员权限 (sudo/root)

**步骤**:

1. **ClamAV 安装 (--action=install)**:
   - 检查是否已安装 ClamAV
   - 安装 clamav 和 clamav-daemon
   - 配置 freshclam (病毒库更新器)
   - 启动 freshclam 服务

2. **病毒库更新 (--action=update)**:
   - 停止 freshclam 守护进程
   - 手动执行病毒库更新
   - 验证更新成功
   - 重启 freshclam 服务
   - 显示病毒库版本信息

3. **病毒扫描 (--action=scan)**:
   - 选择扫描模式 (quick/full)
   - **快速扫描路径**:
     - /home/*/Downloads
     - /tmp
     - /var/tmp
   - **完整扫描路径**: 用户指定的 --path
   - 生成扫描报告
   - 记录发现的威胁

4. **隔离处理 (--quarantine)**:
   - 创建隔离目录 /var/quarantine
   - 移动感染文件到隔离区
   - 记录隔离操作日志
   - 生成恢复脚本

5. **定期任务配置**:
   - 配置 cron 自动更新病毒库 (每日)
   - 配置定期扫描任务 (每周)

**输出示例**:
```json
{
  "status": "success",
  "action": "scan",
  "scan_summary": {
    "scanned_files": 15234,
    "infected_files": 0,
    "suspicious_files": 2,
    "scan_time_seconds": 180
  },
  "virus_db_version": "27123",
  "virus_db_updated": "2025-10-31",
  "scan_report": "logs/clamav/scan-20251031.log"
}
```

**质量要求**:
- 支持重复执行, 已安装则跳过
- 病毒库更新失败不影响扫描
- 扫描进度实时显示
- 记录详细日志和报告

**安全**:
- 默认仅报告不删除
- 隔离操作需要显式 --quarantine
- 隔离文件保留恢复能力
- 使用官方病毒库源

**产物**:
- ClamAV 安装: /usr/bin/clamscan, /usr/bin/freshclam
- 配置文件: /etc/clamav/freshclam.conf
- 病毒库: /var/lib/clamav/
- 扫描报告: logs/clamav/scan-*.log
- 隔离目录: /var/quarantine/ (如果启用)
- 使用文档: docs/clamav-notes.md

**示例**:
```bash
# 安装 ClamAV 并更新病毒库
/ops.sec.clamav --action=install
/ops.sec.clamav --action=update

# 快速扫描常见危险位置
/ops.sec.clamav --action=scan --quick

# 扫描指定目录并隔离威胁
/ops.sec.clamav --action=scan --path=/home/user/Downloads --quarantine

# 查看扫描历史
cat logs/clamav/scan-*.log
```

**常见使用场景**:
1. **系统初始化**: 安装并首次更新病毒库
2. **定期维护**: 每周执行快速扫描
3. **可疑文件检查**: 扫描下载目录
4. **全盘扫描**: 月度深度扫描

**对应脚本**: scripts/clamav_setup.sh
