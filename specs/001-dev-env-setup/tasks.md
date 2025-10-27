# Tasks: 国产桌面开发者发行版一键开发环境配置工具

**Input**: Design documents from `/specs/001-dev-env-setup/`
**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: 根据功能规格要求，包含shellcheck静态分析和bats-core单元测试

**Organization**: 任务按用户故事分组，以实现每个故事的独立实现和测试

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

- [ ] T001 创建项目脚本目录结构 scripts/
- [ ] T002 [P] 创建配置目录结构 configs/
- [ ] T003 [P] 创建日志目录结构 logs/
- [ ] T004 [P] 创建文档目录结构 docs/
- [ ] T005 配置开发环境工具（shellcheck、bats-core、jq）

---

## Phase 2: Foundational (基础架构)

**目的**: 建立核心基础设施，所有用户故事都依赖于此阶段

**⚠️ 关键**: 在此阶段完成之前，不能开始任何用户故事的工作

- [ ] T006 创建基础脚本模板和错误处理框架
- [ ] T007 [P] 实现系统信息检测核心函数库
- [ ] T008 [P] 实现JSON配置文件读写功能
- [ ] T009 创建结构化日志记录系统
- [ ] T010 实现GPG签名验证框架
- [ ] T011 创建备份和恢复核心功能
- [ ] T012 实现包管理器抽象层（apt/dnf/zypper）

**检查点**: 基础设施准备就绪 - 可以开始并行实现用户故事

---

## Phase 3: User Story 1 - 一键环境初始化 (Priority: P1) 🎯 MVP

**目标**: 实现一键引导脚本，自动完成完整的开发环境配置

**独立测试**: 在干净的国产桌面发行版系统上运行引导脚本，验证10分钟内完成完整环境配置

### 测试任务 (可选)

- [ ] T013 [P] [US1] 创建系统检测单元测试 tests/distro_detect.bats
- [ ] T014 [P] [US1] 创建引导脚本集成测试 tests/bootstrap_integration.bats

### 实现任务

- [ ] T015 [P] [US1] 实现主引导脚本 scripts/bootstrap.sh
- [ ] T016 [US1] 实现发行版检测脚本 scripts/distro_detect.sh
- [ ] T017 [US1] 实现基础配置文件 templates/default-config.json
- [ ] T018 [US1] 创建MVP演示文档 docs/mvp-demo.md

**检查点**: User Story 1 应该完全可用并能独立测试

---

## Phase 4: User Story 2 - 软件源管理与优化 (Priority: P2)

**目标**: 实现安全的软件源切换、备份和回滚功能

**独立测试**: 在现有系统上测试软件源切换功能，验证2分钟内完成切换且能成功回滚

### 测试任务 (可选)

- [ ] T019 [P] [US2] 创建镜像源探测单元测试 tests/mirror_probe.bats
- [ ] T020 [P] [US2] 创建源切换集成测试 tests/source_switch.bats

### 实现任务

- [ ] T021 [P] [US2] 实现镜像源探测脚本 scripts/mirror_probe.sh
- [ ] T022 [P] [US2] 实现源切换脚本 scripts/switch_mirrors.sh
- [ ] T023 [US2] 实现源恢复脚本 scripts/restore_sources.sh
- [ ] T024 [US2] 创建国内镜像配置文件 configs/mirrors/tuna.json, configs/mirrors/ustc.json
- [ ] T025 [US2] 实现源配置备份机制

**检查点**: User Stories 1 和 2 都应该能独立工作

---

## Phase 5: User Story 3 - Python开发环境配置 (Priority: P3)

**目标**: 实现Miniconda自动安装和国内镜像配置

**独立测试**: 在无Python环境的系统上测试Miniconda安装和pip/conda国内镜像配置

### 测试任务 (可选)

- [ ] T026 [P] [US3] 创建conda安装单元测试 tests/setup_conda.bats
- [ ] T027 [P] [US3] 创建Python环境集成测试 tests/python_env.bats

### 实现任务

- [ ] T028 [P] [US3] 实现Miniconda安装脚本 scripts/setup_conda.sh
- [ ] T029 [US3] 创建pip配置模板 configs/pip.conf
- [ ] T030 [US3] 创建conda配置模板 configs/condarc
- [ ] T031 [US3] 实现国内pip/conda镜像配置

**检查点**: 所有用户故事现在都应该能独立工作

---

## Phase 6: User Story 4 - C/C++开发工具链配置 (Priority: P4)

**目标**: 实现跨包管理器的C/C++工具链自动安装

**独立测试**: 在不同发行版上测试C/C++工具链安装，验证工具链完整性和包管理器适配

### 测试任务 (可选)

- [ ] T032 [P] [US4] 创建工具链安装单元测试 tests/toolchain_install.bats
- [ ] T033 [P] [US4] 创建C/C++环境验证测试 tests/cpp_env.bats

### 实现任务

- [ ] T034 [P] [US4] 实现工具链安装脚本 scripts/toolchain_install.sh
- [ ] T035 [P] [US4] 创建Debian/Ubuntu工具包清单 configs/packages/cpp-toolchain-apt.json
- [ ] T036 [P] [US4] 创建RPM系工具包清单 configs/packages/cpp-toolchain-dnf.json
- [ ] T037 [P] [US4] 创建SUSE系工具包清单 configs/packages/cpp-toolchain-zypper.json
- [ ] T038 [US4] 实现编译器版本验证功能

**检查点**: 所有用户故事都应该能独立工作并正确集成

---

## Phase 7: User Story 5 - 开发与安全工具安装 (Priority: P5)

**目标**: 实现常用监控和安全工具的一键安装

**独立测试**: 测试监控和安全工具的安装和基本功能

### 测试任务 (可选)

- [ ] T039 [P] [US5] 创建监控工具安装测试 tests/monitoring_install.bats
- [ ] T040 [P] [US5] 创建安全工具安装测试 tests/security_install.bats

### 实现任务

- [ ] T041 [P] [US5] 实现监控工具安装脚本 scripts/monitoring.sh
- [ ] T042 [P] [US5] 实现ClamAV安装脚本 scripts/clamav_setup.sh
- [ ] T043 [US5] 创建工具配置文件 configs/tools/monitoring.json, configs/tools/security.json
- [ ] T044 [US5] 实现工具功能验证脚本

**检查点**: 所有用户故事都应该完成并可独立测试

---

## Phase 8: Polish & Cross-Cutting Concerns

**目的**: 影响多个用户故事的改进和优化

- [ ] T045 [P] 创建完整运维手册 docs/ops-cookbook.md
- [ ] T046 运行所有shellcheck静态分析检查
- [ ] T047 运行所有bats-core单元测试
- [ ] T048 [P] 实现专家模式解锁功能
- [ ] T049 优化脚本性能和错误处理
- [ ] T050 验证quickstart.md中的所有使用场景
- [ ] T051 创建离线安装包和缓存机制
- [ ] T052 最终集成测试和质量检查

---

## 依赖关系与执行顺序

### 阶段依赖关系

- **Setup (Phase 1)**: 无依赖关系 - 可以立即开始
- **Foundational (Phase 2)**: 依赖Setup完成 - 阻塞所有用户故事
- **User Stories (Phase 3+)**: 都依赖Foundational阶段完成
  - 用户故事可以并行进行（如果有足够人手）
  - 或按优先级顺序进行（P1 → P2 → P3 → P4 → P5）
- **Polish (最终阶段)**: 依赖所有期望的用户故事完成

### 用户故事依赖关系

- **User Story 1 (P1)**: 可以在Foundational (Phase 2)完成后开始 - 不依赖其他故事
- **User Story 2 (P2)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1集成但应能独立测试
- **User Story 3 (P3)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1/US2集成但应能独立测试
- **User Story 4 (P4)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1/US2集成但应能独立测试
- **User Story 5 (P5)**: 可以在Foundational (Phase 2)完成后开始 - 可能与US1/US2集成但应能独立测试

### 并行机会

- 所有标记[P]的Setup任务可以并行执行
- 所有标记[P]的Foundational任务可以并行执行（在Phase 2内）
- Foundational阶段完成后，所有用户故事可以并行开始（如果团队容量允许）
- 每个用户故事内的所有测试任务（如果包含）可以并行执行
- 每个故事内的模型可以并行创建
- 不同用户故事可以由不同团队成员并行开发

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

---

## 备注

- [P]任务 = 不同文件，无依赖关系
- [Story]标签将任务映射到特定用户故事以实现可追溯性
- 每个用户故事应该能独立完成和测试
- 在实现前验证测试失败
- 每个任务或逻辑组后提交
- 在任何检查点停止以独立验证故事
- 避免: 模糊任务、同文件冲突、破坏独立性的跨故事依赖