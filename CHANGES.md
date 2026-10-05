# 改动清单与来源

本清单概括 VMware 项目从 ChromiumOS/OpenFyde 移植到 r5 Manager 修复的代码与系统改动。实际差异以 `patches/` 和 `configs/` 为准；操作状态以 `audit/` 中的日志为准。

## 从零构建与来源补齐（2026-10-05）

- 构建指南从 ChromiumOS 原始提交克隆开始，固定 OpenFyde 原始资料、6.12 适配、ReSukiSU 完整历史、SUSFS 及原厂配置到 r5 的顺序。
- 导出 `chromeos-to-fydeos-vmware.patch`，保留 86 个文件中的平台移植与 ARC BPF/quota2 namespace 等手工改动；新增 `SOURCE-PORTING.md` 解释实际差异，保存 13 份原件及来源哈希。
- 保存原厂 `device.config` 和可应用的配置差异，按符号记录全部 45 项；新增通用 config 比较脚本。
- 发现旧 bundle 漏收 51 个未修改的上游源文件，新增恢复补丁并更新离线准备脚本；逐个 blob 核对它们与原始提交及历史构建目录相同。
- 增加从上游准备源码、固定官方 Clang 安装及共用 r5 准备脚本；两条路径的源码 tree 一致。
- 固定 Ubuntu pahole/dwarves 为 `1.25-0ubuntu1~22.04.2`，避免新环境的 BTF 工具版本改变配置探测值。
- 构建脚本接受核对后的两种来源路径，检查链接脚本与固定编译器，修正 BUILD-INFO heredoc 中会执行 commit 文本的反引号，并补充源码来源。
- 复现检查见 `audit/from-zero-reproduction-20261005.md`。本次补资料未替换预构建二进制，也未部署到客机。

## 面向新用户的手册调整

- README、用户手册、快速开始、构建指南和脚本索引改为独立安装说明，保留精简后的步骤结构，去掉依赖原环境或聊天背景的叙述。
- 统一资料包路径占位符与文档链接，修正重复 sudo、固定 UID 示例及不存在的本机校验脚本说明。

## 资料包连接助手

- 将 VMware SSH 助手 `_dev.py` 放入资料包根目录；`scripts/sudo-guest.py` 默认从资料包根目录加载，不再依赖外层 VMware 项目的私有文件。
- 连接目标和密码都要求用户在 PowerShell 预填；随包助手不含原项目的客机地址或密码，缺少任一值会停止连接。
- 随包助手不包含登录密码。用户在 PowerShell 输入 chronos 密码，密码仅供当前 PowerShell 会话使用；未填写密码时助手会停止，不尝试连接。
- 用户手册和快速开始明确要求先切到资料包根目录，再运行相对路径命令；密码输入步骤可直接复制执行。
- 新增 `scripts/upload-vmware-r5-artifacts.py`，用同一个密码会话上传部署所需文件，避免手动调用 `scp` 再次输入密码。

## UID 通用化

- LSPosed Manager 安装、状态检查和回滚不再要求固定 UID `10049`；通过 ARC PackageManager 查询 UID，并继续核对包名、版本及 APK SHA-256。
- ReSukiSU profile 诊断改为运行时读取 ReSukiSU Manager、LSPosed Manager 和 Android shell UID；不再把本次 VM 的 `10050`、`10049` 当成常量。
- 本清单及 `audit/` 中的 `10050`/`10049` 仅作为这台 VM 的历史观测值保留。

## 内核：SUSFS 与 VMware 适配

- 将 SUSFS `v2.3.0` 移植到 FydeOS 6.12.54 ChromiumOS kernel。改动 `fs/`、`include/linux/`、`mm/`、`kernel/`、`security/selinux/`、`drivers/input/` 等文件，并增加 `fs/susfs.c`、`include/linux/susfs.h`、`include/linux/susfs_def.h`。
- 适配 ChromiumOS 缺少的 GKI/Android hook 上下文，同时保留 ReSukiSU 现有 x86_64 alt-syscall dispatcher / inline hook 路径。
- 在 ReSukiSU exec hook 与 VMware 内核之间补齐连接；Android alt-syscall 白名单加入 `reboot`，使 ARC 可以执行 ReSukiSU 超级调用路径。
- 保留 VMware `CONFIG_VMWARE_PVSCSI=y`、`CONFIG_DRM_VMWGFX=y` 和本版 SUSFS/ReSukiSU 配置。

## ReSukiSU：FydeOS/ARC 行为修复

- 固定上游基线为 `8770c7e324a22895703c4916b8a16520e0b81c79`，对应 4503 个提交和 KSU code `35203`。
- 在 ARC 当前 user namespace 中比较 manager task UID/EUID，避免使用宿主 namespace 身份。
- 将 root profile 的 UID、GID 和 supplementary groups 映射到 ARC user namespace。
- 修正 manager appid invalid sentinel 的 `u16` 比较，避免 `KSU_INVALID_APPID` 被当成有效的 `65535`。
- 更新与 FydeOS/内核当前 hook 与 compat 接口相关的 ReSukiSU 文件。完整细节在 `patches/vmware-resukisu-working-tree.patch`。

## 客机启动与管理器

- 增加 Upstart job，在 ARC `sys.boot_completed=1` 后调用 `ksud post-fs-data` 和 `ksud boot-completed`；若 ReSukiSU Manager 已被 ARC 提前恢复，则完成扫描后重启该进程，让它继承 KSU driver FD。
- 给客机安装与 LSPosed 模块 `zygisk_lsposed` 自带 APK 完全一致的 `org.lsposed.manager`（版本 2.0.1 / code 7639；本次 VM UID 10049；APK SHA-256 `55074c31d27d3147986d2458a994daaf9ea1035525eebbcd52f8db3748c0ae89`）。
- 复验模块点击动作对应的秘密码广播 `android_secret_code://5776733`；确认 Manager Activity 前台、进程存活、LSPosed 框架加载，并在验证窗口未见新的 SIGSEGV。
- 所有安装脚本先检查版本与哈希；Manager 回滚只移除本次精确安装的包。

## 部署与验证

- 部署内核 #26 与同一构建出的 411 个模块，脚本校验产物哈希、板型、架构、kernel release、ESP 来源、当前 A 槽、槽文件、模块数与 `vermagic`；替换 A 槽前后比较 B 槽。
- 更新活动 ESP A 槽；保留 B 槽。没有另外备份 VM；使用机主已有快照作为恢复点。
- 保留 build log、源码基线、补丁、配置、构建产物 checksum、客机安装/重启/验证日志和界面截图。

## 全新 VMware 虚拟机手册复验（2026-10-05）

- 在全新 FydeOS VMware x86_64 客机完成实机流程：预检通过，部署 A 槽和 411 个模块后成功从内核 `#26` 启动；网络驱动正常、B 槽保留。
- 用户确认 ReSukiSU Manager 已识别内核，LSPosed 已刷入且工作正常。
- 将 Manager APK、Zygisk Next、LSPosed ZIP 和对应 `ksud` 纳入包内上传脚本；补充 Android Manager 安装预检及 `ksud` 安装步骤。
- 修正启动钩子使用的 `ksud` 路径，并让缺少程序或生命周期命令失败时留下明确错误；管理器 appid 检查按 `0xffff` 无效标记判断，成功时读取 Android 实际分配的 UID。
- 取消部署前 A/B 槽固定基线值要求，手册只描述实际预检条件；部署脚本仍核验包内构建产物，并检查 B 槽在 A 槽写入前后保持一致。
- 全新 VM 复验发现 ARC 启动和 Manager UID 登记晚于桌面/SSH 恢复；重启后检查脚本现会等待这两个条件。LSPosed Manager 缺失时由包内脚本安装并核对版本、哈希。
- 全新 VM 上 Zygisk Next 默认 `memory_type=0`、`enforce_denylist=0` 时仍报告 `inject_state=1`、LSPosed 两种 ABI 已加载且无模块错误；手册改为检查运行状态，不再强制覆盖默认值。

## 不属于最终修复的实验

旧日志曾在 Zygisk Next `memory_type=0` 时记录 `Failed to inject init`，当时无法确认设置值是否为原因。2026-10-05 全新 VM 复验在默认 `memory_type=0`、`enforce_denylist=0` 下确认 `inject_state=1`、LSPosed x86_64/x86 均已加载且 `modules_with_issue=0`；因此手册以运行状态为准，不要求改写默认值。

## 项目边界

本交付只包含 VMware FydeOS x86_64 目标。PC Iris/APU 版本及 `DSH\fydeos-ksu` 不在本包中；本任务没有执行 PC 构建或修改 PC 项目。

## 用户交付说明补充（2026-10-04）

- 新增 `QUICK-START.md`，给已经运行 r5 的用户检查和修复 Manager 的 PowerShell 命令；现版先切到资料包根目录再运行相对路径命令。
- 重写 `USER-MANUAL.md`，从匹配的全新 FydeOS VMware 基线开始，包含开发者模式/SSH、只读预检、内核和模块部署、ReSukiSU Manager、Zygisk Next、LSPosed Manager 安装和故障处理。
- 更新 `scripts/preflight-vmware-r5.sh`：首次写入前只读核对 Android/Manager 状态、板型、架构、KREL、当前启动槽、A/B 槽文件和模块目录；部署脚本本身仍会独立复核。
- 修正 appid 辅助脚本的提示：`10050` 是本次 VM 记录值，不再把其他 VM 的 Android UID 当作固定目标。
- 文档明确指出本包不包含 FydeOS 镜像和 SSH 私有凭据；ReSukiSU Manager、Zygisk Next、LSPosed 模块 ZIP 及其匹配的 `ksud` 已随包提供。
