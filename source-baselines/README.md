# 固定源码基线

- `kernel-vmware.bundle` 固定于 `d80fc0bb6917f7889026fb7e4cea2e9e4de982f3`。这是已移植的 FydeOS VMware 内核根快照，原始 ChromiumOS 来源为 `b4e10020ba49ded48a0e34144c5eb2fbc813cc2b`。bundle 中已有 OpenFyde 和历史 KSU 接入。分卷压缩，你需要先解压
- 旧快照漏收的 51 个上游源文件由 `patches/restore-upstream-source-files.patch` 补齐。不能仅克隆此 bundle 就假定源码完整；使用更新后的 `scripts/prepare-build-tree.sh`。
- `ReSukiSU.bundle` 固定于 `8770c7e324a22895703c4916b8a16520e0b81c79`，来自 `https://github.com/ReSukiSU/ReSukiSU`，保留该提交的完整历史（4503 个提交）。
- 以上均未包含 r5 完整工作树补丁；准备脚本应用内核补丁、ReSukiSU 补丁及配置差异后才得到 r5 源码。
- 从官方 ChromiumOS 仓库开始的流程使用 `scripts/prepare-build-tree-from-upstream.sh`；它和补齐后的离线流程得到相同内容。命令与来源见 `BUILD-GUIDE.md` 和 `SOURCE-PORTING.md`。
- bundle、补丁、配置和所有其他文件的 SHA-256 在包根目录 `SHA256SUMS`。
