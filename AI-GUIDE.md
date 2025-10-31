# Project Sentinel — AI Agent Guide (AI代理指南)

> **🎯 本文档面向AI代理（如Claude Code、Gemini CLI、Cursor）阅读**
>
> **项目性质**: Project Sentinel (哨兵) 是一个**AI编程框架**，类似spec-kit但专注于Linux系统运维领域。
>
> **核心理念**:
> - 用户通过自然语言与AI对话，无需编程知识
> - AI读取本框架，实时生成并执行安全、幂等的运维代码
> - 框架提供约束和指导，确保AI行为符合安全原则
>
> **目标用户**: 国产Linux桌面用户（deepin/UOS/Kylin/NeoKylin），包括编程小白
>
> **使用场景**: 系统初始化、软件安装、配置管理、即时运维命令、定制工具生成（C/Python）

---

## 项目架构说明

### 层次关系

```
┌──────────────────────────────────────────┐
│ 最终用户（可能是编程小白）                │
│ 用自然语言下达运维指令                    │
└──────────────────────────────────────────┘
           ↓ 交互
┌──────────────────────────────────────────┐
│ AI编程代理工具                            │
│ Claude Code / Gemini CLI / Cursor       │
│ + 大模型（Claude/Gemini/GPT）             │
└──────────────────────────────────────────┘
           ↓ 读取并遵循
┌──────────────────────────────────────────┐
│ **Project Sentinel Framework**          │← **这就是本项目**
│ 类似spec-kit的AI引导框架，面向运维        │
│                                          │
│ 框架组成：                                │
│ - .specify/templates/ (模板)            │
│ - .claude/commands/ops.*.md (斜杠命令)   │
│ - constitution.md (AI行为约束)           │
│ - AI-GUIDE.md (本文件，AI阅读)           │
│ - spec.md, plan.md, tasks.md (引导文档) │
│                                          │
│ 核心职责：指导AI安全、幂等地生成运维代码   │
└──────────────────────────────────────────┘
           ↓ AI按框架实时生成
┌──────────────────────────────────────────┐
│ 运维代码和工具（AI生成的产物）            │
│ - scripts/*.sh (Bash脚本)               │
│ - configs/ (配置文件)                    │
│ - logs/ (执行日志)                       │
│ - C/Python小工具 (按需生成)              │
└──────────────────────────────────────────┘
           ↓ 执行于
┌──────────────────────────────────────────┐
│ 用户的Linux系统                           │
└──────────────────────────────────────────┘
```

### 关键区分

| 概念 | 说明 | 归属 |
|------|------|------|
| **Claude Code** | AI编程工具（开发环境） | 外部工具，用户安装 |
| **spec-kit** | 开发方法论（类似敏捷） | 外部框架，我们参考 |
| **Project Sentinel** | AI运维框架（本项目） | **我们开发的核心** |
| **scripts/*.sh** | Bash脚本 | AI生成的产物（临时） |
| **小白用户** | 最终使用者 | 通过对话使用框架 |

---

## 目录
- [项目架构说明](#项目架构说明)
- [目标与范围](#目标与范围)
- [使用前提](#使用前提)
- [工作流总览](#工作流总览)
- [speckit核心指令](#speckit核心指令项目内指导)
- [项目自定义指令 (/ops.*)](#项目自定义指令ops)
- [目录结构与产物规范](#目录结构与产物规范)
- [质量门槛与安全基线](#质量门槛与安全基线)
- [任务映射与建议迭代顺序](#任务映射与建议迭代顺序)

---

## 目标与范围

- **桌面优先**: 服务国产发行版上的用户（deepin / UOS / Kylin / NeoKylin），兼顾 Debian/Ubuntu 与 RHEL/Alma/Rocky等主流发行版
- **服务器兼顾**: 脚本与计划需可在最小调整下用于服务器场景
- **离线/镜像优先**: 提供中国大陆可用镜像与离线降级策略；改源前必须备份
- **幂等 & 可回滚**: 所有命令支持重复执行与恢复原状
- **文档即产物**: 每个脚本/指令应自动更新文档
- **AI驱动**: 用户通过自然语言或斜杠命令触发，AI实时生成并执行代码

**扩展能力**: 用户可以说"帮我写个C程序监控CPU" → AI按安全原则生成代码，这就是为什么需要支持C/Python扩展。

> 本文**不详细讨论** `specify` CLI 的安装与参数；如需，请见文末附录。

---

## 使用前提
- 在 **项目根目录** 启动 Claude Code（或其他支持 speckit 的代理）。
- **自动加载**：`.claude/prompt.md` 会在启动时自动加载，识别项目并问候用户。
- 直接使用下文列出的 **/speckit.*** 与 **/ops.*** 指令即可工作。

## 启动流程

### 第一次使用
1. 用户启动 Claude Code
2. 自动读取 `.claude/prompt.md`，识别这是 Project Sentinel
3. AI 检测到未初始化，主动引导用户运行 `/ops.init`
4. 初始化完成后显示精美的欢迎信息

### 第二次及以后
1. 用户启动 Claude Code
2. 自动读取 `.claude/prompt.md`，识别项目已初始化
3. AI 简短问候："Project Sentinel 已就绪"
4. 用户可运行 `/sentinel` 查看状态或直接使用命令

---

## 3. 工作流总览
1) **/speckit.constitution** — 定义项目原则、质量与安全门槛。
2) **/speckit.specify** — 纯需求/边界，不写实现细节。
3) **/speckit.plan** — 技术路线与适配矩阵（发行版、镜像、工具链）。
4) **/speckit.tasks** — 任务拆解 + 验收标准 + 产物路径。
5) **/speckit.implement** — 自动落地脚本与文档（优先调用 /ops.*）。

建议初次执行顺序：
- `/ops.init` → `/ops.detect` → `/ops.mirrors --action=test` → `/speckit.*` 全流程 → `/ops.*` 产物化 → `/ops.docs.sync` 汇总文档。

---

## 4. speckit 核心指令（项目内指导）
> 说明：以下为**输入模板**与**验收标准**，指导代理生成一致的产物。

### /speckit.constitution
**目标**：声明 Project Sentinel 的通用原则、质量门槛与安全基线。

**输入模板**：
```
Project: Project Sentinel (Desktop-first, Server-ready)

Principles:
- User Profile: 桌面开发者优先，兼顾服务器。
- Distro Coverage: deepin/UOS/Kylin/NeoKylin + Debian/Ubuntu + RHEL/Alma/Rocky。
- Offline & Mirror First: 改源前备份；提供大陆镜像/离线包；失败可回滚。
- Idempotency: 脚本可重复执行，失败可恢复；危险操作需显式 --force。
- Observability: 关键步骤输出，日志落 ./logs。
- Security: 最小权限；GPG 验证；不可信源拒绝；ClamAV 示例可用。
- Quality Gate: shellcheck/ruff/pytest 基线；函数注释与错误码。
- Docs-as-Output: 每个命令/脚本生成 README 片段并汇总 docs/ops-cookbook.md。

Output Conventions:
- scripts/  可执行脚本
- configs/  配置与备份
- docs/     文档与速查
- logs/     运行日志

Risk Rules:
- 未验证签名与可达前不得替换源；内网/离线需降级方案。
```

**验收标准**：
- 生成或更新 `docs/constitution.md`；被其他步骤引用。

---

### /speckit.specify
**目标**：只描述“要完成什么”，不涉及“怎么做”。

**输入模板**：
```
目标用户：国产发行版桌面开发者（deepin/UOS/Kylin/NeoKylin）
核心能力：
- 识别发行版/包管理器
- 备份并安全切换软件源（含 USTC/TUNA/官方）
- 安装 Miniconda/Python 并配置国内镜像
- 安装 C/C++ 工具链（apt/dnf/zypper 自动适配）
- 常用监控与安全：top/htop/kill；ClamAV 安装/更新/扫描
非目标：内核编译、系统深度定制
验收：按 constitution 的 Output Conventions 与 Quality Gate
```

**验收标准**：
- 输出 `docs/specify.md`，清晰、无实现细节，能被后续 plan/tasks 引用。

---

### /speckit.plan
**目标**：落技术路线与适配矩阵，定义关键脚本与校验点。

**输入模板**：
```
技术栈：Shell + 可选 Python；日志写 ./logs
关键设计：
- 发行版探测：优先 /etc/os-release；回退 lsb_release/uname
- 源切换：生成 sources.list 或 repo.d 文件；先备份到 configs/backup/<ts>
- Miniconda：官方/镜像直链；安装后写 ~/.bashrc；验证 `conda -V`
- 工具链：Deb 系 build-essential；RPM 系 dnf groupinstall "Development Tools"
- 安全：ClamAV 包管理器安装；启用 freshclam；示例扫描脚本
兼容性：deepin/UOS（APT），Kylin/NeoKylin（APT 或 RPM 变体）
验收：
- `./scripts/bootstrap.sh --dry-run` 通过；二次执行无副作用
- shellcheck 通过；docs/ops-cookbook.md 自动更新
```

**验收标准**：
- 生成 `docs/plan.md` 与初始脚本清单草案。

---

### /speckit.tasks
**目标**：把计划拆成可执行任务，明确产物与验收。

**输入模板**：
```
T1 发行版检测（scripts/distro_detect.sh）
T2 源备份与切换（scripts/switch_mirrors.sh, scripts/restore_sources.sh*）
T3 Miniconda 安装与镜像（scripts/setup_conda.sh; configs/pip.conf; configs/condarc）
T4 C/C++ 工具链（scripts/toolchain_install.sh）
T5 监控与安全（scripts/monitoring.sh; scripts/clamav_setup.sh）
T6 文档聚合（docs/ops-cookbook.md; /ops.docs.sync 生成）
T7 CI/本地校验（scripts/ci_check.sh: shellcheck & dry-run）
T8 镜像健康探测（scripts/mirror_probe.sh; logs/mirror_probe.log）
```

**验收标准**：
- 生成 `docs/tasks.md`（含每个任务的验收 checklist 与失败回滚）。

---

### /speckit.implement
**目标**：依据 tasks 自动生成/更新脚本与文档；优先调用 /ops.*。

**输入模板**：
```
实现要求：
- 写入 scripts/* 可执行脚本（含 shebang、set -Eeuo pipefail、日志）
- 产生 docs/* 片段并触发 /ops.docs.sync
- 所有危险操作须 dry-run 分支；默认非破坏性
- 变更源必须先备份，并提供 restore 脚本
```

**验收标准**：
- 首次实现后，`./scripts/bootstrap.sh --dry-run` 通过；重复运行幂等。

---

## 5. 项目自定义指令（/ops.*）
> 下列为本项目"操作接口"。Claude Code 通过这些指令产出脚本与文档。

### /sentinel (新增)
```
/sentinel [--status|--guide|--health]
目标：显示项目状态仪表盘、快速命令指南和系统健康检查。
产物：格式化的终端输出，包含项目状态、系统信息、命令速查等。
使用场景：第二次启动时快速了解项目状态，或随时查看可用命令。
```

### /ops.init
```
/ops.init
目标：初始化目录结构与占位文档；记录一次系统快照。
动作：创建 scripts/ configs/ docs/ logs/；写入 docs/ops-cookbook.md 与 .gitignore；输出 logs/sysinfo.txt。
幂等：缺啥补啥；不重复注入。
```

### /ops.detect
```
/ops.detect --format=json
目标：识别发行版/版本/包管理器与镜像可达性。
动作：优先 /etc/os-release；回退 lsb_release/uname；探活常见镜像（3s 超时）。
产物：logs/detect.json；更新 docs/distro-matrix.md 表格。
```

### /ops.mirrors
```
/ops.mirrors --action=test|switch|restore --distro=auto --profile=ustc|tuna|official --dry-run
目标：测试/切换/回滚软件源；总是先备份到 configs/backup/<ts>/。
产物：scripts/switch_mirrors.sh, logs/mirror_probe.log。（*T023 仍在开发，暂以 configs/backup/ 手动回滚）
安全：未通过 test 不得 switch；失败自动回滚。
```

### /ops.conda
```
/ops.conda --action=install|check --miniconda=auto --mirror=auto --yes --dry-run
目标：安装 Miniconda 并配置国内镜像（pip/conda）。
产物：scripts/setup_conda.sh, configs/pip.conf, configs/condarc, logs/conda_install.log。
幂等：已安装则执行 check/修复。
```

### /ops.toolchain
```
/ops.toolchain --lang=cpp --with=make,gdb,cmake
目标：按发行版自动装配 C/C++ 工具链。
Deb 系：apt install -y build-essential gdb cmake
RPM 系：dnf groupinstall -y "Development Tools" 并补齐 gdb cmake
产物：scripts/toolchain_install.sh, logs/toolchain_install.log
```

### /ops.monitor
```
/ops.monitor --with=top,htop,ps --install-htop
目标：提供常用监控脚本与速查。
产物：scripts/monitoring.sh, docs/monitoring-cheatsheet.md
```

### /ops.sec.clamav
```
/ops.sec.clamav --action=install|update|scan --path=<dir> --quick
目标：安装/更新/扫描；默认只报告不删除。
产物：scripts/clamav_setup.sh, logs/clamav/scan-*.log, docs/clamav-notes.md
```

### /ops.proc.kill
```
/ops.proc.kill --name=<proc>|--pid=<pid> --signal=TERM|KILL --dry-run
目标：安全结束进程；先展示定位信息，确认后 kill。
```

### /ops.docs.sync
```
/ops.docs.sync
目标：汇总 scripts/ 注释与用法，更新 docs/ops-cookbook.md 对应章节。
```

### /ops.mem.*（可选）
```
/ops.mem.bind --provider=local|mem0 --path=.mem|--endpoint=<url>
/ops.mem.recall --query="..."
目标：记录与检索项目内历史操作摘要（如镜像切换与失败原因）。
```

---

## 6. 目录结构与产物规范
```
Project Sentinel/
├─ scripts/                # 可执行脚本（含 *.sh）
├─ configs/                # 配置与备份（configs/backup/<ts>/）
├─ docs/                   # 文档与速查（constitution/specify/plan/tasks/cookbook 等）
├─ logs/                   # 运行日志
└─ README.md               # 项目首页（指向本指导）
```
**命名与写作规范**：
- Shell：`#!/usr/bin/env bash` + `set -Eeuo pipefail`；函数注释、错误码、`trap` 日志。
- 文档：所有命令示例必须注明发行版/环境前提；提供回滚步骤；加入“已知问题”。

---

## 7. 质量门槛与安全基线
- **质量**：
  - Shell 脚本通过 `shellcheck`；如有 Python，执行 `ruff/pytest -q` 基线。
  - 必须支持 `--dry-run`；二次执行无副作用；日志清晰可读。
- **安全**：
  - 最小权限原则；默认使用官方/可信镜像；GPG 校验。
  - 改源前**必须备份**并提供 `restore`；禁用静默失败。
- **可观测**：
  - `logs/` 下按日期/模块分类；关键步骤 echo 与时间戳；错误统一出口。

---

## 8. 任务映射与建议迭代顺序
- T1 → `/ops.init`、`/ops.detect`
- T2 → `/ops.mirrors --action=test|switch|restore`
- T3 → `/ops.conda --action=install`（随后 `--action=check`）
- T4 → `/ops.toolchain --lang=cpp`
- T5 → `/ops.monitor`、`/ops.sec.clamav`
- T6 → `/ops.docs.sync`
- T7 → CI/本地校验脚本 `scripts/ci_check.sh`
- T8 → `scripts/mirror_probe.sh`（供 `/ops.mirrors` 调用）

> 每个任务完成后，确保 `/ops.docs.sync` 更新文档，使“文档即产物”。

---

## 9. 附录：specify 一页速览（可选）
> 项目主要依赖 **/speckit.*** 与 **/ops.***；`specify` 仅用于模板初始化或外部工具对接。

- 初始化当前目录：
  - `uvx --from git+https://github.com/github/spec-kit.git specify init .`
- 自检：
  - `specify check`
- 更多参数：参见上游 README 中的 *Specify CLI Reference*。

---

**备注**：将本文件保存为 `docs/project-guidance.md`，在 `README.md` 中突出链接。

---

### 可选：Git 版本化备份（增量策略）

- 默认仍使用 `configs/backup/<timestamp>` 的本地快照做快速回滚，保持离线可用。
- 如需长期版本历史，可新增 `/ops.git-commit` 指令：在确认用户已配置 SSH key 或 Token 后，依次执行 `git status` → `git add`（建议只包含 `configs/`、`logs/` 中的非敏感内容）→ `git commit -m "ops backup <timestamp>"` → 可选 `git push origin <branch>`。
- 推送前必须二次确认远端仓库地址，默认建议使用私有仓库（GitHub/Gitee 均可）；日志中禁止输出密钥或完整 Token。
- 若环境未安装 git 或未配置凭证，应优雅降级（提示用户如何安装 git、生成 SSH key、配置凭证），但不得影响主备份流程。
- 该功能定位为可选增强项，不得成为 `/ops.init` 等主指令的前置依赖。
