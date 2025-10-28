---
description: Detect Linux distribution, version, package manager, and mirror availability for Project Sentinel.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 识别系统特征, 测试镜像可用性, 为后续操作提供基础信息

**Usage**:
```
/ops.detect [--format=json|text] [--timeout=3] [--no-test]
```

**参数**:
- `--format`: 输出格式 (json/text, 默认 json)
- `--timeout`: 镜像测试超时时间 (秒, 默认 3)
- `--no-test`: 跳过镜像连通性测试

**先决条件**: 管理员权限 (sudo/root) 用于系统检测

**步骤**:

1. **系统信息检测**:
   - 读取 /etc/os-release 文件
   - 识别操作系统类型 (deepin/UOS/Kylin/NeoKylin/Ubuntu/RHEL等)
   - 提取版本号和代号
   - 检测系统架构 (x86_64/arm64)

2. **包管理器识别**:
   - 检测 apt (Debian系)
   - 检测 dnf/yum (RPM系)
   - 检测 zypper (SUSE系)
   - 检测 ll-cli (某些国产系统)

3. **硬件与环境检测**:
   - 获取CPU信息 (型号, 核心数)
   - 检测内存大小
   - 检查磁盘空间
   - 验证网络连接状态

4. **镜像源连通性测试** (可选):
   - 测试 TUNA 镜像可达性
   - 测试 USTC 镜像可达性
   - 记录响应时间和成功率

5. **生成检测报告**:
   - 按指定格式输出系统信息
   - 更新 docs/distro-matrix.md 兼容性表格
   - 保存详细信息到 logs/detect.json

**输出**:
```json
{
  "os": {
    "type": "deepin",
    "version": "23",
    "codename": "beech",
    "architecture": "x86_64"
  },
  "packageManager": "apt",
  "hardware": {
    "cpu": "Intel i7-12700",
    "cores": 12,
    "memoryGB": 16,
    "diskGB": {
      "total": 512,
      "available": 300
    }
  },
  "mirrors": {
    "tuna": {"reachable": true, "responseMs": 150},
    "ustc": {"reachable": true, "responseMs": 200}
  }
}
```

**质量要求**:
- 优先使用 /etc/os-release 标准
- 回退使用 lsb_release/uname
- 镜像测试超时 3 秒自动降级
- 关键步骤输出中文友好信息

**安全**:
- 仅读取信息, 不修改系统配置
- 网络测试不暴露敏感信息

**产物**:
- 系统信息: logs/detect.json
- 兼容性表: docs/distro-matrix.md
