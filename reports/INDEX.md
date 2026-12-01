# 调查索引

| 日期 | 专项 | 状态 | 报告 | 证据 | 脚本 |
|---|---|---|---|---|---|
| 2026-12-01 | Steam 商店错误页 + 下载长时间 0% | 已完成（Phase 0，含勘误） | [report.md](2026-12-01-steam-connectivity/report.md) | [evidence/](2026-12-01-steam-connectivity/evidence/) | [scripts/](2026-12-01-steam-connectivity/scripts/) |
| 2026-12-01 | Phase 1：根因证伪与受控实验 | 已完成 | [report.md](2026-12-01-phase1-controlled-experiments/report.md) · [勘误](2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md) | [evidence/](2026-12-01-phase1-controlled-experiments/evidence/) | [scripts/](2026-12-01-phase1-controlled-experiments/scripts/) |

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

---

## 2026-12-01 — Phase 1：根因证伪与受控实验

**背景**：Phase 0 通过现场取证审查，但根因判定未通过。本轮先以独立勘误文件处理 Phase 0 的证据问题（18 次请求的成败判定、20%/80% 的不可比、0.2% 进度算错、归档缺失 46 分钟记录、CDN 矩阵混用响应、6 连接实验无脚本、WSL2 的排除边界、MTU 判据、traceroute 越界、UDP 探针无效、脚本不可运行等 16 项），再以受控实验重新定位。

**方法**：

- **同一 IP × 端口 × SNI 的受控矩阵**：`184.29.46.118` 的 443/80/8443，`--resolve` 强制 SNI 到 4 个候选边缘，2 轮。
- **建连时延分档**替代成功率：8 轮交错 × 10 目标（6 s 阈值）+ 12 次 25 s 长阈值，区分"未在 6 s 内建立"与"SYN 丢失"。
- **并发-吞吐标定**：keep-alive、固定对象数，C=1/2/4，配合 Cachefly 对照。
- **TCP 重传计数**：在固定传输前后读取系统计数器，作为丢包的独立测量。
- **第二协议栈**：同一终端 WSL2（Linux 6.6）跑同一组探针。
- **其它 Akamai 客户对照**：IBM / Microsoft / Apple / NVIDIA 与 Steam 同分钟对比。
- **下载审计**：从 `content_log.txt` 补齐 98 行速率序列，与 `appmanifest` 字节数交叉核对。
- 未修改任何网络配置、未解绑驱动、未抓包（均需管理员或事先授权）。

**结论**：

1. 同一分钟、同一网卡：Cachefly 3.5 MB/s、清华 2.8 MB/s、Apple/NVIDIA 中国节点 2.7–3.8 MB/s，而 Steam 内容节点 25–100 KB/s、`184.29.46.118` ≤21 KB/s 且频繁不可达 —— 相差 100 倍以上。
2. `184.29.46.118` 的丢包跟 **IP** 走，不跟端口走（80 端口同样丢 SYN）、不跟 SNI 走（换 SNI 照样超时）；同 `/24` 的 `.119/.120` 与 `23.57.64.115` 全程稳定。
3. `store.steampowered.com` 在 `23.57.64.115` 上能完整加载（1.03 MB / 9.8 s，200 OK），在 `.118`/`.37` 上完全不可用 —— 问题是"被调度到坏边缘"，不是商店本身不可达。
4. Windows 与 WSL2 的数字几乎逐条一致（含 1.2 s / 3.3 s 的细粒度事件），排除 Windows 栈、Schannel、Steam 客户端与用户态拦截；NDIS 过滤驱动仍待解绑 A/B。
5. 吞吐塌陷期间 TCP 重传率 0–0.16%，低于丢包驱动所需量级，"速率被限制"强于"普通拥塞"。
6. 下载 98.5 分钟写入 605 MB（3.86%），均值 0.923 Mbps，14:46:59 被 Steam 挂起；Phase 0 的 0.2% 应为 1.98%（46 分钟口径）。

**未决**：限速发生在校园出口、运营商互联还是 Steam/其 CDN 侧——需第二网络视角（手机热点/家宽）或管理员抓包；雷神 LWF 的 A/B；Phase 0 记录的 9–14 ms 握手（本轮 28 次建连未复现）。

**归档**：[报告](2026-12-01-phase1-controlled-experiments/report.md) · [勘误](2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md) · [证据](2026-12-01-phase1-controlled-experiments/evidence/) · [脚本](2026-12-01-phase1-controlled-experiments/scripts/) · [脱敏记录](2026-12-01-phase1-controlled-experiments/REDACTION.md)
