# 构建指南

构建目标为 FydeOS VMware v23.0 Preview2（`amd64-vmware-com`）x86_64，内核 `6.12.54-01180-gb4e10020ba49-dirty`。下面从获取 ChromiumOS 内核源码开始，移植 OpenFyde 和 VMware/ARC 修改，再接入 ReSukiSU/SUSFS，生成配套内核与模块。

## 1. 准备 Ubuntu 构建机

使用 Ubuntu 22.04 x86_64，建议至少 20 GB 空闲磁盘。把整个资料包复制到这台构建机的主目录，进入包目录：

```bash
set -euo pipefail
cd "$HOME/ReSukiSU-SUSFS-VMware-r5-20261004"
sha256sum -c SHA256SUMS
export VMWARE_PACKAGE_DIR="$PWD"
export VMWARE_BUILD_ROOT="$HOME/vmware-resukisu-susfs-r5-rebuild"
sudo apt-get update
sudo apt-get install -y bc bison build-essential curl flex libelf-dev libncurses-dev libssl-dev git kmod rsync perl python3 tar xz-utils
sudo apt-get install -y dwarves=1.25-0ubuntu1~22.04.2 pahole=1.25-0ubuntu1~22.04.2
test "$(pahole --version)" = v1.25
bash "$VMWARE_PACKAGE_DIR/scripts/install-clang-r536225.sh"
```

工具链脚本从 Android 官方仓库的固定提交下载 Clang r536225（build `12833971`），校验后安装到 `/opt/ddk/clang/clang-r536225`。已有同名工具链时只校验，内容不同则停止。该工具链为 **Clang/LLD 19.0.1**；原厂配置记录的是 Clang 21，二者不同。

pahole 固定为 1.25，来自 Ubuntu 22.04 的 `jammy-updates/universe`。若提示找不到该包版本，先确认软件源启用了这个更新仓库；[Ubuntu 官方软件包目录](https://archive.ubuntu.com/ubuntu/pool/universe/d/dwarves/) 也保留对应版本。它用于内核 BTF 生成，版本会影响配置探测结果。

## 2. 克隆 ChromiumOS 内核

以下命令都在同一个 Ubuntu 终端执行。构建根目录必须是新目录，避免复用以前的源码或中间文件。

```bash
test ! -e "$VMWARE_BUILD_ROOT"
mkdir -p "$VMWARE_BUILD_ROOT/upstream"
git init "$VMWARE_BUILD_ROOT/kernel-vmware"
git -C "$VMWARE_BUILD_ROOT/kernel-vmware" remote add origin https://chromium.googlesource.com/chromiumos/third_party/kernel
git -C "$VMWARE_BUILD_ROOT/kernel-vmware" fetch --depth=1 origin b4e10020ba49ded48a0e34144c5eb2fbc813cc2b
git -C "$VMWARE_BUILD_ROOT/kernel-vmware" checkout --detach FETCH_HEAD
test "$(git -C "$VMWARE_BUILD_ROOT/kernel-vmware" rev-parse HEAD)" = b4e10020ba49ded48a0e34144c5eb2fbc813cc2b
```

这就是目标 6.12.54 的 ChromiumOS 源码提交。内核只需这个仓库；固定提交避免 `chromeos-6.12` 分支更新后得到不同代码。

## 3. 获取 OpenFyde 补丁并移植

ASHMEM 来自 OpenFyde 6.1 补丁，alt-syscall 和 ESDFS 来自 6.6；VMware 驱动与 overlayfs 修改来自 `project-vmware`。先获取固定的原始资料：

```bash
fetch_pinned() {
  git init "$2"
  git -C "$2" remote add origin "$1"
  git -C "$2" fetch --depth=1 origin "$3"
  git -C "$2" checkout --detach FETCH_HEAD
  test "$(git -C "$2" rev-parse HEAD)" = "$3"
}
fetch_pinned https://github.com/openFyde/project-openfyde-patches.git "$VMWARE_BUILD_ROOT/upstream/openfyde-r132-dev" 66ac3c9011bfc19407e9e6ada6bf955cdc03568c
fetch_pinned https://github.com/openFyde/project-openfyde-patches.git "$VMWARE_BUILD_ROOT/upstream/openfyde-r144-dev" 640d16dafd25d70b0990549ca868063b70dc1eb9
fetch_pinned https://github.com/openFyde/project-vmware.git "$VMWARE_BUILD_ROOT/upstream/project-vmware" 506bd73224817d0a5f3fb18d71a04038a0cb771f
python3 "$VMWARE_PACKAGE_DIR/scripts/check-openfyde-inputs.py" "$VMWARE_PACKAGE_DIR" "$VMWARE_BUILD_ROOT"
git -C "$VMWARE_BUILD_ROOT/kernel-vmware" apply --index "$VMWARE_PACKAGE_DIR/patches/chromeos-to-fydeos-vmware.patch"
test "$(git -C "$VMWARE_BUILD_ROOT/kernel-vmware" write-tree)" = 4150f704d46e120a53f8866d476c460636b4507f
```

应用的是随包**已经适配 6.12 的移植补丁**。它保留当时的 VMware 修改和 ARC 修复：ASHMEM 新内存管理接口、alt-syscall 的 x86/compat 表、ESDFS 新 inode/fd 接口、VMware 鼠标与光标、BPF user namespace、overlayfs SELinux，以及 quota2 网络命名空间支持。完整对应关系见 [源码移植说明](SOURCE-PORTING.md)。

下载的 6.1/6.6 原始补丁用于核对来源；不要再把它们叠加到已移植的源码。`--index` 将移植完成的内容登记为固定基线，后续构建脚本会核对这个 tree ID。不要在后续步骤中重新暂存源码修改。

## 4. 接入 ReSukiSU、SUSFS 和配置

```bash
git clone https://github.com/ReSukiSU/ReSukiSU.git "$VMWARE_BUILD_ROOT/ReSukiSU"
git -C "$VMWARE_BUILD_ROOT/ReSukiSU" checkout --detach 8770c7e324a22895703c4916b8a16520e0b81c79
test "$(git -C "$VMWARE_BUILD_ROOT/ReSukiSU" rev-list --count HEAD)" = 4503
bash "$VMWARE_PACKAGE_DIR/scripts/finish-prepare-build-tree.sh"
```

ReSukiSU 必须保留完整 Git 历史；4503 个提交生成 version code `35203`，不要浅克隆。准备脚本应用两份完整工作树补丁，接入 SUSFS v2.3.0 和 r5 的 Manager/namespace 修复，更新 `drivers/kernelsu` 链接，然后从原厂 `configs/device.config` 应用 `configs/device-to-r5.patch` 生成 `.config`。结果必须与随包最终配置逐字节相同。

配置共 45 项差异，完整列表在 [配置差异](configs/README.md) 和 `configs/device-to-r5.tsv`。必须先补齐源码与 Kconfig，再解析配置；否则 `olddefconfig` 会丢掉原厂启用但当前源码未定义的功能。

**自动准备：**若希望脚本完成第 2～4 节，从尚不存在的构建根目录直接运行以下命令，然后继续第 5 节。手动流程完成后无需再运行。

```bash
bash "$VMWARE_PACKAGE_DIR/scripts/prepare-build-tree-from-upstream.sh"
```

## 5. 编译和打包

```bash
cd "$VMWARE_BUILD_ROOT"
JOBS=12 ./build-vmware-resukisu-susfs-v5.sh
```

`JOBS` 是并行编译数，可按构建机内存调整。脚本核对来源提交、移植基线、工具链、ReSukiSU 提交数与 r5 组成补丁，构建 `bzImage modules`，再运行 `modules_install` 和 `depmod`。源码目录中的配置由 Kbuild 解析。

| 输出 | 位置（相对构建根目录） |
|---|---|
| 内核镜像 | `dist-vmware-resukisu-susfs-r5/vmlinuz.A` |
| 配套模块 | `dist-vmware-resukisu-susfs-r5/modules-vmware-resukisu-susfs.tar.gz` |
| 最终配置、MD5/SHA-256 | 同上目录 |
| 构建信息 | `BUILD-INFO.md` |
| 编译日志 | `build-vmware-resukisu-susfs-r5.log` |

脚本固定 release、build `#26` 和构建时间 `Sun Oct  4 19:43:17 CST 2026`。模块归档的文件时间可能不同，重建哈希不保证与随包二进制相同。核对结果：

```bash
cd "$VMWARE_BUILD_ROOT/dist-vmware-resukisu-susfs-r5"
sha256sum -c SHA256SUMS
md5sum -c MD5SUMS
tar -tzf modules-vmware-resukisu-susfs.tar.gz | grep -E '\.ko$' | wc -l
cat ../BUILD-INFO.md
```

模块数应为 `411`。内核与模块必须来自同一次构建。首次安装随包已验证的产物按 [用户手册](USER-MANUAL.md) 操作；部署脚本固定校验随包产物的哈希，自行重建产生的新哈希不会被它自动接受。

## 6. 离线源码准备

工具链已准备但上游仓库暂时无法访问时，可以用随包 Git bundle。选择另一个新目录，运行下面的命令，然后继续第 5 节：

```bash
export VMWARE_BUILD_ROOT="$HOME/vmware-resukisu-susfs-r5-offline"
bash "$VMWARE_PACKAGE_DIR/scripts/prepare-build-tree.sh"
```

离线脚本会先补回旧快照漏收的 51 个上游文件，再应用 r5 补丁和配置。该路径与第 2～4 节得到相同的内核源码内容。源码来源、适配细节和复现核对记录见 `SOURCE-PORTING.md`、`patches/`、`configs/`、`audit/from-zero-reproduction-20261005.md`。
