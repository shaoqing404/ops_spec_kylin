---
description: Synchronize and generate documentation from script comments and usage examples to ops-cookbook.md.
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 自动汇总所有脚本的注释和用法, 生成统一的运维手册

**Usage**:
```
/ops.docs.sync [--format=markdown|html] [--output=<file>] [--incremental] [--dry-run]
```

**参数**:
- `--format`: 输出格式 (markdown/html, 默认 markdown)
- `--output`: 输出文件路径 (默认 docs/ops-cookbook.md)
- `--incremental`: 增量更新 (仅更新变更的脚本)
- `--dry-run`: 仅显示将要生成的章节, 不写入文件

**先决条件**: 无 (纯文档生成, 无需权限)

**步骤**:

1. **扫描脚本文件**:
   - 遍历 scripts/ 目录下所有 .sh 文件
   - 读取每个脚本的头部注释块
   - 提取以下信息:
     - 脚本用途 (Purpose)
     - 使用方法 (Usage)
     - 参数说明 (Parameters)
     - 示例命令 (Examples)

2. **解析注释格式**:
   ```bash
   #!/usr/bin/env bash
   # Project Sentinel: 脚本名称
   # 简短描述
   #
   # Usage: script.sh [OPTIONS]
   # Options:
   #   --flag    说明
   #
   # Example:
   #   ./script.sh --flag value
   ```

3. **章节分类**:
   - **基础设施**: common.sh, logging.sh, error_handler.sh
   - **系统检测**: distro_detect.sh, system_detect.sh
   - **镜像源管理**: mirror_probe.sh, switch_mirrors.sh
   - **环境配置**: python_env.sh, cpp_toolchain.sh
   - **监控与安全**: monitoring.sh, clamav_setup.sh
   - **工具脚本**: backup_manager.sh, package_manager.sh

4. **生成 Markdown 文档**:
   ```markdown
   # Project Sentinel 运维手册

   ## 1. 基础设施脚本
   ### 1.1 common.sh - 公共函数库
   **用途**: 提供跨脚本的通用工具函数
   **使用**: source scripts/common.sh
   **主要函数**:
   - is_root(): 检查是否为 root 用户
   - safe_execute(): 安全执行命令
   ...
   ```

5. **增量更新 (--incremental)**:
   - 读取现有文档的时间戳
   - 仅更新自上次同步后修改的脚本
   - 保留手动添加的内容

6. **交叉引用**:
   - 自动添加脚本间依赖关系
   - 生成目录索引
   - 添加快速跳转链接

**输出示例**:
```json
{
  "status": "success",
  "scripts_scanned": 48,
  "chapters_generated": 6,
  "output_file": "docs/ops-cookbook.md",
  "file_size_kb": 125,
  "updated_scripts": [
    "scripts/bootstrap.sh",
    "scripts/mirror_probe.sh"
  ],
  "timestamp": "2025-10-31T10:30:00Z"
}
```

**生成的文档结构** (docs/ops-cookbook.md):
```markdown
# Project Sentinel 运维手册

**生成时间**: 2025-10-31 10:30:00
**脚本数量**: 48 个
**最后更新**: bootstrap.sh, mirror_probe.sh

---

## 目录
1. [基础设施脚本](#基础设施脚本)
2. [系统检测脚本](#系统检测脚本)
3. [镜像源管理](#镜像源管理)
4. [环境配置](#环境配置)
5. [监控与安全](#监控与安全)
6. [工具脚本](#工具脚本)

---

## 1. 基础设施脚本

### 1.1 common.sh - 公共函数库
**位置**: scripts/common.sh
**用途**: 提供跨脚本的通用工具函数
**依赖**: 无

**主要函数**:
- `is_root()`: 检查当前用户是否为 root
- `safe_execute()`: 安全执行命令并记录日志
- `retry()`: 重试机制
...
```

**质量要求**:
- 自动识别脚本注释格式
- 保持文档结构一致性
- 支持中英文混排
- 生成目录索引

**安全**:
- 仅读取脚本, 不执行
- 不修改源脚本文件
- 保留文档手动编辑内容

**产物**:
- 运维手册: docs/ops-cookbook.md
- HTML 版本: docs/ops-cookbook.html (--format=html)
- 生成日志: logs/docs_sync.log

**示例**:
```bash
# 生成完整手册
/ops.docs.sync

# 增量更新 (仅更新变更脚本)
/ops.docs.sync --incremental

# 生成 HTML 版本
/ops.docs.sync --format=html --output=docs/ops-cookbook.html

# 预览将要生成的章节
/ops.docs.sync --dry-run
```

**对应脚本**: scripts/doc_generator.sh

**集成触发**:
- 每次脚本修改后自动触发
- Git pre-commit hook 集成
- CI/CD 流程中自动生成
