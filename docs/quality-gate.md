# Quality Gate - 质量门禁执行流程说明文档

**版本**: 1.0.0
**最后更新**: 2025-01-30
**语言**: zh-CN
**项目**: Project Sentinel

---

## 概述

质量门禁（Quality Gate）是 Project Sentinel 项目的质量保证体系，确保所有代码变更在进入生产环境前达到预定的质量标准。本门禁体系结合了代码质量检查、测试覆盖率、安全性和合规性等多维度评估。

## 质量门禁目标

### 核心目标
- ✅ **代码质量**: 确保所有脚本通过静态分析和最佳实践检查
- ✅ **功能验证**: 保证所有功能通过单元测试和集成测试
- ✅ **安全性**: 消除安全漏洞和潜在风险
- ✅ **合规性**: 遵循项目宪法和开发规范
- ✅ **文档完整性**: 确保代码有完整的文档支持

### 质量门禁标准

| 检查项目 | 通过标准 | 说明 |
|---------|---------|------|
| **ShellCheck** | 100% 通过 | 所有脚本无静态分析错误 |
| **Bats 测试** | 覆盖率 ≥ 80% | 关键功能都有测试覆盖 |
| **文档完整性** | 完整度 ≥ 80% | 脚本和配置都有文档说明 |
| **宪法合规性** | 合规度 ≥ 90% | 符合幂等性、安全等宪法要求 |
| **安全性** | 安全问题 ≤ 5个 | 无严重安全漏洞 |
| **幂等性** | 幂等性 ≥ 80% | 脚本支持重复执行 |

## 质量门禁流程

### 1. 开发阶段质量检查

#### 1.1 代码编写规范
- **脚本模板**: 必须使用项目提供的脚本模板
- **错误处理**: 必须包含 `set -Eeuo pipefail` 错误处理
- **日志函数**: 必须包含标准日志函数
- **帮助文档**: 必须包含 `--help` 参数和使用说明

```bash
# 必需的脚本头部
#!/usr/bin/env bash
set -Eeuo pipefail

# 必需的日志函数
log_info() { echo "ℹ️  $1"; }
log_error() { echo "❌ $1" >&2; }
log_success() { echo "✅ $1"; }
```

#### 1.2 本地质量检查
开发者在提交代码前必须运行本地质量检查：

```bash
# 运行质量检查
./scripts/quality_check.sh --verbose

# 运行测试套件
./scripts/test_runner.sh --verbose

# 生成文档
./scripts/doc_generator.sh --all
```

### 2. 提交前质量门禁

#### 2.1 自动化检查
在 Git 提交前，建议配置 pre-commit 钩子：

```bash
#!/bin/bash
# .git/hooks/pre-commit

echo "🔍 运行质量门禁检查..."

# 运行 ShellCheck
if ! shellcheck scripts/*.sh; then
    echo "❌ ShellCheck 检查失败"
    exit 1
fi

# 运行基本测试
if ! bats tests/*.bats; then
    echo "❌ 测试执行失败"
    exit 1
fi

echo "✅ 质量检查通过，可以提交"
```

#### 2.2 手动检查清单
- [ ] 代码通过 ShellCheck 检查
- [ ] 所有相关测试通过
- [ ] 添加了适当的文档
- [ ] 遵循了项目模板和规范
- [ ] 代码经过同事代码审查

### 3. CI/CD 质量门禁

#### 3.1 CI 流水线配置
在 CI/CD 系统中配置质量门禁：

```yaml
# .github/workflows/quality-gate.yml
name: Quality Gate
on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]

jobs:
  quality-check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: 设置质量门禁环境
        run: |
          sudo apt update
          sudo apt install -y shellcheck bats jq
          chmod +x scripts/*.sh

      - name: 运行代码质量检查
        run: |
          ./scripts/quality_check.sh --verbose

      - name: 运行测试套件
        run: |
          ./scripts/test_runner.sh --verbose

      - name: 生成文档
        run: |
          ./scripts/doc_generator.sh --all

      - name: 检查质量门禁结果
        run: |
          if [[ $? -ne 0 ]]; then
            echo "❌ 质量门禁未通过"
            exit 1
          fi
```

#### 3.2 质量门禁失败处理
当质量门禁失败时：

1. **立即通知**: 通过邮件或聊天工具通知开发者
2. **问题定位**: 查看详细的错误报告
3. **修复问题**: 根据报告修复相应问题
4. **重新验证**: 修复后重新运行质量检查

### 4. 发布前质量门禁

#### 4.1 最终质量检查
在发布版本前，必须通过完整的质量门禁：

```bash
# 运行完整质量检查
./scripts/quality_check.sh --verbose --output release-quality-report.json

# 运行完整测试套件
./scripts/test_runner.sh --verbose --output release-test-report.json

# 生成发布文档
./scripts/doc_generator.sh --all --project --output-dir docs/release
```

#### 4.2 质量门禁报告
生成详细的质量门禁报告：

```json
{
  "quality_report": {
    "generated_at": "2025-01-30T10:30:00Z",
    "version": "1.0.0",
    "overall_status": "PASS",
    "checks": {
      "shellcheck": {
        "status": "PASS",
        "details": "所有 15 个脚本通过检查"
      },
      "bats_tests": {
        "status": "PASS",
        "coverage": "85%",
        "details": "通过 85/100 个测试"
      },
      "documentation": {
        "status": "PASS",
        "completeness": "90%",
        "details": "15 个脚本文档完整"
      },
      "conformance": {
        "status": "PASS",
        "compliance_rate": "95%",
        "details": "符合宪法要求"
      },
      "security": {
        "status": "PASS",
        "vulnerabilities": 2,
        "details": "发现 2 个低风险问题"
      },
      "idempotency": {
        "status": "PASS",
        "idempotent_rate": "88%",
        "details": "支持重复执行"
      }
    },
    "release_readiness": "READY"
  }
}
```

## 质量门禁工具使用指南

### 1. 质量检查工具 (quality_check.sh)

```bash
# 基本用法
./scripts/quality_check.sh

# 详细模式
./scripts/quality_check.sh --verbose

# 指定输出文件
./scripts/quality_check.sh --output quality-report.json

# 跳过特定检查
./scripts/quality_check.sh --no-security --no-documentation
```

**常用选项**:
- `--verbose, -v`: 详细输出模式
- `--dry-run, -n`: 干运行模式
- `--output`: 指定报告输出文件
- `--no-*`: 跳过特定检查项

### 2. 测试执行工具 (test_runner.sh)

```bash
# 运行所有测试
./scripts/test_runner.sh

# 并行执行测试
./scripts/test_runner.sh --jobs 4

# 仅运行特定类型测试
./scripts/test_runner.sh --no-performance

# 包含特定模式的测试
./scripts/test_runner.sh --include "cli"
```

**测试类型**:
- **烟雾测试**: 基本功能和文件完整性
- **单元测试**: Bats 框架的单个函数测试
- **集成测试**: 模块间集成和接口测试
- **性能测试**: 脚本执行时间和资源使用

### 3. 文档生成工具 (doc_generator.sh)

```bash
# 为所有脚本生成文档
./scripts/doc_generator.sh --all

# 生成项目概览
./scripts/doc_generator.sh --project

# 为特定脚本生成文档
./scripts/doc_generator.sh scripts/bootstrap.sh
```

## 质量门禁维护

### 1. 定期审查
- **每周审查**: 检查质量门禁的有效性
- **每月更新**: 根据项目发展调整检查标准
- **版本发布**: 为每个版本创建质量报告

### 2. 质量指标跟踪
建立质量指标跟踪系统：

```bash
# 生成质量趋势报告
./scripts/quality_check.sh --output trend-report-$(date +%Y%m%d).json

# 跟踪测试覆盖率
./scripts/test_runner.sh --output coverage-report.json

# 生成质量仪表板数据
./scripts/doc_generator.sh --project --output-dir docs/dashboard
```

### 3. 持续改进
- **收集反馈**: 从开发者收集质量门禁使用反馈
- **优化工具**: 根据反馈改进检查工具
- **更新标准**: 根据最佳实践更新检查标准

## 故障排除

### 常见问题及解决方案

#### Q1: ShellCheck 检查失败
**问题**: 脚本存在静态分析错误
**解决方案**:
1. 根据错误信息修复代码
2. 添加适当的忽略注释（如果合理）
3. 参考 .shellcheckrc 配置

#### Q2: 测试覆盖率不足
**问题**: 测试覆盖度低于 80%
**解决方案**:
1. 为未测试的功能添加 Bats 测试
2. 参考 tests/template.bats 模板
3. 运行 `bats --coverage` 检查覆盖度

#### Q3: 许门禁失败
**问题**: 脚本不符合宪法要求
**解决方案**:
1. 检查是否包含错误处理
2. 确保支持 `source` 而不执行
3. 添加适当的日志函数

#### Q4: 文档生成失败
**问题**: 脚本缺少必要的注释和文档
**解决方案**:
1. 为函数添加注释
2. 确保包含帮助信息
3. 参考现有脚本的文档格式

### 技术支持
- **文档问题**: 参考本质量门禁文档
- **工具问题**: 查看脚本的 `--help` 信息
- **配置问题**: 检查 .shellcheckrc 和相关配置
- **开发问题**: 联系项目维护者

## 附录

### A. 质量门禁检查清单

| 检查项 | 标准 | 工具 | 频率 |
|-------|------|------|------|
| 代码格式 | ShellCheck 通过 | shellcheck | 提交前 |
| 静态分析 | 无严重错误 | quality_check.sh | CI/CD |
| 单元测试 | 覆盖率 ≥ 80% | test_runner.sh | CI/CD |
| 集成测试 | 关键路径通过 | test_runner.sh | CI/CD |
| 安全检查 | 无高危漏洞 | quality_check.sh | CI/CD |
| 文档完整性 | 完整度 ≥ 80% | doc_generator.sh | CI/CD |
| 宪法合规 | 合规度 ≥ 90% | quality_check.sh | CI/CD |

### B. 相关资源

- [ShellCheck 官方文档](https://www.shellcheck.net/)
- [Bats-core 官方文档](https://github.com/bats-core/bats-core)
- [Project Sentinel 项目仓库](https://github.com/your-repo/project-sentinel)
- [质量门禁最佳实践](https://www.atlassian.com/continuous-delivery/software-quality-gates)

---

**© 2025 Project Sentinel. 保留所有权利。**
**文档版本: 1.0.0**
**最后更新: 2025-01-30**