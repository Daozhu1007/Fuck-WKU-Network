# 调查索引

| 日期 | 专项 | 状态 | 报告 | 证据 | 脚本 |
|---|---|---|---|---|---|
| 2026-12-01 | Steam 商店错误页 + 下载长时间 0% | 已完成 | [report.md](2026-12-01-steam-connectivity/report.md) | [evidence/](2026-12-01-steam-connectivity/evidence/) | [scripts/](2026-12-01-steam-connectivity/scripts/) |

---

## 2026-12-01 — Steam 网络连接异常

**现场**：Windows 11 终端接入校园 Wi-Fi `WKU-VPN`（SSID，不是 VPN 隧道）。Steam 商店渲染为错误页（CEF 侧 `-21 ERR_NETWORK_CHANGED`）；DJMAX RESPECT V（AppID 960170，15.67 GB）下载 46 分钟仍显示 0%。

**方法**：

- 只读基线：路由、适配器（含隐藏）、DNS/NRPT/hosts、WinHTTP/WinINET、Winsock LSP、WLAN 配置、进程与服务。
- 传输层探针：18 次 store 请求、20 次/目标 TCP 成功率、GET/HEAD/Range 载荷矩阵、6 路并行吞吐。
- 路径探针：三条校园出口的 traceroute、WSL2 独立协议栈交叉验证、15 轮四目标交错对照。
- 全程未重置网络、未修改系统网络配置。

**结论**：

1. `WKU-VPN` 是 Wi-Fi SSID，系统中不存在任何 VPN 适配器或隧道。
2. 商店失败是到 Akamai 边缘的 SYN 丢失（约 20%）叠加建连后 ~16 KB/s 的吞吐塌陷；`-21` 只是 CEF 的症状码。
3. 下载未卡死，而是持续 ~0.9 Mbps；Steam 国内合作 CDN 单节点仅 0.3–0.5 Mbps。
4. 同一网卡、同一时刻到清华/中科大镜像 1.1–3.0 MB/s、到 Cachefly 1.1–2.3 MB/s，排除本机 TCP 栈、DNS、MTU、代理与安全软件。
5. 校园出口按目的地址做策略路由，故障集中在「联通 → Cogent → 日本 NTT」这条通往 Akamai 的路径上。

**未决**：校园侧 QoS 与上游互联拥塞的区分、`184.29.46.118` 偶发 9–14 ms 握手（疑似近端 SYN 代答）、雷神残留下载过滤驱动的 A/B 影响——均需管理员权限或在另一条出口复测。

**归档**：[报告](2026-12-01-steam-connectivity/report.md) · [证据](2026-12-01-steam-connectivity/evidence/) · [脚本](2026-12-01-steam-connectivity/scripts/) · [脱敏记录](2026-12-01-steam-connectivity/REDACTION.md)
