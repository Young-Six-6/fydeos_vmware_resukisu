# 脚本索引

## 构建

- `install-clang-r536225.sh`：从固定 Android 官方提交下载安装工具链，校验已有目录和新下载的关键编译器文件。
- `prepare-build-tree-from-upstream.sh`：从 ChromiumOS 原始提交开始，获取固定 OpenFyde 原始资料，应用 6.12 移植补丁，再准备 ReSukiSU/SUSFS。
- `check-openfyde-inputs.py`：核对克隆的 OpenFyde 提交与 13 份原始补丁哈希。
- `prepare-build-tree.sh`：离线路径；从随包 bundle 创建新源码树，补回漏收的上游文件，再准备 r5。两种准备脚本均拒绝覆盖同名构建目录。
- `finish-prepare-build-tree.sh`：完成 r5 完整补丁、原厂到 r5 配置差异及构建脚本安装；由两种准备流程调用。
- `diff-vmware-config.py`：按配置符号比较两份 config，区分缺失项和禁用项。
- `export-platform-patches.sh`：从固定 ChromiumOS 和历史快照的 commit tree 重新导出两份平台补丁，不修改源仓库。
- `build-vmware-resukisu-susfs-v5.sh`：检查源码基线、KSU 提交数和补丁后，编译 kernel 与 modules；固定 commit、`#26` 与构建时间。历史构建脚本见 `audit/build-vmware-resukisu-susfs-v5-original.sh`。

## 客机部署和复验

- `upload-vmware-r5-artifacts.py`：通过随包 `_dev.py` 上传固定的内核镜像、模块包和 appid 检查脚本；不执行安装。
- `deploy-vmware-resukisu.sh`：校验后安装模块并更新活动 A 槽；需要已上传的内核和模块文件。
- `preflight-vmware-r5.sh`：首次部署前只读检查 FydeOS 内核版本、A/B 槽哈希和原模块目录；不符合 r5 基线时停止。`deploy-vmware-resukisu.sh` 会再次独立检查。
- `ksu-userspace-hook.sh`：安装 ARC 启动后的 ksud 生命周期 Upstart job。
- `verify-pre-reboot.sh`、`verify-post-reboot-manager.sh`：分别检查重启前槽位/模块与重启后内核、Manager、ARC 状态。
- `reboot-vmware-guest.sh`：延迟触发一次客机重启。
- `sudo-guest.py`：通过根目录的 `_dev.py` SSH 助手执行客机脚本；先按用户手册输入 VM IP 和密码。自定义助手可用 `VMWARE_SSH_HELPER` 指定。

## Manager 修复与诊断

- `install-lsposed-manager.sh`：`--status` / `--install` / `--rollback` / `--record-originally-absent`。
- `verify-lsposed-manager-after-reboot.sh`：重放模块 action 并记录前台 Activity、进程和日志。
- `fix-lsposed-manager-launch.sh`：失败的 Zygisk Next memory-type 假设试验，保留为审计材料；不要运行 `--apply`。
- `diagnose-lsposed-manager.sh`、`inspect-lsposed-*.sh`、`inspect-zygisknext-policy.sh`、`probe-arc-python.sh`：诊断或准备辅助脚本；profile 检查动态查询 UID。历史诊断输出见 `audit/lsposed/`。
- `appid-check-resukisu-r5.py`：查询内核 ReSukiSU manager appid 与 KSU GET_INFO flags。
- `lsposed-manager-profile.py`：只读查询 ReSukiSU 应用配置，由 `inspect-lsposed-profiles.sh` 传入当前应用 UID。

安装时按 [用户手册](../USER-MANUAL.md) 的顺序执行。`audit/` 供查阅历史操作与验证结果。
