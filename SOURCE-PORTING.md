# ChromiumOS → FydeOS VMware 源码移植

本说明根据保留的 Git 对象、原始补丁、构建机脚本和原厂配置逐项核对；对话记录仅用于定位资料。复现命令见 [构建指南](BUILD-GUIDE.md)。目标固定为 FydeOS VMware 6.12.54，PC Iris/APU 有各自的源码和配置。

## 1. 源码链

| 层 | 固定输入 | 随包材料 |
|---|---|---|
| ChromiumOS 原始内核 | `b4e10020ba49ded48a0e34144c5eb2fbc813cc2b` | 官方仓库 `chromiumos/third_party/kernel` |
| OpenFyde / VMware 向前移植和 ARC 修复 | 下表三个 OpenFyde 提交 + 保留的手工修改 | `patches/chromeos-to-fydeos-vmware.patch`，86 个文件 |
| 旧的已移植快照 | 根提交 `d80fc0bb6917f7889026fb7e4cea2e9e4de982f3` | `source-baselines/kernel-vmware.bundle` |
| r5 内核集成 | SUSFS 2.3.0 + ReSukiSU hook/白名单 | `patches/vmware-kernel-working-tree.patch` |
| ReSukiSU | `8770c7e324a22895703c4916b8a16520e0b81c79`，4503 个提交 | 官方仓库 / `ReSukiSU.bundle` + `vmware-resukisu-working-tree.patch` |
| 配置 | 原厂 `device.config` → r5 | `configs/device-to-r5.patch` |

已移植层仍包含历史 KernelSU 的 Kconfig/Makefile 接入和相对链接；r5 补丁将 `drivers/kernelsu` 改指向 `../../ReSukiSU/kernel`，构建时只使用这份 ReSukiSU。历史备份 `*.pre-fyde-bpf`、`xt_quota2.c.old` 和顶层 `KernelSU` 链接留在来源快照中，未被 Makefile 编译。

## 2. 固定 OpenFyde 来源

| 仓库 | 提交 | 用途 |
|---|---|---|
| [project-openfyde-patches / r132-dev](https://github.com/openFyde/project-openfyde-patches/tree/66ac3c9011bfc19407e9e6ada6bf955cdc03568c) | `66ac3c9011bfc19407e9e6ada6bf955cdc03568c` | `chromeos-kernel-6_1/files/040-add-ashmem.patch` |
| [project-openfyde-patches / r144-dev](https://github.com/openFyde/project-openfyde-patches/tree/640d16dafd25d70b0990549ca868063b70dc1eb9) | `640d16dafd25d70b0990549ca868063b70dc1eb9` | 6.6 altcall、ESDFS、旧 Intel 图形、iwlwifi |
| [project-vmware](https://github.com/openFyde/project-vmware/tree/506bd73224817d0a5f3fb18d71a04038a0cb771f) | `506bd73224817d0a5f3fb18d71a04038a0cb771f` | VMware 鼠标/显卡、overlayfs、ramfs 执行、split-lock |

原始补丁副本和 13 份补丁的精确路径、SHA-256 在 `patches/openfyde-originals/`。保留的三份 ASHMEM/altcall/ESDFS 原件，以及五份 VMware 原件，与上述固定提交的文件字节相同。其余原件用于核对源码来源。目录里的原始文件不能当作 6.12 成品补丁直接叠加。

## 3. 向前移植时实际改了什么

| 组件 | 原补丁与最终源码之间的实际差异 |
|---|---|
| ASHMEM（6.1 → 6.12） | 补回 staging 的 Kconfig/Makefile 入口；增加 `linux/sched/mm.h`，将 `mm->get_unmapped_area` 改成 `mm_get_unmapped_area()`，直接修改 `vm_flags` 改用 `vm_flags_clear()`；静态 shrinker 改成 `shrinker_alloc()` / `shrinker_register()` |
| alt-syscall（6.6 → 6.12） | 在当前 x86 entry 路径接入替代表，补 `ia32_sys_call_table[]`；在 `thread_info` 内用 `ti_sys_call_ptr_t` 处理声明依赖；回调签名改成 `const struct pt_regs *`，调用旧参数提取接口时显式转换；移除旧 `ctl_path`，按新 sysctl 注册方式使用 |
| ESDFS（6.6 → 6.12） | 原 inode 时间字段访问改成 `inode_get_atime/mtime()`、`inode_set_atime/mtime()` 等 helper；`fd.file` 改成 `fd_empty()` / `fd_file()`；在当前 `vfs_read/write` 实现后补导出 |
| VMware 光标 | 6.12 已有原补丁的一部分 KMS 格式处理；仍增加 cursor plane 的 `DRM_FORMAT_ABGR8888`，并把 5.15 补丁的 snooper 格式扩展移植到 6.12 `vmwgfx_surface.c`，保留当前尺寸常量与分配流程 |
| VMware 鼠标 | USB 补丁作用于 `drivers/hid/hid-input.c`，添加两设备关联与坐标转发；PS/2 补丁作用于 `drivers/input/mouse/vmmouse.c`，转换触笔/触摸按键及总线身份，两处都保留 |
| overlayfs / SELinux | ChromiumOS `allow_overlayfs` 默认开启；SELinux 对 overlay 挂载视为可带标签，并读取底层真实 inode 的 security context，适配当前 6.12 接口 |
| ramfs 与 split-lock | 保留 OpenFyde 的 ramfs 执行允许开关及 split-lock 默认关闭修改 |
| 其他平台内容 | 保留旧 Intel ARGB8888 例外、iwl7000 允许旧 firmware、dummy cpufreq 的 Kconfig/源码、UID_SYS_STATS/ION 的 Kconfig 定义。后两者的定义补齐应与实际内核树一起审阅，不代表新增全部 Android 驱动实现 |

`audit/openfyde-new-files-forward-port.diff` 展示三份原始补丁中新建文件与移植后文件的逐行差异。对已有文件的修改，由完整移植补丁记录。

## 4. 后来补上的 ARC 和 KSU 适配

这些内容也在移植层里，不能仅靠机械应用 OpenFyde 原件得到：

- **BPF user namespace：**`kernel/bpf/token.c` 没有 token 时使用 `current_user_ns()`；`inode.c` 的 BPF FS 挂载和 delegation 权限检查改成 `ns_capable(fc->user_ns, CAP_SYS_ADMIN)`，对应 ARC 容器的权限空间。
- **quota2 网络命名空间：**保留的最终 `xt_quota2.c` 有 `quota2_net`、`quota2_net_id`、`quota2_net_init/exit`、`register_pernet_subsys()`；通过 `par->net` 取本 namespace 状态，给 proc 条目设置 `make_kuid/net->user_ns`、`make_kgid/net->user_ns` 的属主。记录中的非 netns 版本在 ARC 看不到 `globalAlert`，不能替代成品文件。历史记录将此修复记为根据原厂 vmlinux 行为分析实现；本次核对确认最终源码确实具有上述 netns/userns 处理。它不在那三份 OpenFyde 原件中。
- **KSU 与 alt-syscall：**导出 `ksu_get_alt_sys_call_tables()` 和 `ksu_get_pristine_sys_call_table()`，供 KSU 找到实际生效的替代表与未修改表；仅改普通 x86 syscall 表不能涵盖 ARC 替代表。
- **版本串：**`scripts/setlocalversion` 的短模式不再额外添加 `+`；配置关闭 `LOCALVERSION_AUTO`，由构建脚本显式传入固定 `LOCALVERSION`。

r5 再应用完整内核补丁和 ReSukiSU 补丁，加入 SUSFS、exec hook、Android `reboot` 白名单、manager appid sentinel 修正、当前 user namespace 的 UID/EUID 比较和 root profile UID/GID/groups 映射。四份具名 r5 子补丁已包含在完整补丁中，只供审阅及反向检查。

## 5. 配置与源码必须配套

初期 6.6 board config 曾缺少目标 VM 的 virtiofs/虚拟化选项；之后使用原厂 6.12.54 `device.config` 对齐。最终 r5 与原厂的符号差异是 **45 项**，不是旧记录中某一轮「仅 10 项」的结果。完整取值见 `configs/device-to-r5.tsv`。

ASHMEM、ESDFS、三个 alt-syscall、两个 quota2、PVSCSI、VMWGFX 和 virtio 核心均与原厂取值相同。KSU/SUSFS、KPROBES 及依赖、符号保留、版本串和编译工具能力占据实际差异。原厂使用 Clang 21，本资料包使用 Android build 12833971 的 Clang/LLD 19.0.1。

## 6. 修复旧快照的漏收文件

旧根提交漏收了 51 个上游文件，包含 x86 和其他架构链接脚本、`include/asm-generic/vmlinux.lds.h`、GDB/perf/selftests 文件。逐个核对当前历史构建目录，这 51 个文件与 ChromiumOS 原始提交的 Git blob 完全相同：它们当时存在于工作目录，却没有进入 bundle。

- 从 ChromiumOS 开始：移植补丁保留这些上游文件，不把快照中的漏收当作应删除的修改。
- 从旧 bundle 开始：先应用 `restore-upstream-source-files.patch`，恢复原始字节。
- 两条路径的移植后 index tree 都为 `4150f704d46e120a53f8866d476c460636b4507f`。
- 再应用 r5 完整内核补丁后，受版本管理的最终源码 tree 都为 `0614e52e004b89c2b460e5f1bbe4d7a61070d121`（不含被忽略的 `.config` 和编译产物）。

平台补丁可由 `scripts/export-platform-patches.sh` 从两个固定 commit 再次导出。新准备脚本补齐了这个缺口。原始 bundle 和预构建二进制保持作为历史基线；补丁、配置、来源清单和核对记录均随包提供。
