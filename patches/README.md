# 补丁使用说明

## 应用顺序

| 起点 | 第一步 | 第二步 |
|---|---|---|
| ChromiumOS `b4e10020...` | `chromeos-to-fydeos-vmware.patch`（`--index`） | `vmware-kernel-working-tree.patch` |
| 随包 kernel bundle `d80fc0bb...` | `restore-upstream-source-files.patch`（`--index`） | `vmware-kernel-working-tree.patch` |
| ReSukiSU `8770c7e3...`，完整历史 | `vmware-resukisu-working-tree.patch` | — |
| 内核目录 `.config`，复制原厂 `configs/device.config` 后 | `configs/device-to-r5.patch` | — |

两条内核路径的第一步之后得到相同源码树。准备脚本会按顺序应用，无需额外叠加补丁。完整命令见 [构建指南](../BUILD-GUIDE.md)。

## 移植来源

`chromeos-to-fydeos-vmware.patch` 覆盖 OpenFyde 的 6.1/6.6 补丁向前移植、VMware 平台修改、ARC BPF/quota2 namespace 和历史 KSU 接入。`restore-upstream-source-files.patch` 补回旧 bundle 漏收的 51 个原始文件。详细来源与适配在 [源码移植说明](../SOURCE-PORTING.md)。

`openfyde-originals/` 保存 13 份原始补丁及 `sources.json`（仓库、固定提交、精确路径、哈希）。它们用于来源审阅，不能再应用到完成移植的树。

## r5 单项审阅补丁

- `vmware-resukisu-inline-v2.patch`：VMware exec hook 和 ARC reboot 白名单。
- `vmware-resukisu-namespace-uid.patch`：ARC user namespace 的 manager UID/EUID。
- `vmware-resukisu-manager-appid.patch`：invalid appid sentinel 类型修正。
- `vmware-resukisu-root-namespace.patch`：root profile UID/GID/groups 映射。

四份单项补丁已包含在两份 r5 完整工作树补丁中，供代码审阅和构建脚本的反向应用检查使用。完整补丁之后再次应用它们会造成重复修改。
