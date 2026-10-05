# 用户安装手册：FydeOS VMware 安装 ReSukiSU + SUSFS + LSPosed

本手册从新安装的 FydeOS VMware 开始，依次部署内核、安装并确认 ReSukiSU 和 LSPosed。Windows 命令在 PowerShell 中执行。

## 确认适用范围

本包用于 **FydeOS VMware x86_64**（设备代号 amd64-vmware-com）。首次部署须满足以下条件：

- FydeOS VMware v23.0。
- 当前启动槽是 A，内核 release 为 6.12.54-01180-gb4e10020ba49-dirty。
- 存在对应的 /lib/modules 内核模块目录。

部署脚本会核对板型、架构、内核版本、当前启动槽、A/B 槽文件和模块目录。

> 已安装本资料包内时，跳过 B 节的首次部署，按 [快速开始](QUICK-START.md) 检查状态。

## 包含什么

资料包内有预构建内核和模块、源码及补丁、构建/部署/检查脚本、ReSukiSU Manager、Zygisk Next、LSPosed 安装文件及配套 `ksud`，可在 `bin` 和 `artifacts` 目录找到。FydeOS VMware 镜像需另行获取。

- 资料包包含 `_dev.py` SSH 助手。每次开一个新的 PowerShell 会话，先按下面的步骤输入 `chronos` 密码；助手从环境变量读取密码，不改动资料包文件。
- `scripts\upload-android-packages.py` 会把 Manager APK、两个模块 ZIP 和配套 `ksud` 放进 FydeOS 的“文件 → 下载”目录。LSPosed Manager 安装脚本会核对模块内 APK 的版本和哈希。

## A. 准备全新 FydeOS VMware

### 1. 安装并首次启动 FydeOS

按 FydeOS 官方 [VMware 安装说明](https://fydeos.io/help/knowledge-base/installation-guides/fydeos-for-vmware/fydeos-for-vmware/) 安装 FydeOS v23.0 VMware x86_64 镜像（设备代号 `amd64-vmware-com`），完成首次启动和用户设置。

在 VMware 中让客机网卡接入 Windows 主机可访问的网络（NAT 或桥接均可），启动客机，并确认 Android 子系统可以打开。第一次打开任一 Android 应用后，等待完成初始化。

### 2. 打开 FydeOS 开发者功能

部署需要 SSH、sudo 和修改系统文件。FydeOS 官方说明里，这些操作需要开启开发者模式；修改系统文件还需要关闭 root 文件系统验证。该设置会降低系统保护级别。

1. 在 FydeOS 桌面打开“设置 → FydeOS 设置 → 启用开发者模式”，按界面提示重启。
2. 按 `Ctrl + Alt + T` 打开 crosh，输入 `shell` 并回车。
3. 执行下面命令并重启 FydeOS：

   ```sh
   sudo -i
   /usr/sbin/crossystem_mode-switch.sh disable-rootfs-verification
   reboot
   ```

   对应的官方说明：[开发者模式](https://fydeos.io/help/knowledge-base/developer-options/developer-mode/overview/) · [关闭 rootfs 验证](https://fydeos.io/help/knowledge-base/developer-options/developer-mode/disable-rootfs-verification/)。

### 3. 打开 SSH 并记下客机 IP

在 FydeOS 中再次打开 crosh → `shell`，执行：

```sh
sudo -i
mount -o remount,rw /
passwd chronos
/usr/libexec/debugd/helpers/dev_features_ssh
ip -brief address
```

`passwd chronos` 会提示设置并确认密码，输入时不显示字符。记下密码和联网网卡（通常为 `eth0`）的 IPv4 地址，也可在设置中查看 IP。SSH 的官方说明见 [SSH Server Configuration](https://fydeos.io/help/developer-options/developer-mode/how-to-setup-ssh-server/) 和 [chronos 密码管理](https://fydeos.io/help/knowledge-base/developer-options/developer-mode/chronos-password-management/)。

下面的 PowerShell 会依次询问这台 VM 的 IP 和 chronos 密码，并把它们暂存在当前会话环境变量中；客机地址和密码都不会写入 `_dev.py` 或资料包。

### 4. 上传并安装 ReSukiSU Manager

必须先把 ReSukiSU Manager 安装到 Android 子系统，再部署内核并启动，这样启动才能扫描并登记 Manager。包名应为 `com.resukisu.resukisu`。

Windows 上需安装 Python 3。先在 PowerShell 检查 Paramiko；若提示找不到模块，执行安装命令：

```powershell
python -c "import paramiko; print(paramiko.__version__)"
```

```powershell
python -m pip install paramiko
```

在 Windows PowerShell 中切到资料包根目录，按提示设置 VM 地址和 `chronos` 密码，再上传资料包附带的安装文件：

```powershell
$pkg = Read-Host '粘贴资料包文件夹完整路径'
Set-Location -LiteralPath $pkg
$env:GL_HOST = Read-Host '输入 FydeOS VM IP'
$env:GL_USER = 'chronos'
$env:GL_AUTH = 'kbd'
$securePassword = Read-Host '输入 FydeOS chronos 密码' -AsSecureString
$credential = New-Object System.Net.NetworkCredential('', $securePassword)
$env:VMWARE_SSH_PASSWORD = $credential.Password
Remove-Variable securePassword, credential
python .\scripts\upload-android-packages.py
```

等命令显示上传完成后，在 FydeOS 打开“文件 → 下载”，打开 `ReSukiSU_Manager.apk`，按系统提示完成安装。确认能打开 ReSukiSU Manager。部署内核前显示“未安装”是正常的，部署并重启后再检查状态。

## B. 用 PowerShell 部署内核和模块

Windows 需安装 Python 3，并在安装时勾选加入 PATH。继续使用 A.4 中已打开并设置好的 PowerShell 窗口；后续命令也在这个窗口执行。新开窗口时，重新运行 A.4 的设置段。

确认 PowerShell 当前目录已经是资料包根目录，再检查文件和连接依赖：

```powershell
Get-Location
Test-Path .\scripts\sudo-guest.py
Test-Path .\_dev.py
python -c "import sys,paramiko; print(sys.version.split()[0], 'paramiko', paramiko.__version__)"
```

两项 `Test-Path` 都应输出 `True`。若报 `No module named paramiko`，执行 `python -m pip install paramiko` 后重跑检查。完整资料包校验命令见 [构建指南](BUILD-GUIDE.md)。

### 5. 只读检查

```powershell
python .\scripts\sudo-guest.py .\scripts\preflight-vmware-r5.sh
```

只有最后出现 `BASELINE_OK` 才继续。脚本会只读检查 Android 已启动、ReSukiSU Manager 已安装，以及 VMware 板型、架构、内核版本、当前启动槽、A/B 槽文件和模块目录。

### 6. 上传并安装内核和 411 个模块

```powershell
python .\scripts\upload-vmware-r5-artifacts.py
```

此命令通过资料包内的 SSH 助手上传三个文件，复用刚才输入的密码；成功后会明确显示上传完成。请先确认 PowerShell 设置的 `GL_HOST` 是这台 FydeOS VM 的 IP。

运行部署、自动启动钩子和重启前复核：

```powershell
python .\scripts\sudo-guest.py .\scripts\install-ksud-arc.sh
python .\scripts\sudo-guest.py .\scripts\deploy-vmware-resukisu.sh
python .\scripts\sudo-guest.py .\scripts\ksu-userspace-hook.sh
python .\scripts\sudo-guest.py .\scripts\verify-pre-reboot.sh
```

`install-ksud-arc.sh` 会把下载目录中的 `ksud-x86_64-resukisu-35203` 安装到 Android 容器的 **`/data/adb/ksud`**；启动钩子也从这个路径调用 `post-fs-data` 和 `boot-completed`。这与 FydeOS 主机上的 `/home/chronos/user` 目录不同。

只有四个命令都成功、最后看到 `ready to reboot` 才重启。部署会安装 411 个模块、替换活动 A 槽，并确认 B 槽保持原样。任一命令报错时先停在这里，不要重启。

### 7. 重启并检查 ReSukiSU

```powershell
python .\scripts\sudo-guest.py .\scripts\reboot-vmware-guest.sh
```

等 VMware 客机重新显示 FydeOS 桌面、网络恢复后，在 PowerShell 运行：

```powershell
python .\scripts\sudo-guest.py .\scripts\verify-post-reboot-manager.sh
```

此脚本会等待 Android 完全启动、`ksud` 生命周期钩子完成并且 ReSukiSU Manager UID 登记成功后再给出结果，最长等待约 6 分钟。

查看输出应包含：

- `uname -r` 为 `6.12.54-01180-gb4e10020ba49-dirty`，版本为 `#26`，启动参数是 A 槽。
- A 槽 SHA-256 为 `7883bfba515ca832773953bbce39d9bbf7e0ed25f550aef09af8e90c72d3db63`；B 槽未改。
- 对应内核目录有 411 个 `.ko` 模块，`e1000` 网络驱动可以加载。
- Android 启动完成后 `ksud post-fs-data` 和 `ksud boot-completed` 已执行；打开 ReSukiSU Manager 后首页应识别内置内核，不再显示“未安装”。
- `GET_INFO` 显示 KSU code `35203`、UAPI `5`；检查脚本显示管理器 appid 已解析为当前 Android 分配的 UID。

应用 UID/appid 由 Android 自动分配，脚本按包名读取当前值，无需手动填写或修改内核。

## C. 安装 Zygisk Next 和 LSPosed

ReSukiSU Manager 识别内核后再继续，所选模块需兼容 Android 13（SDK 33）。

### 8. 安装 Zygisk Next

1. 在 ReSukiSU Manager 的“模块”页选择从本地安装；在“文件 → 下载”中选 `Zygisk-Next-1.5.0-843-5217106-release.zip`。
2. 按提示重启 FydeOS。
3. 重启后运行状态检查，确认 Zygisk Next 注入成功：

   ```powershell
   python .\scripts\sudo-guest.py .\scripts\inspect-zygisknext-policy.sh
   ```

   输出应有 `inject_state:1`。本包在全新 VM 上以默认 `memory_type=0`、`enforce_denylist=0` 实测通过；若注入成功，无需手动修改这两个值。

### 9. 安装 LSPosed 框架

1. 在 ReSukiSU Manager 的“模块”页选择从本地安装；在“文件 → 下载”中选 `LSPosed-v2.0.1-7639-release.zip`。
2. 重启 FydeOS。
3. 等 Android 完全启动，在 ReSukiSU/Zygisk Next 中确认 LSPosed 已加载；模块需支持 x86_64 和 x86。

Manager 安装脚本要求模块内 `manager.apk` 的 SHA-256 为 `55074c31d27d3147986d2458a994daaf9ea1035525eebbcd52f8db3748c0ae89`。使用其他版本前，需确认兼容并同步调整版本和哈希检查。

### 10. 安装并打开 LSPosed Manager

下面的脚本使用已安装的 LSPosed 框架模块内的 `manager.apk` 安装 Manager，动态读取 UID，并核对版本与 APK 哈希。

先查看当前状态：

```powershell
python .\scripts\sudo-guest.py .\scripts\install-lsposed-manager.sh --status
```

`status=not-installed-or-mismatch` 和 `[sudo rc=5]` 表示 Manager 缺失或不匹配；首次安装且 Manager 缺失时，此输出正常。执行安装：

```powershell
python .\scripts\sudo-guest.py .\scripts\install-lsposed-manager.sh --install
```

等 Android 完成启动后，执行检查：

```powershell
python .\scripts\sudo-guest.py .\scripts\verify-lsposed-manager-after-reboot.sh
```

验证成功时，输出中能看到 `org.lsposed.manager/.ui.activity.ComposeActivity`，ReSukiSU/LSPosed Manager 能打开，Zygisk Next 的 `inject_state=1`，并显示 LSPosed 已加载。之后在 FydeOS 应用启动器里打开 LSPosed Manager，安装所需 Xposed 模块 APK，再到 LSPosed 的“模块”页启用模块并选择作用应用。

## 常见问题

**Manager 仍显示“未安装”**：确认 FydeOS 中已安装 ReSukiSU Manager APK；确认部署了本包内核；确认 `/etc/init/ksu-userspace.conf` 已安装并且 ARC 已完全启动。重新运行 `verify-post-reboot-manager.sh` 并检查 `/var/log/ksu-userspace.log`。如果 Manager 是在启动钩子运行后才安装，重启一次让 `ksud` 重新扫描。

**点 LSPosed 模块没有打开 Manager**：等 Android 完全启动，确认 `install-lsposed-manager.sh --status` 显示 `status=installed-and-matches-bundled-manager.apk`，再运行 `verify-lsposed-manager-after-reboot.sh`。脚本会检查 `inject_state=1`、LSPosed 的 x86_64/x86 加载状态，并尝试打开 Manager。

**LSPosed Manager 提示仓库加载失败**：这表示在线模块目录暂时无法读取，不代表框架或已安装模块失效。已安装模块仍按各自启用状态运行；在线浏览、下载和更新可能不可用，可以从本地 APK 安装模块。

**预检拒绝继续**：不是脚本对应的初始镜像，或者不是部署前状态。

