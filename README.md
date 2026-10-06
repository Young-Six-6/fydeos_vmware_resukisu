# FydeOS VMware ReSukiSU + SUSFS r5

本资料包只针对 FydeOS VMware x86_64；不适用于 Iris/APU PC 。它整理了固定源码、补丁、构建脚本、已构建内核与模块、部署/验证脚本、LSPosed Manager 修复脚本。

Release提供一个导出的ova格式虚拟机，如需密码一律wang666667

如果出现zygisk next失败，lsp加载失败等可以尝试重启并重新安装zygisk模块，通常情况下，重新安装zygisknext并执行软重启即可

## 从这里开始

- **首次安装：**按 [用户手册](USER-MANUAL.md) 准备 FydeOS VMware、部署内核并安装 ReSukiSU/Zygisk Next/LSPosed。
- **已安装本资料包内核，检查或修复 Manager：**按 [快速开始](QUICK-START.md) 填写资料包路径和 VM 连接信息后执行命令。
- **从源码构建：**按 [构建指南](BUILD-GUIDE.md) 从克隆 ChromiumOS、移植 OpenFyde 到构建 ReSukiSU/SUSFS；适配与 config 差异见 [源码移植说明](SOURCE-PORTING.md)。
- `CHANGES.md` 概述代码与系统改动；`audit/` 保存构建、部署、复验日志和截图。

## 使用前准备

安装需 Windows PowerShell、Python 3 和 Paramiko；连接 VM 时按用户手册输入 IP 与 `chronos` 密码。FydeOS VMware 镜像需另行获取；ReSukiSU Manager、Zygisk Next、LSPosed 模块 ZIP 和匹配的 `ksud` 已随包提供。源码、补丁、预构建产物及 SSH 助手也已随包提供；自行构建还需准备构建指南指定的工具链。

## 固定版本

| 项目 | 值 |
|---|---|
| 目标 | FydeOS for VMware x86_64 |
| 内核 | `6.12.54-01180-gb4e10020ba49-dirty`，build `#26` |
| ReSukiSU | code `35203`，UAPI `5` |
| SUSFS | `v2.3.0` |
| kernel 镜像 SHA-256 | `7883bfba515ca832773953bbce39d9bbf7e0ed25f550aef09af8e90c72d3db63` |
| module archive | 411 个模块；SHA-256 `60fa5b3796c67ad98af70a13287c172e65265185818efc6fadf276123452ca06` |

完整资料包校验命令见 [构建指南](BUILD-GUIDE.md)。
