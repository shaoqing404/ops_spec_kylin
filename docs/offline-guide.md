# Project Sentinel 离线安装策略指南

本指南介绍如何在受限或无网络环境下使用 Project Sentinel 完成开发环境的初始化与维护。

## 目录

- [准备工作](#准备工作)
- [离线模式检测](#离线模式检测)
- [本地镜像源配置](#本地镜像源配置)
- [离线包缓存结构](#离线包缓存结构)
- [操作流程](#操作流程)
- [常见问题](#常见问题)

## 准备工作

1. **下载离线包**  
   根据目标发行版预先使用 `apt download` / `dnf download` / `zypper download` 等命令获取所需的包并存放到可移动介质。

2. **导出脚本与配置**  
   将 `scripts/`, `configs/`, `docs/` 等目录拷贝到离线环境。  
   推荐同步 `configs/mirrors/local.json` 与 `configs/offline/` 下的缓存目录结构。

3. **验证完整性**  
   在在线环境生成校验和（如 `sha256sum`），离线环境导入后再次校验确保数据未损坏。

## 离线模式检测

使用 `scripts/offline_detector.sh` 可快速判断当前是否处于离线或弱网络状态：

```bash
./scripts/offline_detector.sh --json
```

脚本会测试多组目标（公共 DNS、主流镜像站、公司内部地址），并输出结构化的 JSON 结果，便于自动化流程判断是否切换到离线模式。

## 本地镜像源配置

`configs/mirrors/local.json` 记录了本地仓库/镜像的挂载路径。  
在切换软件源时，可结合 `scripts/mode_switcher.sh` 和 `scripts/switch_mirrors.sh --profile local` 使用，确保包管理器指向离线资源。

## 离线包缓存结构

默认离线缓存位于 `configs/offline/`，建议按如下结构组织：

```
configs/offline/
├── debian/
│   ├── pool/
│   └── Packages.gz
├── redhat/
│   ├── BaseOS/
│   └── AppStream/
└── suse/
    └── repo/
```

可在离线环境通过 `scripts/config_import_export.sh` 导出/导入配置，保持多台机器的缓存结构一致。

## 操作流程

1. 执行 `./scripts/offline_detector.sh` 判断网络状态。  
2. 如处于离线状态，运行：

   ```bash
   ./scripts/mode_switcher.sh --mode safe
   ./scripts/switch_mirrors.sh --mirror local --no-test
   ```

3. 使用 `./scripts/bootstrap.sh --offline --dry-run` 验证流程无误后，再去掉 `--dry-run` 正式执行。  
4. 安装结束后，可运行 `./scripts/tool_validation.sh --category monitoring --category security` 确认关键工具已就绪。

## 常见问题

- **如何刷新离线缓存？**  
  在在线环境执行 `./scripts/config_import_export.sh export /etc/apt/sources.list json ./offline-snapshot.json`，离线端使用 `import` 恢复。

- **如何检查镜像可用性？**  
  `./scripts/mirror_probe.sh --mirror local --test-all` 会验证本地仓库的可达性。

- **Fail2ban/ClamAV 更新怎么办？**  
  可在在线机器运行 `freshclam --datadir ./offline-clamav`，将生成的定义文件同步到离线环境，再执行 `./scripts/clamav_setup.sh --update --definitions ./offline-clamav`.

---

如需更多离线自动化示例，请参考 `docs/ops-cookbook.md` 中 “离线模式” 章节，或联系项目维护者提交改进建议。***
