# Project Sentinel — kat-coder AI 挑战赛条目

Project Sentinel 是一个面向国产 Linux 桌面发行版的 AI 引导式运维框架。本仓库包含规范文档、脚本工具、测试用例以及针对离线/安全/幂等场景的增强能力，旨在帮助自动化代理（如 Claude Code、kat-coder Pro）安全地搭建开发环境。

## 参赛信息与协议说明

- 本项目已参与 **kat-coder AI 挑战赛**。  
- 当开源协议与赛事条款出现冲突时，请以赛事条款为准（“排除此赛事”）。日后若在其他项目中复用代码，请再次确认遵循相应的开源许可。

## 仓库结构速览

| 目录/脚本 | 说明 |
| --- | --- |
| `specs/` | 需求、计划、任务拆解等权威文档 |
| `scripts/` | 核心自动化脚本（初始化、监控、安全、离线等） |
| `configs/` | 包清单、镜像配置、状态文件等数据资产 |
| `tests/` | bats 测试、测试助手（bats-support / bats-assert） |
| `docs/` | 用户指南、离线说明等补充文档 |
| `logs/` | 运行时生成的日志（默认不纳入版本控制，按需求采集） |

## 使用说明（简要）

1. 克隆仓库后切换到 `001-dev-env-setup` 或合并后的主分支。  
2. `scripts/bootstrap.sh --dry-run` 可对完整初始化流程进行彩排，检测依赖和配置。  
3. 针对特定场景，可分别运行：
   - `scripts/mode_switcher.sh --status` 查看当前模式（safe/expert）。  
   - `scripts/offline_detector.sh --json` 判断是否需要离线模式。  
   - `scripts/monitoring.sh --install --dry-run` / `scripts/clamav_setup.sh --install --dry-run` 安全验证监控、杀毒工具安装流程。  
   - `scripts/backup_verifier.sh --verify` 对备份归档做可靠性检查。  
4. `bats tests` 目录下提供关键路径的自动化测试，建议在 CI 或 VM 中执行全量回归。

## 待补充：在 Claude Code 中使用 kat-coder Pro v1

> _请在此处添加如何在 Claude Code 环境下加载/调用 kat-coder Pro v1 模型的具体说明、命令或截图。_

## 待补充：基于 SPEC 的构建流水账/心得

> _请在此处记录从 SPEC 启动、规划、实现到验收的关键步骤、心得总结或复盘要点，方便日后复用经验。_

---

如需了解更多细节，请参考 `docs/offline-guide.md`、`specs/001-dev-env-setup/quickstart.md` 与 `specs/001-dev-env-setup/plan.md`。若要在 GitHub Pages 上展示静态文档，可在下节“GitHub Pages 发布说明”中查看配置提示。
