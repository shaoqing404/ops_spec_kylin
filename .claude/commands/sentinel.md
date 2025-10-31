---
description: Display Project Sentinel status, quick guide, and system health check.
---

**🛡️ Project Sentinel - 系统状态仪表盘**

## 功能

显示项目状态、快速命令指南和系统健康检查。

## 使用方式

```bash
/sentinel [--status|--guide|--health]
```

## 参数

- `--status` - 仅显示项目初始化状态
- `--guide` - 仅显示快速命令指南
- `--health` - 仅显示系统健康检查

不带参数时显示完整仪表盘。

---

## 执行逻辑

### 1. 项目状态检查

检查以下内容并显示状态：

```bash
# 检查关键目录
[ -d "scripts" ] && echo "✅ scripts/"
[ -d "configs" ] && echo "✅ configs/"
[ -d "logs" ] && echo "✅ logs/"
[ -d "docs" ] && echo "✅ docs/"

# 检查关键文件
[ -f "logs/sysinfo.json" ] && echo "✅ 系统信息已记录"
[ -f "AI-GUIDE.md" ] && echo "✅ AI框架指南"
[ -f "docs/constitution.md" ] && echo "✅ 项目宪法"

# 统计生成的脚本
SCRIPT_COUNT=$(ls -1 scripts/*.sh 2>/dev/null | wc -l)
echo "📦 已生成 $SCRIPT_COUNT 个运维脚本"
```

### 2. 系统健康检查（如果已初始化）

如果 `logs/sysinfo.json` 存在，读取并显示：

```bash
if [ -f "logs/sysinfo.json" ]; then
  # 读取系统信息
  DISTRO=$(jq -r '.distribution' logs/sysinfo.json 2>/dev/null || echo "未知")
  VERSION=$(jq -r '.version' logs/sysinfo.json 2>/dev/null || echo "未知")
  PKG_MGR=$(jq -r '.package_manager' logs/sysinfo.json 2>/dev/null || echo "未知")

  echo "🖥️ **系统信息**"
  echo "- 发行版: $DISTRO $VERSION"
  echo "- 包管理器: $PKG_MGR"
fi
```

### 3. 快速命令指南

显示格式化的命令速查表：

````markdown
## 🚀 快速命令指南

### 系统信息
```bash
/ops.detect              # 检测系统信息和镜像连通性
/ops.detect --format=json  # JSON格式输出
```

### 镜像源管理
```bash
/ops.mirrors --action=test              # 测试所有镜像源速度
/ops.mirrors --action=switch --profile=tuna  # 切换到TUNA镜像
/ops.mirrors --action=restore           # 回滚到备份配置
```

### 开发环境
```bash
/ops.conda --action=install --yes       # 安装Miniconda
/ops.toolchain --lang=both --verify     # 安装C/C++工具链
```

### 监控与安全
```bash
/ops.monitor --install-all              # 安装监控工具
/ops.sec.clamav --action=scan --quick   # 快速病毒扫描
/ops.proc.kill --port=8080              # 终止占用端口的进程
```

### 文档生成
```bash
/ops.docs.sync                          # 同步生成运维手册
```
````

### 4. 下一步建议

根据项目状态提供个性化建议：

**如果未初始化：**
```
💡 **建议下一步：**
1. 运行 `/ops.init` 初始化项目
2. 运行 `/ops.detect` 检测系统
3. 浏览文档 `docs/user-guide.html`
```

**如果已初始化但没有脚本：**
```
💡 **建议下一步：**
1. 运行 `/ops.detect` 了解系统状态
2. 根据需求选择命令开始配置
3. 或用自然语言告诉我需求，我帮你生成脚本
```

**如果已有脚本：**
```
💡 **项目运行良好！**
- 查看生成的脚本：`ls -lh scripts/`
- 查看运维手册：`docs/ops-cookbook.md`
- 或继续用自然语言告诉我需求
```

---

## 输出示例

````
╔═══════════════════════════════════════════════════════════╗
║         🛡️ Project Sentinel - 系统状态仪表盘              ║
╚═══════════════════════════════════════════════════════════╝

📊 项目状态
✅ scripts/
✅ configs/
✅ logs/
✅ docs/
✅ 系统信息已记录
✅ AI框架指南
✅ 项目宪法
📦 已生成 12 个运维脚本

🖥️ 系统信息
- 发行版: deepin 23
- 包管理器: apt

🚀 快速命令指南
（完整命令列表见上文）

💡 项目运行良好！
- 查看生成的脚本：ls -lh scripts/
- 查看运维手册：docs/ops-cookbook.md
- 或继续用自然语言告诉我需求

📚 更多资源
- 用户指南: docs/user-guide.html
- AI指南: AI-GUIDE.md
- 完整文档: https://shaoqing404.github.io/ops_spec_kylin/

╚═══════════════════════════════════════════════════════════╝
````

## 实现提示

使用 Bash + jq 实现状态检查，输出使用 Unicode 框线字符和 emoji 美化终端显示。

确保命令执行快速（<1秒），避免阻塞用户操作。
