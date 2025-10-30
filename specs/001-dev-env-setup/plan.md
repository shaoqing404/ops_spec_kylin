# Implementation Plan: 国产桌面开发者发行版一键开发环境配置工具

**Branch**: `001-dev-env-setup` | **Date**: 2025-10-27 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/001-dev-env-setup/spec.md`

---

## ⚠️ 框架性质说明

**本文档是AI引导框架的技术设计，而非传统软件的实现计划。**

**框架定位**:
- 本项目实现一个**AI引导框架**（Project Sentinel），类似spec-kit但面向系统运维领域
- 目标是指导Claude Code等AI代理为最终用户生成安全、幂等的运维解决方案
- 用户通过自然语言对话，AI根据本框架实时生成并执行代码

**技术分层**:
```
┌─────────────────────────────────────┐
│ 框架层（本项目核心交付物）            │
│ - Markdown模板 (.specify/templates/) │
│ - Slash commands (.claude/commands/) │
│ - 项目宪法 (constitution.md)         │
│ - AI指导文档 (project-guidance.md)   │
│ - JSON规范 (data-model.md)          │
└─────────────────────────────────────┘
         ↓ AI读取并遵循
┌─────────────────────────────────────┐
│ 产物层（AI实时生成）                 │
│ - Bash脚本 (scripts/*.sh)           │
│ - C/Python小工具 (按需生成)          │
│ - 配置文件、日志                     │
└─────────────────────────────────────┘
```

**本文档内容**: 定义框架指导AI生成代码时的技术约束、架构原则和质量标准。

---

## Technical Context

**框架层技术栈**:
- **模板语言**: Markdown (spec-kit compatible)
- **配置格式**: JSON (用于数据模型定义和系统状态)
- **命令接口**: Bash slash commands (.claude/commands/ops.*.md)
- **约束文档**: Markdown constitution + project guidance

**AI生成产物的技术栈**:
- **Language/Version**: Bash 5.0+ (POSIX兼容)
- **Primary Dependencies**: 系统包管理器（apt/dnf/zypper）、curl、wget、gpg
- **Storage**: 本地文件系统（JSON配置文件、日志文件）
- **Testing**: shellcheck静态分析、bats-core单元测试
- **Target Platform**: Linux桌面发行版（deepin/UOS/Kylin/NeoKylin + Debian/Ubuntu + RHEL/CentOS/Alma/Rocky）

**Performance Goals**:
- 系统初始化（/ops.init）在10分钟内完成
- 单个运维命令（如安装软件）在3分钟内完成
- 网络操作超时设置为3秒
- 镜像源测试超时2秒，自动降级

**Constraints**:
- AI生成的代码必须遵循constitution中的安全原则
- 最小权限原则，所有系统级操作需管理员权限验证
- 离线环境兼容，提供本地缓存降级方案
- GPG签名验证，不信任未验证的软件源

**Scale/Scope**: 单机运维框架，支持多种发行版和架构，面向桌面用户（含小白）

---

## Summary

基于国产桌面开发者的运维需求，本项目实现一个**AI驱动的运维框架**（Project Sentinel），通过Claude Code等AI编程代理，让用户用自然语言完成专业运维操作。

**框架核心能力**:
- **发行版智能识别**: AI根据/etc/os-release自动识别deepin/UOS/Kylin/NeoKylin等发行版
- **安全源管理**: AI生成源切换脚本，支持TUNA/USTC等国内镜像，具备自动备份和回滚
- **Python环境配置**: AI自动安装Miniconda并配置国内pip/conda镜像
- **C/C++工具链适配**: AI根据apt/dnf/zypper自动安装完整开发工具
- **即时运维命令**: AI理解自然语言（如"帮我安装nginx"），实时生成并执行bash命令
- **定制工具生成**: AI按需生成C/Python小工具（如CPU监控器）

**AI行为约束**: 遵循Project Sentinel宪法的幂等性、安全性、可观测性等原则，确保生成代码的质量和安全性。

---

## Progress Status

- Phase 1 · Setup — Completed ✅
- Phase 2 · Foundational — In Progress (T012a/T012b outstanding) ⚙️
- Phase 3 · User Story 1 — Completed ✅
- Phase 4 · User Story 2 — In Progress (T021/T022 landed; T023–T025 pending) ⚙️
- Phase 5 · User Story 3 — In Progress (python_env 基础能力已交付，仍缺镜像模板与完整Miniconda流程) ⚙️
- Phase 6 · User Story 4 — In Progress (cpp_toolchain 基础能力已交付，包清单与版本校验待补) ⚙️
- Phase 7 · User Story 5 — Not started
- Phase 8 · Polish & Cross-Cutting — Not started

---

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Phase 0 检查结果
- ✅ **I. 幂等性**: 所有脚本将支持重复执行，提供回滚机制
- ✅ **II. 跨发行版兼容性**: 支持国产发行版（deepin/UOS/Kylin/NeoKylin）和主流国际发行版
- ✅ **III. 安全与信任**: 最小权限原则，启用GPG验证，集成ClamAV示例
- ✅ **IV. 离线优先与回退**: 提供镜像源/离线包路径，修改前自动备份
- ✅ **V. 可观察性与日志记录**: 结构化日志输出到./logs目录
- ✅ **质量门禁**: 通过shellcheck检查，包含注释和错误码处理
- ✅ **文档即输出**: 每个脚本生成README片段并汇总到docs/ops-cookbook.md

### Phase 1 设计检查结果
- ✅ **技术选择**: Bash脚本实现，符合POSIX标准，确保跨发行版兼容
- ✅ **数据模型**: JSON配置文件设计，支持导入导出，符合数据持久化要求
- ✅ **API设计**: 命令行接口规范，支持干运行和详细日志
- ✅ **安全设计**: 管理员权限要求，GPG验证，错误处理机制
- ✅ **可观测性**: 结构化日志，返回码规范，监控接口
- ✅ **质量保证**: shellcheck静态分析，bats-core单元测试

**最终结论**: 通过所有宪法检查，设计符合Project Sentinel原则，可以进入Phase 2任务分解阶段。

## Project Structure

### Documentation (this feature)

```text
specs/001-dev-env-setup/
├── plan.md              # This file (/speckit.plan command output)
├── research.md          # Phase 0 output (/speckit.plan command)
├── data-model.md        # Phase 1 output (/speckit.plan command)
├── quickstart.md        # Phase 1 output (/speckit.plan command)
├── contracts/           # Phase 1 output (/speckit.plan command)
└── tasks.md             # Phase 2 output (/speckit.tasks command - NOT created by /speckit.plan)
```

### Source Code (repository root)

```text
scripts/                 # 可执行脚本
├── base_template.sh     # T006 基础模板与错误处理
├── common.sh            # 公共工具函数
├── bootstrap.sh         # User Story 1 主引导脚本
├── distro_detect.sh     # 系统检测 (T016)
├── mirror_probe.sh      # 镜像源探测 (T021)
├── switch_mirrors.sh    # 源切换 (T022)
├── python_env.sh        # Python/Conda 环境管理（部分满足 T028/T031）
├── cpp_toolchain.sh     # C/C++ 工具链管理基础实现
├── package_manager.sh   # 包管理抽象层 (T012)
├── backup_manager.sh    # 备份框架 (T011)
├── logging.sh           # 结构化日志 (T009)
└── ...                  # 其他支撑脚本（gpg_verify.sh、error_handler.sh等）

configs/                 # 配置与备份
├── default-config.json  # 引导默认配置 (覆盖原计划的 templates/default-config.json)
└── backup/              # 运行期备份目录

docs/                    # 文档与速查
├── constitution.md
├── mvp-demo.md          # User Story 1 演示文档
└── architecture-analysis.md 等

logs/                    # 运行日志
└── （执行时生成）

tests/
├── distro_detect.bats          # T013
├── bootstrap_integration.bats  # T014
├── python_env_test.sh          # Python 环境脚本测试
├── cpp_toolchain_test.sh       # C/C++ 工具链测试
└── ...

ProjectSentinel/         # 预留的目录骨架（当前为空，后续可迁移产物）
├── scripts/ (empty)
├── configs/ (empty)
└── ...
```

**结构决策**: 基于Project Sentinel项目的现有结构，这是一个运维自动化脚本项目，主要使用Shell脚本实现跨发行版兼容的开发环境配置工具。

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| [e.g., 4th project] | [current need] | [why 3 projects insufficient] |
| [e.g., Repository pattern] | [specific problem] | [why direct DB access insufficient] |
