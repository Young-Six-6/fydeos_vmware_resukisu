# 构建产物

| 文件 | 用途 | 构建记录中的大小 |
|---|---|---:|
| `vmlinuz.A` | FydeOS VMware x86_64 内核镜像，build `#26` | 11,211,776 B |
| `modules-vmware-resukisu-susfs.tar.gz` | 对应 kernel release 的模块，411 个 `.ko` | 15,574,118 B |
| `config-vmware-resukisu-susfs.txt` | 与本版构建对应的 `.config` | 207,157 B |
| `ksud-x86_64-resukisu-35203` | 本版随附 ReSukiSU x86_64 daemon 辅助二进制 | 5,780,680 B |
| `appid-check-resukisu-r5.py` | 查询 manager appid 与 KSU ioctl 状态的客机辅助程序 | 1,907 B |
| `MD5SUMS`, `SHA256SUMS` | 内核镜像和模块归档的 r5 构建校验值 | — |

`vmlinuz.A` 与模块归档应作为一组部署。客机部署脚本在写入前会自行检查两者的 MD5/SHA-256、release、411 个模块和 `vermagic`。

这些二进制对应资料包记录的 r5 版本。重新构建时应将新产物另存，再以新输出目录的 checksum 为准；不要覆盖这里的交付基线。
