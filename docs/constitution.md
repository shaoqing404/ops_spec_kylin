# Project Sentinel Constitution

## Project Overview

**Project**: Project Sentinel (Desktop-first, Server-ready)
**Type**: AI Programming Framework for Linux System Operations
**Target Users**: Chinese desktop developers (deepin/UOS/Kylin/NeoKylin) and Linux enthusiasts
**Core Value**: Enable natural language interaction with professional Linux operations through AI agents

## Principles

### User Profile
- **Primary**: Desktop developers on Chinese Linux distributions (deepin 23+, UOS, Kylin, NeoKylin)
- **Secondary**: Server administrators requiring desktop-like tooling
- **Accessibility**: Support absolute beginners with zero command-line knowledge
- **Expert Mode**: Advanced features unlockable for experienced users

### Distribution Coverage
- **Chinese**: deepin, UnionTech OS (UOS), Kylin Desktop, NeoKylin
- **International**: Debian 11+, Ubuntu 20+, RHEL 8+/CentOS Stream, AlmaLinux, Rocky Linux, openSUSE
- **Architecture**: x86_64, arm64/aarch64 (with fallback support)

### Offline Priority & Mirror First
- **Backup First**: All configuration changes require backup before execution
- **Mirror Testing**: Always test mirror reachability before switching
- **Domestic Mirrors**: Default to TUNA/USTC mirrors for Chinese users
- **Offline Strategy**: Provide offline package cache and fallback when network unavailable
- **Rollback**: All destructive operations must be reversible with single command

### Idempotency & Safety
- **Safe Repeats**: Any operation can be executed multiple times without side effects
- **Dry-run Support**: All dangerous operations provide `--dry-run` analysis mode
- **Force Required**: Destructive actions require explicit `--force` parameter
- **State Detection**: Check current state before attempting changes
- **Partial Success**: Continue operation on non-critical failures, but report

### Observability & Logging
- **Structured Output**: All operations produce machine-readable logs in `logs/`
- **Human Readable**: Summary logs with timing and success/failure indicators
- **Audit Trail**: All operations logged with timestamp, command, result, and user intent
- **Progress Indication**: Long operations provide progress updates every 10-30 seconds

### Security
- **Least Privilege**: Require minimal permissions needed for operation
- **Root Verification**: Escalate to root only when absolutely necessary, always verify intent
- **GPG Verification**: Verify signatures on repos, packages, and external scripts
- **Source Trust**: Reject untrusted repositories and package sources
- **Network Safety**: Verify mirror connectivity before depending on it
- **ClamAV Integration**: Example virus scanning available and encouraged

### Quality Gates
- **Shellcheck**: All Bash scripts pass shellcheck with zero errors
- **Function Documentation**: Every exported function has complete documentation
- **Error Codes**: Standardized error codes with meaningful messages in Chinese and English
- **Testability**: All operations support automated testing (when test infrastructure present)

### Documentation as Output
- **Automatic Updates**: Every script and operation auto-updates `docs/ops-cookbook.md`
- **Usage Examples**: All commands include multiple usage scenarios and edge cases
- **Rollback Instructions**: Every modification documents how to revert
- **Known Issues**: Document limitations and workarounds for each distribution

## Output Conventions

### Directory Structure
```
scripts/        # Executable scripts (Bash 5.0+ POSIX compatible)
configs/        # Configuration files and automated backups
configs/backup/ # Timestamped backups of system state
docs/           # Documentation and generated reports
logs/           # Runtime logs and execution records
```

### Naming Conventions
- **Scripts**: `verb_noun.sh` (e.g., `install_packages.sh`, `detect_distribution.sh`)
- **Configs**: `noun_type.conf` or `noun_type.json` (e.g., `pip.conf`, `conda_env.json`)
- **Logs**: `operation_timestamp.log` (e.g., `mirror_probe_20251028.log`)
- **Backups**: `backup_description_timestamp/` (e.g., `sysconfig_pre_init_20251028/`)

### Script Standards
- **Shebang**: `#!/usr/bin/env bash`
- **Safety**: `set -Eeuo pipefail` in all executable scripts
- **Error Handling**: `trap ... ERR` with proper error exit functions
- **Logging**: Consistent log levels (debug/info/warning/error/success)
- **Comments**: English comments for maintainability, Chinese user messages

### JSON Output
- **Timestamp**: `generated_at: "YYYY-MM-DDTHH:MM:SSZ"` in UTC
- **Structure**: Consistent `{"report": {...}, "metadata": {...}}` wrappers
- **Null Safety**: Never output `null` values, use `"unknown"` or default values
- **Path Safety**: Escape special characters in file paths

## Risk Rules

### Distribution-Specific Constraints
- **Chinese Distros**: Avoid modifications that conflict with Unity desktop integration
- **WSL**: Detect WSL environment and adapt commands accordingly (no systemd, special file permissions)
- **Minimal Systems**: Detect minimal installs and provide offline package fallback
- **Network Restrictions**: In closed networks, prioritize offline first, mirror second

### Operation Safety
- **Source Changes**: Must have verified backup and test phase before production switch
- **Root Operations**: Require either dry-run confirmation or explicit force parameter
- **Package Conflicts**: Detect and warn about potential package conflicts before installation
- **Disk Space**: Verify adequate space before large operations (>500MB)

### AI Agent Constraints
- **Command Verification**: AI agents must understand command safety before execution
- **Context Preservation**: Maintain understanding of previous operations in session
- **User Confirmation**: Dangerous or irreversible operations require user confirmation
- **Fallback Planning**: AI agents must have plan B for failed operations

### Error Handling
- **Meaningful Messages**: All errors include actionable remediation steps
- **Graceful Degradation**: Continue with best-effort when non-critical components fail
- **Recovery Hints**: Provide clear path to restore from backup or retry operation
- **Escalation**: Clear cases when human intervention is required

## Evolution Guidelines

### Versioning
- **Backward Compatibility**: Maintain compatibility with existing Claude Code workflows
- **Incremental Improvements**: Add features without breaking existing operations
- **Deprecation**: Clearly mark deprecated commands with migration path

### Distribution Expansion
- **Testing Requirement**: New distributions require successful test on real hardware or VM
- **Documentation**: New distribution support requires complete documentation update
- **Community Validation**: New features validated by community of target distribution users

### Community Contributions
- **Review Process**: All contributions reviewed for safety and compatibility
- **Testing**: Contributions must include test cases or demonstration of safety
- **Documentation**: Code changes require corresponding documentation updates

This constitution serves as the ultimate authority for Project Sentinel development. All technical decisions, feature additions, and operational procedures must align with these principles. Deviations require explicit justification and community approval.

---

*Last Updated: 2025-10-28*
*Next Review: 2025-11-28 (monthly increment)*