---
description: Test, switch, and restore software mirror sources for Linux distributions with backup and safety guarantees.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 安全地测试/切换/回滚软件源, 提供国内高速镜像, 确保操作可逆

**Usage**:
```
/ops.mirrors --action=test|switch|restore [--distro=auto] [--profile=ustc|tuna|official] [--dry-run]
```

**参数**:
- `--action`: 操作类型 (test/switch/restore)
- `--distro`: 指定发行版 (auto 自动检测)
- `--profile`: 镜像配置 (ustc/tuna/offical)
- `--dry-run`: 干运行, 不实际执行

**先决条件**: 管理员权限 (sudo/root)

**安全原则**: 改源前必须备份, 未通过测试不得切换, 失败自动回滚

**步骤**:

1. **安全检查**:
   - 验证管理员权限
   - 备份当前源配置到 configs/backup/<timestamp>/
   - 检查磁盘空间是否足够

2. **镜像测试 (--action=test)**:
   - 测试 TUNA 镜像连通性 (3秒超时)
   - 测试 USTC 镜像连通性
   - 验证 GPG 签名可用性
   - 生成镜像健康报告 logs/mirror_probe.log

3. **源切换 (--action=switch)**:
   - 根据发行版生成对应源配置
   - deepin/UOS: 生成 sources.list
   - Kylin/RPM系: 生成 repo.d 配置
   - 应用新配置并执行 apt update/dnf check-update

4. **源恢复 (--action=restore)**:
   - 列出可用备份
   - 恢复指定备份配置
   - 重新加载包索引
   - 验证恢复结果

5. **验证与报告**:
   - 验证包索引更新成功
   - 测试基本软件安装
   - 生成操作报告到 logs/mirror_*.log

**产物**:
- 镜像探测: logs/mirror_probe.log
- 源配置脚本: scripts/switch_mirrors.sh
- 源恢复脚本: scripts/restore_sources.sh
- 备份配置: configs/backup/<timestamp>/

**质量要求**:
- 支持重复执行, 已是目标源则跳过
- 失败时自动回滚到备份
- 关键步骤输出中文提示
- 记录详细操作日志

**安全规则**:
- 未验证镜像可用性前不得替换源
- 内网/离线环境提供降级方案
- 备份不依赖网络连接

**示例**:
```bash
# 测试镜像可用性
/ops.mirrors --action=test

# 切换到TUNA镜像
/ops.mirrors --action=switch --profile=tuna

# 回滚到备份
/ops.mirrors --action=restore
```
