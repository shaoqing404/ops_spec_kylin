# Phase 1: Data Model

## Entity Definitions

### 系统信息 (SystemInfo)

**描述**: 表示目标系统的特征信息，用于发行版识别和适配

**属性**:
- `id` (UUID): 系统唯一标识
- `distribution` (String): 发行版名称 (deepin, uos, kylin, neokylin, ubuntu, debian, centos, rocky等)
- `version` (String): 发行版版本号
- `codename` (String): 发行版代号
- `package_manager` (String): 包管理器类型 (apt, dnf, yum, zypper)
- `architecture` (String): 系统架构 (x86_64, arm64, aarch64)
- `kernel_version` (String): 内核版本
- `detected_at` (Timestamp): 检测时间戳

**约束**:
- `distribution` 必须为支持的发行版之一
- `package_manager` 必须与发行版兼容
- `architecture` 必须为有效架构类型

### 镜像源配置 (MirrorConfig)

**描述**: 代表不同镜像源的配置信息，包含源地址和可用性状态

**属性**:
- `id` (UUID): 配置唯一标识
- `name` (String): 镜像源名称 (tuna, ustc, official, aliyun, huawei)
- `type` (String): 源类型 (main, security, updates, backports)
- `url` (String): 镜像URL模板
- `distribution` (String): 适用的发行版
- `status` (Enum): 状态 (active, inactive, testing, failed)
- `test_result` (String): 最近测试结果 (success, timeout, unreachable)
- `test_timestamp` (Timestamp): 测试时间戳
- `priority` (Integer): 优先级 (1-10, 数值越大优先级越高)
- `gpg_key` (String): GPG公钥ID
- `enabled` (Boolean): 是否启用

**约束**:
- `url` 必须包含有效的URL格式
- `priority` 必须在1-10范围内
- `status` 和 `test_result` 必须与实际测试结果一致

### 开发环境配置 (DevEnvironmentConfig)

**描述**: 代表完整的开发环境状态，包含所有配置的集合

**属性**:
- `id` (UUID): 配置唯一标识
- `name` (String): 配置名称 (default, minimal, full, expert)
- `description` (String): 配置描述
- `mirror_config_id` (UUID): 关联的镜像源配置ID
- `conda_enabled` (Boolean): 是否启用Miniconda安装
- `conda_mirror` (String): conda镜像源
- `pip_mirror` (String): pip镜像源
- `toolchain_enabled` (Boolean): 是否启用工具链安装
- `toolchain_packages` (Array): 工具链包列表
- `monitoring_tools` (Array): 监控工具列表
- `security_tools` (Array): 安全工具列表
- `mode` (Enum): 模式 (safe, expert)
- `created_at` (Timestamp): 创建时间
- `updated_at` (Timestamp): 更新时间

**约束**:
- `mode` 必须为 safe 或 expert
- `mirror_config_id` 必须引用有效的镜像配置
- `toolchain_packages` 必须包含必需的开发工具

### 安装包清单 (PackageList)

**描述**: 代表需要安装的软件包列表，包含包名、依赖关系和安装状态

**属性**:
- `id` (UUID): 清单唯一标识
- `name` (String): 清单名称 (python-tools, cpp-toolchain, monitoring, security)
- `version` (String): 清单版本
- `packages` (Array): 包信息数组
  - `package_name` (String): 包名
  - `package_manager` (String): 适用的包管理器
  - `version_constraint` (String): 版本约束
  - `dependencies` (Array): 依赖包列表
  - `category` (String): 分类 (required, optional, recommended)
- `distribution_specific` (Boolean): 是否为发行版特定
- `distribution_target` (String): 目标发行版 (可选)
- `created_at` (Timestamp): 创建时间

### 配置历史 (ConfigHistory)

**描述**: 记录配置变更的历史，支持回滚和审计

**属性**:
- `id` (UUID): 历史记录唯一标识
- `config_id` (UUID): 关联的配置ID
- `action` (Enum): 操作类型 (create, update, backup, restore, install, remove)
- `snapshot_before` (JSON): 操作前快照
- `snapshot_after` (JSON): 操作后快照
- `status` (Enum): 状态 (success, failed, partial)
- `error_message` (String): 错误信息 (可选)
- `executed_by` (String): 执行用户
- `executed_at` (Timestamp): 执行时间
- `rollback_available` (Boolean): 是否支持回滚

## 关系图

```mermaid
graph LR
    A[SystemInfo] --> B[MirrorConfig]
    A --> C[DevEnvironmentConfig]
    C --> D[PackageList]
    C --> E[ConfigHistory]
    B --> E
    D --> E
```

## 状态转换

### 镜像源配置状态机

```mermaid
stateDiagram-v2
    [*] --> inactive
    inactive --> testing : test_mirror
    testing --> active : test_success
    testing --> failed : test_failed
    active --> inactive : disable
    failed --> testing : retry_test
```

### 开发环境配置模式

```mermaid
stateDiagram-v2
    safe --> expert : unlock_expert_mode
    expert --> safe : lock_safe_mode
```

## 验证规则

### 系统兼容性验证
- 发行版必须在支持列表中
- 包管理器必须与发行版匹配
- 架构必须被支持

### 镜像源验证
- URL格式必须正确
- 必须通过连通性测试
- GPG密钥必须有效

### 配置一致性验证
- 安全模式下不能配置系统级更改
- 专家模式需要显式解锁
- 包依赖关系必须满足

## 数据持久化策略

- **JSON配置文件**: 存储用户配置和系统状态
- **日志文件**: 记录操作历史和错误信息
- **备份目录**: 保存系统配置的备份快照
- **缓存目录**: 存储离线包和临时文件

## 备份与恢复

### 配置备份
- 自动备份时机：源切换前、工具链安装前
- 备份内容：系统配置文件、环境变量、包列表
- 保留策略：保留最近5个备份版本

### 恢复机制
- 快速回滚：基于备份的完整恢复
- 部分恢复：选择性恢复特定配置
- 验证机制：恢复后验证系统状态