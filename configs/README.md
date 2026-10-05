# 配置差异

`device.config` 是目标 FydeOS VMware 原厂内核导出的 6.12.54 配置；`device-to-r5.patch` 将它转为 `artifacts/config-vmware-resukisu-susfs.txt`，可对源码目录中的 `.config` 直接应用。`device-to-r5.tsv` 按配置符号列出全部 45 项差异，区分 `n` 和「未出现」。这些值只适用于构建指南指定的 FydeOS VMware 版本。

## 实际变化

| 变化 | 说明 |
|---|---|
| `KSU*` 共 20 项 | 新增 ReSukiSU/SUSFS 及其子选项；使用 x86 syscall dispatcher，开启多 Manager 支持 |
| `KALLSYMS_ALL: n → y` | 保留完整符号，供 KSU 使用 |
| 探针与其他新出现选项共 13 项 | `KPROBES: n → y`，展开 KRETPROBES、OPTPROBES、RETHOOK、KPROBE_EVENTS 等；DEBUG_CGROUP_REF、FUNCTION_ERROR_INJECTION、LIVEPATCH 等禁用项也计入差异 |
| `LOCALVERSION_AUTO: y → n` | 由构建脚本固定 release，避免 Git 状态改变版本串 |
| 编译器/工具能力共 10 项 | 原厂 Clang/LLD 21 → Android Clang/LLD 19.0.1；pahole 1.27 → 1.25；未配置 Rust 编译器产生的 Rust 能力项变化 |

以上分组是阅读提示，精确项数和取值以 TSV 为准。`CC_HAS_COUNTED_BY` 等是工具能力探测结果，不是手工删除驱动。

## 保持原厂值的关键项

- `ASHMEM=y`、`ESD_FS=y`、`ALT_SYSCALL=y`、`ALT_SYSCALL_CHROMIUMOS=y`、`ARCH_HAS_ALT_SYSCALL=y`。
- `NETFILTER_XT_MATCH_QUOTA2=y`、`NETFILTER_XT_MATCH_QUOTA2_LOG=y`。
- `VMWARE_PVSCSI=y`、`DRM_VMWGFX=y`。
- `VIRTIO=y`、`VIRTIO_PCI=y`、`VIRTIO_BLK=y`；`VIRTIO_FS=m`、`DRM_VIRTIO_GPU=m`、`SND_VIRTIO=m`。

旧流程曾用 OpenFyde 6.6 board config 补虚拟化选项，随后改用原厂 `device.config`。本流程直接以原厂配置为底，先移植缺失的源码/Kconfig，再应用配置差异。对未移植的 ChromeOS 树先跑 `olddefconfig`，会把没有定义的 ASHMEM、ESDFS、alt-syscall、quota2 配置丢掉。

修改配置时可用 `scripts/diff-vmware-config.py 原配置 新配置` 导出同样格式的差异。脚本按符号比较，忽略注释和排序，不把缺失符号当作 `n`。
