# Phase 2 脱敏记录

| 文件 | 公开内容 |
|---|---|
| `evidence/01-local-readonly.txt` | 本机只读摘录，仅保留两个校园 SSID、目标路由验证状态、绑定组件与状态、必要的 Steam 配置值和静态检查定位信息 |
| `evidence/02-local-probe-check.txt` | 回环 HTTPS 验证的测试输出，使用测试主机名和合成响应 |

阶段报告引用原有归档。Phase 0、Phase 1 的 `evidence/` 与 `scripts/` 原样保留。`MANIFEST.sha256` 覆盖本目录中除自身以外的文件。

后续现场 JSONL 先保存在仓库根的 `evidence/phase2/`。脚本记录公开目标地址与请求字段，现场设备使用 `main`、`peer` 等代号。实际热点名、源 IP、网关、BSSID、MAC 和系统主机名不写入 JSONL。分享前核对设备代号和补充备注，移除个人标识、内网地址与账号信息。保留原始状态码、退出码、计时与字节数。
