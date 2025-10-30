<!--
## Sync Impact Report

**Version Change**: v0.0.0 → v1.0.0

**Modified Principles**: 无 (新创建的宪法)

**Added Sections**:
- I. 幂等性 (Idempotency)
- II. 跨发行版兼容性 (Cross-Distro Compatibility)
- III. 安全与信任 (Security and Trust)
- IV. 离线优先与回退 (Offline & Mirror First)
- V. 可观察性与日志记录 (Observability & Logging)
- Architecture & Quality Gates
- Development Workflow
- Governance

**Removed Sections**: 无

**Templates Requiring Updates**:
- ✅ .specify/templates/plan-template.md: Constitution Check section需要根据新宪法原则更新
- ⚠ .specify/templates/spec-template.md: 已兼容，无需更新
- ⚠ .specify/templates/tasks-template.md: 已兼容，无需更新

**Follow-up TODOs**:
- TODO(RATIFICATION_DATE): 需要提供原始采纳日期
-->

# Project Sentinel Constitution

> **⚠️ 宪法性质说明**
>
> 本宪法是**AI代理行为约束文档**，用于指导Claude Code等AI编程代理生成安全、可靠的运维代码。
>
> **适用范围**: AI生成的所有代码（Bash脚本、C/Python小工具、配置文件）都必须遵守本宪法原则。
>
> **执行机制**: AI在生成代码前必须检查宪法合规性，违反原则的代码不得生成。

---

## Core Principles

### I. 幂等性 (Idempotency)

**原则**: AI生成的所有修改系统状态的操作必须是幂等的。

**要求**:
- 生成的脚本必须支持重复执行，多次运行产生相同结果
- 失败时提供回滚能力（自动备份原始状态）
- 不修改系统关键配置的操作，需显式使用 `--force` 标志
- AI应检测已完成的步骤，避免重复执行（如检测软件是否已安装）

**示例**: 用户说"切换到TUNA镜像" → AI生成的脚本应先检查是否已是TUNA，若是则跳过；若不是则备份后切换。

### II. 跨发行版兼容性 (Cross-Distro Compatibility)

**原则**: AI生成的代码必须优先支持国产发行版（Deepin/UOS/Kylin/NeoKylin）和主流国际发行版（Debian/Ubuntu/RHEL/CentOS/Alma/Rocky）。

**要求**:
- 优先采用 POSIX 兼容命令和 `/etc/os-release` 标准来识别系统
- 发行版特有逻辑必须隔离在独立模块中（如apt vs dnf vs zypper）
- 始终提供清晰的回退机制和错误提示
- AI应根据检测到的发行版自动选择合适的包管理器

**示例**: 用户说"安装gcc" → AI检测系统 → Deepin用apt，Kylin可能用dnf，自动适配。

### III. 安全与信任 (Security and Trust)

**原则**: AI生成的代码必须遵守最小权限原则和安全最佳实践。

**要求**:
- 默认启用 GPG 验证以确保软件包的完整性
- 严禁静默安装来自不可信仓库的软件包
- 危险操作（删除文件、kill进程、修改系统配置）必须二次确认
- 必须集成 ClamAV 示例，实现开箱即用的恶意软件扫描
- AI不得生成包含硬编码密码、密钥的代码

**示例**: 用户说"删除/var/log所有日志" → AI列出文件清单 → 等待用户输入"yes"确认 → 执行并记录日志。

### IV. 离线优先与回退 (Offline & Mirror First)

**原则**: 针对中国大陆环境，AI生成的工具必须提供可用的镜像源/离线包路径和降级策略。

**要求**:
- 在替换系统软件源（如sources.list）之前，必须先备份
- 禁止在未确认镜像可用性和 GPG 签名的情况下替换系统源
- 对内网/离线环境必须提供降级策略（本地镜像列表与手动安装步骤）
- AI应测试镜像可用性（超时3秒），失败则自动降级到备选镜像

**风险规则**: 源切换失败必须能一键回滚到原始状态。

### V. 可观察性与日志记录 (Observability & Logging)

**原则**: AI生成的每个安装或变更脚本在执行时必须输出结构化的日志。

**要求**:
- 日志写入 `./logs` 目录，按时间戳命名（如`init_2025-10-27.log`）
- 关键步骤必须通过 `echo` 命令明确输出执行信息（中文友好）
- 错误信息必须包含：错误原因、影响范围、建议解决方案
- AI生成的脚本应包含 `set -Eeuo pipefail` 和错误处理trap

**示例**: 脚本失败时输出"❌ 镜像源切换失败：TUNA连接超时。建议：1) 检查网络 2) 尝试USTC镜像 3) 运行/ops.mirrors --restore回滚"

---

## Architecture & Quality Gates

### 框架层 vs 产物层

**框架层**（本项目核心，人工维护）:
- `.specify/templates/` - Markdown模板
- `.claude/commands/` - 斜杠命令定义
- `constitution.md` - 本宪法文件
- `AI-GUIDE.md` - AI阅读的指导文档
- `spec.md`, `plan.md`, `tasks.md` - 引导AI的规格文档

**产物层**（AI实时生成，临时代码）:
- `scripts/` - 可执行Bash脚本
- `configs/` - 配置文件和备份
- `docs/ops-cookbook.md` - 自动生成的运维手册
- `logs/` - 运行日志
- C/Python小工具（按需生成）

### 模块化设计

AI生成的代码必须遵循模块化原则：
- 核心逻辑与平台特定实现分离
- 定义清晰的插件接口（特别是包管理器抽象：apt/dnf/zypper/ll-cli）
- 安全扫描功能独立模块化

### 质量门禁

AI生成的所有代码必须通过以下检查：

1. **Shell脚本**:
   - 必须通过 `shellcheck` 静态分析
   - 包含shebang: `#!/usr/bin/env bash`
   - 包含错误处理: `set -Eeuo pipefail`
   - 关键函数必须有注释和错误码

2. **Python脚本** (如果生成):
   - 通过 `ruff` 格式检查
   - 通过 `pytest` 基本测试
   - 包含类型提示（Python 3.7+）

3. **文档即输出**:
   - 每个命令/脚本必须自动生成README片段
   - 包含：用途、参数、示例、兼容性说明
   - 汇总到 `docs/ops-cookbook.md`

---

## Development Workflow (AI驱动)

### MVP Features（AI必须支持的核心功能）

AI代理必须能够根据用户自然语言指令，生成以下功能的代码：

1. **系统探测器** (System Inspector):
   - 准确识别操作系统、版本、内核、CPU架构
   - 依赖 `/etc/os-release` 标准，回退 `lsb_release`/`uname`
   - 用户指令示例: "检测我的系统"、"/ops.detect"

2. **统一包管理器** (Unified Package Manager):
   - 抽象安装、移除、更新、搜索软件包
   - 自动分派给系统对应的包管理器（apt/dnf/zypper/ll-cli）
   - 用户指令示例: "安装nginx"、"搜索docker"

3. **安全扫描器** (Security Scanner):
   - 自动化 ClamAV 安装、病毒库更新(`freshclam`)、定期扫描(`clamscan`)
   - 用户指令示例: "安装杀毒软件"、"扫描/home目录"

4. **工具链安装** (Toolchain Installer):
   - 自动化安装开发工具链（build-essential、Development Tools、Miniconda）
   - 用户指令示例: "配置Python环境"、"安装C++工具链"

5. **即时运维命令** (Ad-hoc Operations):
   - 理解自然语言，生成对应bash命令
   - 用户指令示例: "修改时区为上海"、"查看CPU信息"、"杀掉占用8080端口的进程"

6. **定制工具生成** (Custom Tool Generation):
   - 按需生成C/Python小工具
   - 用户指令示例: "写个C程序监控CPU温度"、"生成Python脚本批量重命名文件"

### AI工作流程

```
用户指令 → AI读取宪法 → 读取tasks.md → 生成代码 → 检查合规性 → 执行 → 记录日志
```

**关键检查点**:
1. 生成前：检查宪法合规性（安全性、幂等性）
2. 生成中：选择合适的技术栈（Bash/C/Python）
3. 生成后：自动shellcheck/ruff检查
4. 执行前：危险操作需用户确认
5. 执行后：验证结果，生成文档

---

## Governance

### 宪法权威

本宪法构成Project Sentinel框架的**根本大法**，具有最高优先级：

1. **AI代理约束**: 所有AI生成的代码和决策必须符合宪法原则
2. **不可妥协**: 宪法原则不可因用户要求而违反（除非用户明确切换到专家模式）
3. **修改程序**: 任何对宪法的修改必须：
   - 书面说明变更理由、影响范围
   - 提供技术迁移计划
   - 更新所有相关模板和文档

### 合规性验证

**AI自检机制**:
- 生成代码前，AI必须自问："这段代码是否违反宪法任一原则？"
- 如违反，必须拒绝生成或调整方案

**人工审查**（框架开发者）:
- 所有PR必须验证宪法合规性
- 代码审查清单包含宪法检查项
- 复杂性必须得到充分论证

### 用户权限层级

1. **安全模式**（默认）:
   - 限制为开发环境配置和基础用户操作
   - 宪法原则完全强制执行
   - 危险操作需二次确认

2. **专家模式**（需解锁）:
   - 允许系统级配置和高级操作
   - 宪法原则可选择性放宽（如跳过GPG验证）
   - AI必须在每个危险操作前警告风险

### 参考文档

- 框架开发者：参考 `AI-GUIDE.md` 了解完整工作流
- 最终用户：参考 `docs/quickstart.md` 获取使用指导（AI生成）
- AI代理：优先读取本宪法 + `spec.md` + `tasks.md`

---

**Version**: 1.1.0 | **Ratified**: 2025-10-27 | **Last Amended**: 2025-10-27

**Changelog**:
- v1.1.0 (2025-10-27): 调整为AI框架约束文档，明确框架层/产物层区分，添加AI工作流程
- v1.0.0 (2025-10-27): 初始版本
