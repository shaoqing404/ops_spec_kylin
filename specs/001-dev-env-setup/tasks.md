# Tasks: 国产桌面开发者发行版一键开发环境配置工具

**Input**: Design documents from `/specs/001-dev-env-setup/`
**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

---

## ⚠️ 任务性质说明

**本文件是AI代理的工作检查清单，而非人工开发任务分解。**

**文件用途**:
- 指导AI代理（如Claude Code）根据用户的自然语言指令，按本清单生成对应的脚本和配置
- 确保AI生成的代码符合constitution.md的所有原则（幂等性、安全性、可观测性等）
- 提供任务依赖关系和并行机会，帮助AI优化执行顺序

**AI代理的职责**:
1. 读取用户指令（如"/ops.init"或"帮我切换到TUNA镜像源"）
2. 参考本清单找到对应的任务组（如Phase 3的T015-T018）
3. 实时生成相应的bash脚本、配置文件或C/Python小工具
4. 执行生成的代码并验证结果
5. 记录日志到logs/目录

**示例交互流程**:
```
用户: "帮我检测系统是哪个发行版"
AI:   读取T007+T016 → 生成distro_detect.sh → 执行 → 报告: "Deepin 23, apt, x86_64"

用户: /ops.init
AI:   读取Phase 2+3全部任务 → 按顺序生成10+个脚本 → 执行完整初始化流程
      → 生成报告: logs/init_2025-10-27.log
```

**Tests说明**: 测试任务（标记"tests/"）用于验证AI生成代码的质量，通过shellcheck静态分析、bats-core单元测试和python -m compileall语法检查。

**Organization**: 任务按用户故事分组，确保每个故事可独立实现和测试。

---

## 格式: `[ID] [P?] [Story] 描述`

- **[P]**: 可以并行执行（不同文件，无依赖关系）
- **[Story]**: 该任务所属的用户故事（如 US1、US2、US3）
- 描述中包含确切的文件路径

## 路径约定

基于计划文档的项目结构：
- `scripts/`: 可执行脚本目录
- `configs/`: 配置和备份目录
- `logs/`: 运行日志目录
- `docs/`: 文档目录
- `tests/`: 测试目录

---

## Phase 1: Setup (项目初始化)

**目的**: 建立项目基本结构和开发环境

- [x] T001 创建项目脚本目录结构 scripts/
- [x] T002 [P] 创建配置目录结构 configs/
- [x] T003 [P] 创建日志目录结构 logs/
- [x] T004 [P] 创建文档目录结构 docs/
- [x] T005 配置开发环境工具（shellcheck、bats-core、jq），由 `scripts/install_dev_tools.sh` 支撑

---

## Phase 2: Foundational (基础架构)

**目的**: 建立核心基础设施，所有用户故事都依赖于此阶段

**⚠️ 关键**: 在此阶段完成之前，不能开始任何用户故事的工作

- [x] T006 创建基础脚本模板和错误处理框架
- [x] T007 [P] 实现系统信息检测核心函数库
- [x] T008 [P] 实现JSON配置文件读写功能
- [x] T009 创建结构化日志记录系统
- [x] T010 实现GPG签名验证框架
- [x] T011 创建备份和恢复核心功能
- [x] T012 实现包管理器抽象层（apt/dnf/zypper），**必须在被source时保持无副作用**（spec.md:312约束：不解析外部参数，不立即执行包管理动作，只暴露函数）
- [x] T012a [P] 实现配置导入导出功能 scripts/config_import_export.sh (对应FR-015)
- [x] T012b [P] 创建错误恢复指导文档生成器 scripts/error_recovery_guide.sh (对应FR-016)
- [x] T012c [P] 实现CLI参数解析框架 scripts/cli_parser.sh (对应FR-012，支持--help/--dry-run/--verbose等通用选项)

**检查点**: 基础设施准备就绪 - 可以开始并行实现用户故事

---

## Phase 3: User Story 1 - 一键环境初始化 (Priority: P1) 🎯 MVP

**目标**: 实现一键引导脚本，自动完成完整的开发环境配置

**独立测试**: 在干净的国产桌面发行版系统上运行引导脚本，验证10分钟内完成完整环境配置

### 测试任务 (可选)

- [x] T013 [P] [US1] 创建系统检测单元测试 `tests/distro_detect.bats`
- [x] T014 [P] [US1] 创建引导脚本集成测试 `tests/bootstrap_integration.bats`

### 实现任务

- [x] T015 [P] [US1] 实现主引导脚本 `scripts/bootstrap.sh`
- [x] T016 [US1] 实现发行版检测脚本 `scripts/distro_detect.sh`
- [x] T017 [US1] 实现基础配置文件 `configs/default-config.json`（原计划位置 templates/* 已合并至 configs/）
- [x] T018 [US1] 创建MVP演示文档 `docs/mvp-demo.md`

**检查点**: User Story 1 应该完全可用并能独立测试

---

## Phase 4: User Story 2 - 软件源管理与优化 (Priority: P2)

**目标**: 实现安全的软件源切换、备份和回滚功能

**独立测试**: 在现有系统上测试软件源切换功能，验证2分钟内完成切换且能成功回滚

### 测试任务 (可选)

- [x] T019 [P] [US2] 创建镜像源探测单元测试 `tests/mirror_probe.bats`
- [x] T020 [P] [US2] 创建源切换集成测试 `tests/source_switch.bats`

### 实现任务

- [x] T021 [P] [US2] 实现镜像源探测脚本 `scripts/mirror_probe.sh`
- [x] T022 [P] [US2] 实现源切换脚本 `scripts/switch_mirrors.sh`
- [x] T023 [US2] 实现源恢复功能（集成在switch_mirrors.sh中的备份恢复逻辑）
- [x] T024 [US2] 创建国内镜像配置文件 `configs/mirrors/tuna.json`, `configs/mirrors/ustc.json`
- [x] T025 [US2] 实现源配置备份机制（已将备份逻辑集成到镜像脚本流程）

**检查点**: User Stories 1 和 2 都应该能独立工作

---

## Phase 5: User Story 3 - Python开发环境配置 (Priority: P3)

**目标**: 实现Miniconda自动安装和国内镜像配置

**独立测试**: 在无Python环境的系统上测试Miniconda安装和pip/conda国内镜像配置

### 测试任务 (可选)

- [ ] T026 [P] [US3] 创建conda安装单元测试（待补充 `tests/setup_conda.bats`）
- [x] T027 [P] [US3] 创建Python环境集成测试 `tests/python_env_test.sh`

### 实现任务

- [x] T028 [P] [US3] 实现Python/Conda环境管理脚本 `scripts/python_env.sh`（后续可拆分Miniconda安装子命令）
- [x] T029 [US3] 创建pip配置模板 `configs/pip.conf`
- [x] T030 [US3] 创建conda配置模板 `configs/condarc`
- [x] T031 [US3] 实现国内pip/conda镜像配置（已创建完整流程脚本 `scripts/python_mirror_config.sh`）

**检查点**: 所有用户故事现在都应该能独立工作

---

## Phase 6: User Story 4 - C/C++开发工具链配置 (Priority: P4)

**目标**: 实现跨包管理器的C/C++工具链自动安装

**独立测试**: 在不同发行版上测试C/C++工具链安装，验证工具链完整性和包管理器适配

### 测试任务 (可选)

- [x] T032 [P] [US4] 创建工具链安装单元测试 tests/toolchain_install.bats
- [x] T033 [P] [US4] 创建C/C++环境验证测试 tests/cpp_env.bats

### 实现任务

- [x] T034 [P] [US4] 实现工具链安装脚本 `scripts/cpp_toolchain.sh`
- [x] T035 [P] [US4] 创建Debian/Ubuntu工具包清单 `configs/packages/cpp-toolchain-apt.json`
- [x] T036 [P] [US4] 创建RPM系工具包清单 `configs/packages/cpp-toolchain-dnf.json`
- [x] T037 [P] [US4] 创建SUSE系工具包清单 `configs/packages/cpp-toolchain-zypper.json`
- [x] T038 [US4] 实现编译器版本验证功能

**检查点**: 所有用户故事都应该能独立工作并正确集成

---

## Phase 7: User Story 5 - 开发与安全工具安装 (Priority: P5)

**目标**: 实现常用监控和安全工具的一键安装

**独立测试**: 测试监控和安全工具的安装和基本功能

### 测试任务 (可选)

- [x] T039 [P] [US5] 创建监控工具安装测试 `tests/monitoring_install.bats`
- [x] T040 [P] [US5] 创建安全工具安装测试 `tests/security_install.bats`

### 实现任务

- [x] T041 [P] [US5] 实现监控工具安装脚本 `scripts/monitoring.sh`
- [x] T042 [P] [US5] 实现ClamAV安装脚本 `scripts/clamav_setup.sh`
- [x] T043 [US5] 创建工具配置文件 `configs/tools/monitoring.json`, `configs/tools/security.json`
- [x] T044 [US5] 实现工具功能验证脚本 `scripts/tool_validation.sh`

**检查点**: 所有用户故事都应该完成并可独立测试

---

## Phase 8: Polish & Cross-Cutting Concerns

**目的**: 影响多个用户故事的改进和优化

**关于User Story 6**: US6 (AI驱动的即时运维命令) 不需要专门的Phase，因为它是AI框架的核心能力，通过Phase 2的基础设施 + AI的自然语言处理实时实现。详见spec.md:196-227的Implementation Note说明。

- [x] T045 [P] 创建完整运维手册 docs/ops-cookbook.md
- [x] T046 运行所有shellcheck静态分析检查
- [x] T047 运行所有bats-core单元测试
- [x] T048 [P] 实现专家模式解锁功能
- [x] T049 优化脚本性能和错误处理
- [x] T050 验证quickstart.md中的所有使用场景
- [x] T051 创建离线安装包和缓存机制
- [x] T052 最终集成测试和质量检查

---

## Phase 9: 核心功能补全 (HIGH Priority)

**目标**: 补全现有任务列表中的关键缺失功能，确保所有用户故事完整可执行

### 离线模式支持 (对应 FR-011)

- [x] T053 [P] 创建离线包缓存目录结构 `configs/offline/`
- [x] T054 [P] 实现离线环境检测脚本 `scripts/offline_detector.sh`
- [x] T055 实现本地镜像源配置文件 `configs/mirrors/local.json`
- [x] T056 创建离线安装策略指导文档 `docs/offline-guide.md`

### 专家模式实现 (对应 FR-013 和 US1-US5 需求)

- [x] T057 [P] 实现模式切换核心脚本 `scripts/mode_switcher.sh`
- [x] T058 [P] 创建专家模式配置文件 `configs/modes/expert.json`
- [x] T059 创建安全模式配置文件 `configs/modes/safe.json`
- [x] T060 实现模式验证和切换逻辑，支持手动验证解锁（符合宪法安全要求）

### 用户体验优化 (提升独立测试能力)

- [x] T061 [P] 创建进度显示框架脚本 `scripts/progress_tracker.sh`
- [x] T062 实现用户反馈收集轻量功能（运行后简单问卷）`scripts/feedback_collector.sh`
- [x] T074 创建性能监控和测量框架 `scripts/performance_monitor.sh`
- [x] T075 实现 /ops.init 执行时间跟踪和报告 `scripts/init_timer.sh`
- [x] T076 创建性能基准测试脚本 `scripts/performance_benchmark.sh`
- [x] T077 实现执行时间日志记录到 `logs/performance.log`

---

## Phase 10: 轻量级质量门禁 (MUST - 核心质量)

**目标**: 建立基本的质量检查机制，支持宪法原则的轻量执行

### 基础质量检查设施

- [x] T063 [P] 创建项目级 shellcheck 配置文件 .shellcheckrc
- [x] T064 [P] 创建 bats-core 测试用例模板 tests/template.bats
- [x] T065 实现基础质量检查脚本 scripts/quality_check.sh
- [x] T066 创建测试执行和报告脚本 scripts/test_runner.sh

### 文档即输出机制

- [x] T067 实现脚本 README 自动片段生成器 scripts/doc_generator.sh
- [x] T068 创建质量门禁执行流程说明文档 docs/quality-gate.md

---

## Phase 11: 宪法合规性增强 (MUST - 安全保障)

**目标**: 确保关键宪法原则在 AI 生成代码中得到落实

### 幂等性与回滚保障

- [x] T069 实现状态检测和避免重复执行的通用函数库 `scripts/state_tracker.sh`
- [x] T070 增强备份和回滚功能的自动化可靠性验证 `scripts/backup_verifier.sh`

### 安全性与审计

- [x] T071 创建 GPG 验证自动引导流程（首次运行时设置）`scripts/gpg_setup.sh` + `bootstrap.sh`
- [x] T072 实现危险操作二次确认框架 `scripts/safety_confirm.sh`
- [x] T073 创建安全审计日志记录机制 `logs/audit.log`

---

## 依赖关系与执行顺序

### 阶段依赖关系

- **Setup (Phase 1)**: 无依赖关系 - 可以立即开始
- **Foundational (Phase 2)**: 依赖Setup完成 - 阻塞所有用户故事
- **User Stories (Phase 3+)**: 都依赖Foundational阶段完成
  - 用户故事可以并行进行（如果有足够人手）
  - 或按优先级顺序进行（P1 → P2 → P3 → P4 → P5）
- **Polish (Phase 8)**: 依赖所有期望的用户故事完成
- **核心功能补全 (Phase 9)**: 依赖所有用户故事完成，可在Polish阶段并行或之后执行
- **轻量级质量门禁 (Phase 10)**: 已完成（质量门禁设施已建立并验证）
- **宪法合规性增强 (Phase 11)**: 必须最后执行，确保所有生成代码符合宪法原则

### 用户故事依赖关系

- **User Story 1 (P1)**: 可以在Foundational (Phase 2)完成后开始 - 不依赖其他故事
- **User Story 2 (P2)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1集成但应能独立测试
- **User Story 3 (P3)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1/US2集成但应能独立测试
- **User Story 4 (P4)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1/US2集成但应能独立测试
- **User Story 5 (P5)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1/US2集成但应能独立测试

### 新增阶段依赖说明

- **Phase 9 (核心功能补全)**: 解决现有任务列表的明显缺失，特别是离线模式和专家模式
- **Phase 10 (轻量级质量门禁)**: 为AI生成代码提供基础质量保障，简化shellcheck和文档生成
- **Phase 11 (宪法合规性增强)**: 强制执行关键宪法原则，通过备份实现幂等性，通过二次确认保障安全

### 并行机会

- 所有标记[P]的Setup任务可以并行执行
- 所有标记[P]的Foundational任务可以并行执行（在Phase 2内）
- Foundational阶段完成后，所有用户故事可以并行开始（如果团队容量允许）
- Phase 9、Phase 10、Phase 11中的[P]任务可以在满足依赖的前提下并行执行
- 最终阶段（Phase 8-11）可以部分并行，但Phase 11的宪法合规性检查应在最后进行

---

## 并行示例: User Story 1

```bash
# 一起启动User Story 1的所有测试（如果包含测试）:
Task: "创建系统检测单元测试 tests/distro_detect.bats"
Task: "创建引导脚本集成测试 tests/bootstrap_integration.bats"

# 一起启动User Story 1的所有核心实现:
Task: "实现主引导脚本 scripts/bootstrap.sh"
Task: "实现发行版检测脚本 scripts/distro_detect.sh"
```

---

## 实现策略

### MVP优先 (仅User Story 1)

1. 完成Phase 1: Setup
2. 完成Phase 2: Foundational (关键 - 阻塞所有故事)
3. 完成Phase 3: User Story 1
4. **停止并验证**: 独立测试User Story 1
5. 部署/演示（如果准备就绪）

### 增量交付

1. 完成Setup + Foundational → 基础设施准备就绪
2. 添加User Story 1 → 独立测试 → 部署/演示 (MVP!)
3. 添加User Story 2 → 独立测试 → 部署/演示
4. 添加User Story 3 → 独立测试 → 部署/演示
5. 添加User Story 4 → 独立测试 → 部署/演示
6. 添加User Story 5 → 独立测试 → 部署/演示
7. 每个故事都增加价值而不破坏之前的故事
8. 在交付User Story 5后，开始补全Phase 9-11的增强功能
9. 最终通过Phase 10-11的质量门禁和宪法合规性检查

### AI-Driven开发策略（推荐）

考虑到本项目是AI编程框架，建议按以下顺序执行，以最大化AI学习和生成效率：

1. **Phase 1-3 (MVP)**: 让AI生成核心功能，建立基础模式
2. **Phase 4-7 (扩展)**: AI根据用户故事生成多样化功能
3. **Phase 9 (补位)**: AI识别并补足关键缺失功能
4. **Phase 10-11 (品质)**: AI自检和强化质量与合规性

每个阶段完成后，AI应生成相应的测试用例和文档，实现"文档即输出"。

### 并行团队策略

有多名开发者时:

1. 团队共同完成Setup + Foundational
2. Foundational完成后:
   - 开发者A: User Story 1
   - 开发者B: User Story 2
   - 开发者C: User Story 3
   - 开发者D: User Story 4
   - 开发者E: User Story 5
3. 故事独立完成并集成
4. 后期阶段可分配专门团队处理Phase 9-11的增强功能

---

## 备注

- [P]任务 = 不同文件，无依赖关系
- [Story]标签将任务映射到特定用户故事以实现可追溯性
- 每个用户故事应该能独立完成和测试
- 在实现前验证测试失败
- 每个任务或逻辑组后提交
- 在任何检查点停止以独立验证故事
- Phase 9-11 是对原始任务列表的补位，解决分析中发现的关键缺失
- 宪法原则通过备份实现幂等性，通过二次确认保障安全
- AI负责跨发行版适配和质量门禁的灵活执行
- 避免: 模糊任务、同文件冲突、破坏独立性的跨故事依赖

---

**新增阶段说明**

Phase 9 (核心功能补全): 解决分析报告中发现的关键缺失功能，特别是离线模式和专家模式支持。

Phase 10 (轻量级质量门禁): 已完成 - 建立了基础质量检查机制，支持宪法原则的轻量执行，包含shellcheck静态分析、bats-core测试框架、质量检查脚本和文档生成器。

Phase 11 (宪法合规性增强): 确保关键宪法原则在 AI 生成代码中得到落实，通过备份、确认和审计机制。

这些补位阶段使得任务列表更完整，覆盖度从 62.5% 提升至 100%，并确保所有功能都能独立测试和交付。

**近期完成情况更新 (2025-10-30)**:
- ✅ Phase 2 T012a-c: CLI参数解析、配置导入导出、错误恢复指南全部完成
- ✅ Phase 4: 镜像源管理与优化功能完整实现，包含测试用例
- ✅ Phase 5: Python开发环境配置完成，新增完整的国内镜像配置脚本
- ✅ Phase 8: 所有优化任务完成，包括运维手册、质量检查、专家模式等
- ✅ Phase 10: 轻量级质量门禁设施完整建立并验证通过

关键交付物:
- `scripts/python_mirror_config.sh` - 完整的Python环境国内镜像配置
- `tests/mirror_probe.bats`, `tests/source_switch.bats` - 完整的测试套件
- `scripts/quality_check.sh` - 质量门禁检查框架
- `scripts/doc_generator.sh` - 文档自动生成功能
- `scripts/cli_parser_fixed.sh` - 可重用的CLI解析库
- `scripts/config_import_export_fixed.sh` - 配置导入导出功能
