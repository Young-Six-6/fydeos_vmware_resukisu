# 快速开始

本页用于已安装本资料包内核（`#26`/r5）的 FydeOS VMware。首次安装请从 [用户手册](USER-MANUAL.md) 开始。

## 切到资料包目录并填写连接信息

```powershell
$pkg = 'C:\Path\To\ReSukiSU-SUSFS-VMware-r5-20261004'
Set-Location -LiteralPath $pkg
$env:GL_HOST = Read-Host '输入 FydeOS VM IP'
$env:GL_USER = 'chronos'
$env:GL_AUTH = 'kbd'
$securePassword = Read-Host '输入 FydeOS chronos 密码' -AsSecureString
$credential = New-Object System.Net.NetworkCredential('', $securePassword)
$env:VMWARE_SSH_PASSWORD = $credential.Password
Remove-Variable securePassword, credential
```

把第一行换成解压后的资料包路径。运行整段命令后，按提示输入 VM IP 和 `chronos` 密码；后续命令在同一个窗口执行。新开 PowerShell 窗口时重新运行这段设置。

## 检查 ReSukiSU

```powershell
python .\scripts\sudo-guest.py .\scripts\verify-post-reboot-manager.sh
```

确认输出里的内核是 `#26`、KSU code 为 `35203`、UAPI 为 `5`、模块数为 `411`。打开 FydeOS Android 应用中的 ReSukiSU Manager，首页应显示内核已安装。

应用 UID/appid 由 Android 自动分配，脚本动态查询，无需手动填写固定数字。

## 修复或检查 LSPosed Manager

```powershell
python .\scripts\sudo-guest.py .\scripts\install-lsposed-manager.sh --status
```

若看到 `status=not-installed-or-mismatch` 和 `[sudo rc=5]`，表示 LSPosed Manager 缺失/不匹配。确认客机里的 LSPosed 模块是 v2.0.1/build 7639 后，运行：

```powershell
python .\scripts\sudo-guest.py .\scripts\install-lsposed-manager.sh --install
python .\scripts\sudo-guest.py .\scripts\verify-lsposed-manager-after-reboot.sh
```

最后一条会重放 LSPosed 模块的打开动作并检查 Manager 前台 Activity、Zygisk 注入和框架状态。成功输出应包含 `org.lsposed.manager/.ui.activity.ComposeActivity`。

不要在已经运行 r5 的客机上运行 `deploy-vmware-resukisu.sh`：脚本校验时只接受首次部署前的旧 A 槽哈希，替换后的内核上脚本会停止。（你也可以修改脚本，绕过检查覆盖安装）
