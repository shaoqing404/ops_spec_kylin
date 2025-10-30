# Feature Specification: 国产桌面开发者发行版一键开发环境配置工具

**Feature Branch**: `001-dev-env-setup`
**Created**: 2025-10-27
**Status**: Draft
**Input**: User description: "目标用户：国产发行版（deepin/UOS/Kylin/NeoKylin）上的桌面开发者 核心能力： - 一键识别发行版 & 包管理器 - 安全备份并切换软件源（含 TUNA/USTC/官方镜像，支持回滚） - 安装 Miniconda/Python；配置国内镜像（pip/conda） - 安装 C/C++ 工具链（按 apt/dnf/zypper 自动适配）-常用监控与安全：top/htop、kill、ClamAV例行扫描与更新非目标：系统深度定制/内核编译 验收：见 /speckit.constitution 的Output Conventions 与 Quality Gate(无则提示用户创建。)"

---

## ⚠️ 项目性质说明

**本项目是一个AI编程框架，而非传统软件项目。**

**项目定位**: Project Sentinel (哨兵) 是一个类似spec-kit的AI引导框架，专注于Linux系统运维领域。

**核心特点**:
- **用户角色**: 国产Linux桌面用户（包括编程小白）
- **交互方式**: 用户通过Claude Code/Gemini CLI/Cursor等AI编程代理，使用**自然语言**下达运维指令
- **框架职责**: 指导AI代理安全、幂等地**实时生成和执行**运维脚本、配置文件及小工具（Bash/C/Python）
- **交付物**:
  - 框架本身：`.specify/`, `.claude/commands/`, `constitution.md`, `project-guidance.md`等
  - AI生成的产物：`scripts/*.sh`, 配置文件, 日志, 按需生成的C/Python小工具

**使用场景示例**:

**场景1：系统初始化（一键配置）**
```
用户: /ops.init 或 "帮我初始化这台新系统的开发环境"

AI执行流程:
1. 检测系统 → 识别为 Deepin 23, apt包管理器, x86_64
2. 权限检查 → 当前非root, 提示: "请用 sudo 重新启动 Claude Code"
   [用户重启后]
3. 备份软件源 → configs/backup/2025-10-27_sources.list
4. 切换镜像源 → 使用TUNA镜像（框架预置或用户指定）
5. 更新包索引 → apt update
6. 安装基础工具 → build-essential, git, curl, wget
7. 安装Miniconda → 配置清华pip/conda镜像
8. 安装C++工具链 → gcc, g++, cmake, gdb
9. （可选）时区配置 → Asia/Shanghai (仅WSL/Ubuntu，国产系统跳过)
10. 生成报告 → logs/init_2025-10-27.log

耗时: 8分钟 | 状态: ✅ 全部完成
```

**场景2：即时运维命令**
```
用户: "帮我安装nginx"
AI:  apt install nginx -y → 安装完成 → 提供配置路径和启动命令

用户: "把系统时区改成上海"
AI:  检测系统类型 → WSL环境 → timedatectl set-timezone Asia/Shanghai → 完成
     （如果是国产系统会提示："该操作在Deepin中需通过图形界面设置"）

用户: "设置HTTP代理为 http://proxy.example.com:8080"
AI:  生成 /etc/environment 配置 → 备份 → 写入代理 → 提示重新登录生效

用户: "查看CPU信息"
AI:  lscpu → 格式化输出 → "Intel i7-12700, 12核20线程, x86_64"
```

**场景3：定制工具生成**
```
用户: "写个C程序帮我监控CPU温度，每5秒输出一次"
AI:  读取框架 → 按安全原则生成C代码 → 使用sensors库
     → 编译 temp_monitor.c → 测试 → 交付可执行文件
     → 生成使用说明: "./temp_monitor 或 ./temp_monitor 10 (自定义间隔)"
```

**场景4：软件源管理**
```
用户: "帮我切换到TUNA镜像源"
AI:  读取框架 → 检查constitution → 调用/ops.mirrors
     → 备份当前源 → 测试TUNA可用性 → 生成switch_mirrors.sh
     → 执行切换 → apt update验证 → 报告结果

用户: "刚才的源切换有问题，帮我回滚"
AI:  读取备份记录 → 恢复 configs/backup/最新备份 → 验证 → 完成
```

**User Stories解读**: 描述的是**最终用户通过AI对话**完成的运维场景，而非开发者手动编写代码。

**Requirements解读**: 定义AI生成代码时必须遵守的功能约束和质量标准（幂等性、安全性、可回滚等）。

---

## Clarifications

### Session 2025-10-27

- Q: 工具应该提供什么样的用户界面？ → A: 纯命令行工具（CLI）
- Q: 工具应该允许用户自定义哪些配置选项？ → A: 设计目标为D，但为新手用户提供C选项的特殊模式
- Q: 工具应该如何处理需要特权的操作？ → A: 运行时始终需要管理员权限
- Q: 用户配置和系统状态应该如何保存？ → A: 本地JSON配置文件
- Q: 配置失败时应该提供什么样的恢复机制？ → A: 仅提供错误日志，用户手动修复

## User Scenarios & Testing *(mandatory)*

### User Story 1 - AI驱动的系统初始化 (Priority: P1) 🎯 MVP

**场景**: 小白用户首次使用国产桌面Linux（如Deepin），在Claude Code中通过自然语言或斜杠命令（`/ops.init`）触发系统初始化，AI自动完成完整的开发环境配置。

**AI执行流程**（用户无需编程知识）:
1. **系统检测** (实现FR-001/FR-002): 自动识别发行版（deepin/UOS/Kylin等）、包管理器（apt/dnf/zypper）、架构（x86_64/arm64）
2. **权限验证** (实现FR-014): 检查是否具有管理员权限，如不足则指导用户提权（如"请用sudo运行Claude Code"）
3. **软件源优化** (实现FR-003/FR-004):
   - 自动备份当前源配置（见备份策略）
   - 根据框架预置的镜像列表或用户指定，切换到国内镜像（TUNA/USTC）
   - 测试镜像可用性，失败则尝试备选镜像
4. **开发工具安装**:
   - 更新包索引（apt update/dnf check-update）
   - 安装基础工具（build-essential/Development Tools, git, curl, wget）
   - 安装并配置Miniconda，设置清华pip/conda镜像
   - 安装C++工具链（gcc, g++, cmake, gdb）
5. **可选配置**（根据系统类型）:
   - WSL/Ubuntu: 修改时区、配置代理、驱动识别
   - 国产系统: 跳过图形界面相关配置，仅命令行操作
6. **验证与报告**:
   - 验证所有工具安装成功（conda -V, gcc --version等）
   - 生成详细初始化报告（logs/init_YYYY-MM-DD.log）
   - 提供后续建议（如"现在可以运行 /ops.conda --action=check 验证Python环境"）

**Why this priority**: 这是AI框架的核心价值体现，让编程小白也能通过对话快速搭建专业开发环境。

**Independent Test**: 在干净的国产桌面发行版虚拟机中，通过Claude Code对话触发初始化，验证10分钟内完成且所有工具可用。

**Acceptance Scenarios**:

1. **Given** 用户在Deepin 23全新系统中启动Claude Code，**When** 用户说"帮我初始化开发环境"或运行`/ops.init`，**Then** AI自动完成10步初始化流程并生成验证报告
2. **Given** 初始化过程中网络中断，**When** 用户恢复网络后重新触发`/ops.init`，**Then** AI检测已完成的步骤，继续未完成的配置（幂等性）
3. **Given** 用户权限不足，**When** AI检测到需要root权限，**Then** 给出明确提示并暂停，等待用户提权后继续
4. **Given** TUNA镜像不可用，**When** AI测试镜像超时，**Then** 自动切换到USTC备选镜像并通知用户

---

### User Story 2 - 软件源管理与优化 (Priority: P2)

开发者需要快速切换到国内高速镜像源以提高软件下载速度，同时确保能够安全备份和回滚到原始配置，避免配置错误导致系统问题。

**Why this priority**: 软件源速度直接影响开发效率，而安全回滚功能保障了系统的稳定性，这是开发者日常使用中的核心痛点。

**Independent Test**: 可以在已有系统的环境下单独测试软件源切换功能，验证切换速度、源可用性和回滚功能的可靠性。

**Acceptance Scenarios**:

1. **Given** 系统使用默认官方软件源，**When** 选择切换到TUNA镜像源，**Then** 软件源配置在2分钟内完成且所有包管理器功能正常
2. **Given** 软件源配置出现错误，**When** 执行回滚操作，**Then** 系统在3分钟内恢复到原始安全配置

---

### User Story 3 - Python开发环境配置 (Priority: P3)

数据科学和Python开发者需要快速安装Miniconda并配置国内镜像源，以便高效地进行包管理和环境隔离。

**Why this priority**: Python是当前最流行的开发语言之一，特别是在数据科学领域，高效的环境管理对开发者至关重要。

**Independent Test**: 可以在已有系统上单独测试Python环境配置功能，验证Miniconda安装和pip/conda国内镜像配置的正确性。

**Acceptance Scenarios**:

1. **Given** 系统未安装Python环境管理工具，**When** 选择安装Miniconda并配置国内镜像，**Then** Miniconda在5分钟内安装完成且pip/conda使用国内镜像源
2. **Given** 系统已有Python环境，**When** 选择更新镜像配置，**Then** 现有环境不受影响且镜像配置成功更新

---

### User Story 4 - C/C++开发工具链配置 (Priority: P4)

系统开发者和C/C++程序员需要根据不同的包管理器（apt/dnf/zypper）自动安装完整的开发工具链，包括编译器、调试工具和构建系统。

**Why this priority**: C/C++开发是系统级开发的重要组成部分，不同发行版的包管理器差异需要智能化适配。

**Independent Test**: 可以在不同发行版上测试C/C++工具链安装功能，验证工具链完整性和包管理器适配的准确性。

**Acceptance Scenarios**:

1. **Given** 系统未安装C/C++开发工具，**When** 选择安装C/C++工具链，**Then** 完整的编译、调试和构建工具在8分钟内安装完成
2. **Given** 系统已安装部分开发工具，**When** 选择安装工具链，**Then** 现有工具不受影响且缺失工具被正确安装

---

### User Story 5 - 开发与安全工具安装 (Priority: P5)

开发者需要安装常用的系统监控和安全工具，如进程监控、文件管理器和病毒扫描工具，以提高开发效率和系统安全性。

**Why this priority**: 这些工具虽然不是核心开发环境，但对于提升开发体验和保障系统安全很重要。

**Independent Test**: 可以独立测试安全工具安装功能，验证常用工具的完整性和基本功能。

**Acceptance Scenarios**:

1. **Given** 系统缺少常用监控工具，**When** 选择安装开发工具包，**Then** top/htop/kill等工具在3分钟内安装完成
2. **Given** 系统安全防护不足，**When** 选择安装安全工具，**Then** ClamAV等安全工具安装完成并能正常进行病毒扫描

---

### User Story 6 - AI驱动的即时运维命令 (Priority: P2) 🤖 AI核心能力

**⚠️ 特殊说明**: 本用户故事与US1-US5不同，**它不需要预先编写脚本**，而是通过AI的自然语言理解能力**实时生成和执行**。这是Project Sentinel框架的核心差异化价值。

**场景**: 用户需要执行日常运维操作时，通过自然语言与AI对话，无需记忆复杂的Linux命令，AI基于框架约束（constitution.md）自动生成并执行对应的bash命令。

**典型对话场景**:
- **软件安装**: "帮我安装nginx" → AI执行 `apt install nginx -y` → 提供配置文件路径和systemctl命令
- **系统配置**: "把时区改成上海" → AI检测系统类型 → 执行timedatectl或提示图形界面操作（国产系统）
- **代理设置**: "设置HTTP代理为proxy.example.com:8080" → AI生成/etc/environment配置 → 备份并写入 → 提示生效方式
- **信息查询**: "查看CPU信息" / "磁盘空间还有多少" → AI执行lscpu/df命令 → 格式化输出人类可读结果
- **进程管理**: "杀掉占用8080端口的进程" → AI查找进程 → 显示详情 → 确认后执行kill
- **网络诊断**: "测试到baidu.com的网络" → AI执行ping/curl → 分析结果并给出建议

**AI执行原则**:
1. **危险操作二次确认**: 删除文件、kill进程、修改系统配置前展示预览并等待用户确认
2. **自动备份**: 修改配置文件前自动备份（遵循FR-003备份策略，详见Implementation Notes）
3. **环境感知**: 根据发行版类型和权限自动调整命令（如WSL vs 国产系统的时区设置差异）
4. **错误友好**: 命令失败时给出中文解释和解决建议，而非直接显示英文错误信息

**Why this priority**: 这是AI框架的差异化价值，让小白用户也能通过自然语言完成专业运维操作，无需学习Linux命令。

**Independent Test**: 在已配置系统中，通过自然语言执行10个常见运维操作（安装、配置、查询、诊断），验证AI生成命令的正确性和结果可读性。

**Implementation Note**: 此用户故事通过Phase 2 (Foundational) 的基础设施（T006-T012）+ AI的自然语言处理能力实现，无需单独Phase。AI会参考AI-GUIDE.md中的/ops.*命令模式生成代码。

**Acceptance Scenarios**:

1. **Given** 用户需要安装软件，**When** 用户说"帮我安装docker"，**Then** AI检测包管理器 → 执行安装 → 验证版本 → 提供后续使用建议
2. **Given** 用户需要修改系统配置，**When** 用户说"设置DNS为8.8.8.8"，**Then** AI备份/etc/resolv.conf → 写入配置 → 测试DNS解析 → 确认生效
3. **Given** 用户请求危险操作，**When** 用户说"删除/var/log下所有日志"，**Then** AI显示将删除的文件列表 → 等待"yes"确认 → 执行并记录日志
4. **Given** 用户在国产系统中请求图形化操作，**When** 用户说"修改显示器分辨率"，**Then** AI提示"该操作需通过Deepin控制中心->显示设置完成" → 提供图形界面路径

---

### Edge Cases

- 当网络连接不稳定时，如何确保配置过程的可靠性和数据完整性？
- 当系统磁盘空间不足时，如何优雅地处理并给出合适的错误提示？
- 当检测到不支持的国产发行版时，如何提供降级方案或用户指导？
- 在配置过程中遇到权限问题时，如何安全地处理并指导用户解决？

## Requirements *(mandatory)*

### Terminology & Definitions

**标准术语**: 为确保文档一致性，本项目采用以下标准术语：

- **新用户** (New User): 刚从Windows转到Linux的用户，对Linux命令行和系统管理缺乏经验，需要通过AI对话完成运维操作。测试时使用"全新虚拟机环境"模拟。
- **软件源** (Software Repository): 包管理器使用的软件包来源，包括官方源和镜像源。在配置文件和代码中使用"mirror"或"source"。
  - 镜像源: 软件源的镜像副本（如TUNA、USTC）
  - 官方源: 发行版官方维护的软件源
- **发行版** (Linux Distribution): 操作系统发行版（如deepin、UOS、Kylin）。在数据模型中使用`distribution`字段，避免使用"操作系统"或"OS类型"混淆。
- **工具链** (Toolchain): 完整的开发工具集合（编译器+调试器+构建工具）。具体组件可称为"编译器"(gcc/g++)、"调试器"(gdb)、"构建工具"(make/cmake)。

### Functional Requirements

- **FR-001**: 系统 MUST 能够自动识别主流国产桌面发行版（deepin 20+、UOS 20+、Kylin V10+、NeoKylin 7+）及其版本信息，同时支持Debian 10+、Ubuntu 18.04+、RHEL/CentOS/Alma/Rocky 7+
- **FR-002**: 系统 MUST 识别当前系统的包管理器类型（apt、dnf、zypper等）并据此选择合适的操作方式
- **FR-003**: 系统 MUST 提供安全的软件源备份功能，在切换前自动创建系统源配置的完整备份
- **FR-004**: 系统 MUST 支持切换到国内主流镜像源（TUNA、USTC）和官方源，并确保源的可用性
- **FR-005**: 系统 MUST 提供一键回滚功能，能够快速恢复到备份的原始配置状态
- **FR-006**: 系统 MUST 能够自动下载并安装Miniconda，配置国内pip和conda镜像源
- **FR-007**: 系统 MUST 根据包管理器类型自动安装完整的C/C++开发工具链（编译器、调试器、构建工具）
- **FR-008**: 系统 MUST 提供常用开发和监控工具的安装选项（top、htop、kill、ClamAV等）
- **FR-009**: 系统 MUST 在整个配置过程中提供实时进度显示和详细的日志记录
- **FR-010**: 系统 MUST 在检测到网络问题或配置错误时，提供清晰的错误信息和解决方案建议
- **FR-011**: 系统 MUST 支持离线模式，在无网络连接时能够基于本地缓存进行基本配置（基本配置包括：发行版检测、配置文件读写、日志记录，不包括镜像源切换和软件安装）
- **FR-012**: 系统 MUST 提供基于命令行界面（CLI）的交互方式，支持参数化配置和自动化脚本执行
- **FR-013**: 系统 MUST 支持安全模式和专家模式两种配置级别：
  - **安全模式**（默认）：允许开发环境配置（安装IDE、配置Python/C++工具链、切换镜像源）和基础用户配置（时区、语言、代理）
  - **专家模式**：需通过 `--unlock-expert` 标志手动解锁并二次确认（输入"I understand the risks"），解锁后允许系统级配置（修改内核参数、网络配置、防火墙规则、系统服务管理）
- **FR-014**: 系统 MUST 在启动时验证管理员权限，所有系统级配置操作都需要在管理员权限下执行
- **FR-015**: 系统 MUST 使用本地JSON配置文件存储用户配置和系统状态信息，支持配置的导入导出功能
- **FR-016**: 系统 MUST 在配置失败时提供详细的错误日志和手动修复指导，不自动执行回滚操作

### Implementation Notes

**错误码规范** (对应U1):
- 系统错误: 1-10 (如权限不足、磁盘空间不足)
- 网络错误: 11-20 (如连接超时、DNS解析失败)
- 包管理错误: 21-30 (如包不存在、依赖冲突)
- 配置错误: 31-40 (如JSON格式错误、配置文件缺失)
- 用户取消: 100 (用户主动取消操作)

**JSON数据模型** (对应U2):
详见 `data-model.md`，包含以下实体定义：
- SystemInfo: 系统信息检测结果
- MirrorConfig: 镜像源配置
- DevEnvironmentConfig: 开发环境配置
- PackageList: 安装包清单
- ConfigHistory: 配置历史记录

**命令接口规范** (对应U3):
AI生成代码时应参考 `AI-GUIDE.md` 中定义的 `/ops.*` 命令模式：
- /ops.init: 初始化项目结构
- /ops.detect: 系统检测
- /ops.mirrors: 镜像源管理
- /ops.conda: Python环境配置
- /ops.toolchain: 工具链安装
- /ops.sec.clamav: 安全工具管理

**备份策略** (对应U4):
- 命名格式: `backup_YYYYMMDD_HHMMSS_<原文件名>.bak`
- 存储位置: `configs/backup/`
- 保留策略: 保留最近5个备份，超过5个时自动清理最旧的
- 索引文件: `configs/backup/index.json` 记录所有备份的元数据

**性能时间预算** (对应U5, 支撑SC-001的10分钟目标):
- 系统检测: 30秒
- 软件源切换: 2分钟 (含测试和备份)
- 包索引更新: 1分钟
- Miniconda安装: 3分钟
- C/C++工具链安装: 2分钟
- 配置验证: 30秒
- 生成报告: 30秒
- 总计: 约9.5分钟 (留0.5分钟缓冲)

**技术实现约束**:
- 包管理器抽象层脚本（`scripts/package_manager.sh`）在被其他脚本以 `source` 方式引用时，必须保持无副作用：默认不解析外部传入的命令行参数，也不立即执行包管理动作，只暴露函数供调用。
- 该抽象层需要在非特权环境下提供安全降级机制：对于需要管理员权限的操作，报错应通过返回码和日志完成，避免直接 `exit` 终止调用者，以便测试和干运行模式能够继续执行。
- JSON 报告生成需保证输出是严格有效的 JSON，即使底层包管理器信息不可用也要返回 `"unknown"` 等安全占位值，并确保日志中的 ANSI 控制字符不会混入最终数据。

### Key Entities

- **开发环境配置**: 代表完整的开发环境状态，包含软件源配置、开发工具安装状态、环境变量设置等属性
  - `id` (string): 配置唯一标识
  - `version` (string): 配置版本号
  - `mirrorConfig` (object): 镜像源配置对象
  - `toolsInstalled` (array): 已安装工具列表
  - `condaPath` (string): Miniconda安装路径
  - `lastUpdated` (timestamp): 最后更新时间

- **系统信息**: 代表目标系统的特征信息，包括发行版类型、版本号、包管理器类型、硬件配置等
  - `osType` (string): 操作系统类型 (deepin/UOS/Kylin/NeoKylin/Ubuntu/RHEL等)
  - `osVersion` (string): 操作系统版本
  - `packageManager` (string): 包管理器类型 (apt/dnf/zypper)
  - `arch` (string): 系统架构 (x86_64/arm64)
  - `diskSpace` (number): 可用磁盘空间(GB)
  - `networkStatus` (boolean): 网络连接状态

- **镜像源配置**: 代表不同镜像源的配置信息，包含源地址、可用性状态、更新时间等属性
  - `sourceType` (string): 源类型 (tuna/ustc/offical)
  - `baseUrl` (string): 基础URL地址
  - `isEnabled` (boolean): 是否启用
  - `lastTested` (timestamp): 最后测试时间
  - `responseTime` (number): 响应时间(ms)
  - `backupPath` (string): 备份文件路径

- **安装包清单**: 代表需要安装的软件包列表，包含包名、依赖关系、安装状态等信息
  - `packageName` (string): 软件包名称
  - `version` (string): 软件包版本
  - `priority` (number): 安装优先级 (1-5)
  - `dependencies` (array): 依赖包列表
  - `installStatus` (string): 安装状态 (pending/installed/failed)
  - `installTime` (number): 安装耗时(秒)

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 90%的新用户（定义见Terminology）能够在10分钟内完成完整的开发环境配置
  - **测试方法**: 在10个全新虚拟机环境（包含deepin/UOS/Kylin/Ubuntu各2-3个）中，由无Linux经验的测试者通过AI对话完成初始化，测量成功率和时间
  - **成功标准**: 9/10次测试在10分钟内完成且所有工具（gcc/python/git）可用
- **SC-002**: 软件源切换操作在95%的情况下能在2分钟内完成，且切换后网络连接正常
  - **测试情况定义**: 包含不同发行版（deepin/Ubuntu/Kylin）、不同网络条件（校园网/家庭宽带/移动网络）、不同镜像选择（TUNA/USTC/阿里云）的组合测试
  - **成功标准**: 20次组合测试中至少19次在2分钟内完成且apt/dnf update成功
- **SC-003**: Python环境配置成功率超过98%，Miniconda和国内镜像配置正确无误
- **SC-004**: C/C++工具链安装完整率达到100%，所有必需工具都能正常使用
- **SC-005**: 回滚功能在99%的情况下能够成功恢复到原始状态，且不丢失用户数据
- **SC-006**: 用户对工具易用性的满意度评分达到4.5分以上（满分5分）- 通过可选的运行后简单问卷收集（见tasks.md T062）
- **SC-007**: 配置过程中出现的错误有90%能够被系统自动识别并提供解决方案
