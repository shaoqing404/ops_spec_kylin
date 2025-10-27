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

## Core Principles

### I. 幂等性 (Idempotency)
所有修改系统状态的操作必须是幂等的。脚本必须支持重复执行，且在失败时提供回滚能力。不修改系统关键配置的操作，在执行时需显式使用 `--force` 标志。

### II. 跨发行版兼容性 (Cross-Distro Compatibility)
架构设计必须优先支持国产发行版（Deepin/UOS/Kylin/NeoKylin）和主流国际发行版（Debian/Ubuntu/RHEL/CentOS/Alma/Rocky）。优先采用 POSIX 兼容命令和 `/etc/os-release` 标准来准确识别系统信息。发行版特有逻辑必须隔离在独立模块中，并始终提供清晰的回退机制。

### III. 安全与信任 (Security and Trust)
必须遵守最小权限原则。默认启用 GPG 验证以确保软件包的完整性。严禁静默安装来自不可信仓库的软件包。必须集成 ClamAV 示例，实现开箱即用的恶意软件扫描与安全加固。

### IV. 离线优先与回退 (Offline & Mirror First)
针对中国大陆环境，工具必须提供可用的镜像源/离线包路径和降级策略。在替换系统软件源（例如修改 sources.list 或 sources.list.d 目录）之前，必须进行备份。风险规则约束：禁止在未确认镜像可用性和 GPG 签名的情况下替换系统源。对内网/离线环境必须提供降级策略（本地镜像列表与手动安装步骤）。

### V. 可观察性与日志记录 (Observability & Logging)
每个安装或变更脚本在执行时必须输出结构化的日志到 `./logs` 目录。关键步骤必须通过 `echo` 命令明确输出执行信息。

## Architecture & Quality Gates

模块化设计：核心逻辑必须与平台特定实现分离，并定义插件接口，特别是针对软件包管理（需抽象处理 `apt` 和 `ll-cli`）和安全扫描。代码库必须包含 `scripts/`（可执行脚本）、`playbooks/`（可选的 Ansible 或 taskfile）、`docs/`（文档和速查表）和 `logs/`（运行日志）目录。

质量门禁：所有代码必须通过以下基础检查：Shell 脚本必须通过 `shellcheck` 检查。关键函数必须包含注释和错误码处理。Python 脚本（如果存在）必须通过 `ruff` 和 `pytest` 的基本检查。文档即输出：每个命令/脚本必须自动生成一个 README 片段（包含用途、参数和兼容性说明），并最终汇总到 `docs/ops-cookbook.md` 文件中。

## Development Workflow

MVP Features：1. 系统探测器 (System Inspector): 准确识别操作系统、版本、内核、CPU 架构（依赖于 `/etc/os-release`）。2. 统一包管理器 (Unified Package Manager): 能够抽象地安装、移除、更新和搜索软件包，并自动分派给系统对应的包管理器（例如 `apt` 或玲珑 `ll-cli`）。3. 安全扫描器 (Security Scanner): 自动化 ClamAV 的安装、病毒库更新 (`freshclam`) 和定期扫描 (`clamscan`)。4. 工具链安装 (Toolchain Installer): 自动化安装常见的开发工具链（如 `build-essential`、`Development Tools`、Miniconda）。

## Governance

本宪法构成项目的根本大法，所有开发实践和决策必须符合宪法原则。任何对宪法的修改必须以书面形式说明变更理由、影响范围和技术迁移计划。所有PR和代码审查必须验证宪法合规性。复杂性必须得到充分论证和验证。开发团队应参考 `docs/quickstart.md` 获取运行时开发指导。

**Version**: 1.0.0 | **Ratified**: TODO(RATIFICATION_DATE): Missing original adoption date | **Last Amended**: 2025-12-19
