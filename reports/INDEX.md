# 调查索引

| 日期 | 专项 | 状态 | 报告 | 证据 | 脚本 |
|---|---|---|---|---|---|
| 2026-12-01 | Steam 商店错误页 + 下载长时间 0% | 已完成（Phase 0，含勘误） | [report.md](2026-12-01-steam-connectivity/report.md) | [evidence/](2026-12-01-steam-connectivity/evidence/) | [scripts/](2026-12-01-steam-connectivity/scripts/) |
| 2026-12-01 | Phase 1 受控实验 | 已完成，结论按审查修订 | [report.md](2026-12-01-phase1-controlled-experiments/report.md) · [勘误](2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md) | [evidence/](2026-12-01-phase1-controlled-experiments/evidence/) | [scripts/](2026-12-01-phase1-controlled-experiments/scripts/) |
| 2026-12-01 | Phase 2 跨网络、跨设备与 NDIS 对照 | 探针已准备，现场配对待执行 | [report.md](2026-12-01-phase2-ab/report.md) | [evidence/](2026-12-01-phase2-ab/evidence/) | [scripts/](2026-12-01-phase2-ab/scripts/) |
| 2026-12-01 | Phase 2.1 自然恢复现场 | 已取证，商店部分恢复，视频仍待验证 | [report.md](2026-12-01-phase2.1-spontaneous-recovery/report.md) | [evidence/](2026-12-01-phase2.1-spontaneous-recovery/evidence/) | [复用 Phase 2 探针](2026-12-01-phase2-ab/scripts/s09_remote_probe.ps1) |
| 2026-12-02 | FWN-01 Steam 下载提速 | 同一游戏对照实测完成，换区未达到有效提速 | [report.md](2026-12-02-fwn-01-steam-downloads/report.md) | [evidence/](2026-12-02-fwn-01-steam-downloads/evidence/) | [scripts/](2026-12-02-fwn-01-steam-downloads/scripts/) |
| 2026-12-02 | FWN-01.1 下载提速方案研究 | 方案已筛选，候选路径待授权实测 | [report.md](2026-12-02-fwn-01.1-solution-research/report.md) | 复用 FWN-01 及 Phase 1 | — |
| 2026-12-02 | FWN-01.2 下载提速验证 | DJMAX 内容链路达标，Steam 客户端分流复验待授权 | [report.md](2026-12-02-fwn-01.2-speed-validation/report.md) | [evidence/](2026-12-02-fwn-01.2-speed-validation/evidence/) | [scripts/](2026-12-02-fwn-01.2-speed-validation/scripts/) |
| 2026-12-02 | FWN-02 校园网络机制 | 已完成多目标直连、同对象并发、出口与七天事件对照。校园与上游的瓶颈归属待确认 | [report.md](2026-12-02-fwn-02-campus-network/report.md) | [evidence/](2026-12-02-fwn-02-campus-network/evidence/) | [scripts/](2026-12-02-fwn-02-campus-network/scripts/) |
| 2026-12-03 | FWN-02.1 直连限速与提速 | 实测跨目的路径的共享瓶颈、整文件选源和分时提速。设备配额与 Steam 分类待核对 | [report.md](2026-12-03-fwn-02.1-direct-throughput/report.md) | [evidence/](2026-12-03-fwn-02.1-direct-throughput/evidence/) | [scripts/](2026-12-03-fwn-02.1-direct-throughput/scripts/) |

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
2. 部分商店请求超时，已建连请求也曾只收到少量正文。`-21` 是 CEF 记录的症状码，分组丢包率未知。
3. Steam 日志记录约 0.9 Mbps，国内合作 CDN 单节点测得 0.3–0.5 Mbps。
4. 清华/中科大镜像为 1.1–3.0 MB/s，Cachefly 为 1.1–2.3 MB/s。结果支持目标之间有差异。
5. ICMP 路径给出了不同上游的线索，故障位置仍未知。 [Phase 0 勘误](2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md)

**未决**：校园侧 QoS 与上游互联拥塞的区分、`184.29.46.118` 偶发 9–14 ms 握手（疑似近端 SYN 代答）、雷神残留下载过滤驱动的 A/B 影响——均需管理员权限或在另一条出口复测。

**归档**：[报告](2026-12-01-steam-connectivity/report.md) · [证据](2026-12-01-steam-connectivity/evidence/) · [脚本](2026-12-01-steam-connectivity/scripts/) · [脱敏记录](2026-12-01-steam-connectivity/REDACTION.md)

---

## 2026-12-01 — Phase 1 受控实验

**背景**：Phase 0 通过现场取证审查，但根因判定未通过。本轮先以独立勘误文件处理 Phase 0 的证据问题（18 次请求的成败判定、20%/80% 的不可比、0.2% 进度算错、归档缺失 46 分钟记录、CDN 矩阵混用响应、6 连接实验无脚本、WSL2 的排除边界、MTU 判据、traceroute 越界、UDP 探针无效、脚本不可运行等 16 项），再以受控实验重新定位。

**方法**：

- 对 `.118` 的 443/80/8443 测建连时延，对两个域名与四个固定地址测两轮 HTTPS。
- 使用 6 s 和 25 s 两种建连窗口记录时延及超时。
- **并发-吞吐标定**：keep-alive、固定对象数，C=1/2/4，配合 Cachefly 对照。
- 传输前后读取 Windows 的系统级 IPv4 TCP 发送与重传计数。
- **第二协议栈**：同一终端 WSL2（Linux 6.6）跑同一组探针。
- **其它 Akamai 客户对照**：IBM / Microsoft / Apple / NVIDIA 与 Steam 同分钟对比。
- **下载审计**：从 `content_log.txt` 补齐 98 行速率序列，与 `appmanifest` 字节数交叉核对。
- 未修改任何网络配置、未解绑驱动、未抓包（均需管理员或事先授权）。

**结论**：

1. 同一终端的测量样本中，Cachefly 约 3.5 MB/s、清华约 2.8 MB/s、Apple/NVIDIA 中国节点 2.7–3.8 MB/s，Steam 静态资源样本为 25–100 KB/s。商店地址 `184.29.46.118` 多次超时。
2. `184.29.46.118` 在 80 和 443 上有长延迟，8443 未在时限内建立。`.119/.120` 和 `23.57.64.115` 的建连样本更集中。
3. 商店域名在 `.115` 完成 200 响应，在 `.118`/`.37` 两轮均超时。CDN 域名在 `.118` 有一次完整的 403，历史矩阵使用了 `-k`。
4. Windows 与 WSL2 复现相近症状，两者共享宿主网络和物理网卡。WFP、NDIS 及其它本机因素仍待对照。
5. 聚合吞吐在并发 1→4 时为 73.0→100.2 KB/s。下行丢包、普通拥塞与主动流量管理仍待区分。
6. 98.5 分钟的日志速率均值为 0.923 Mbps，清单记录 605 MB（3.86%），14:46:59 记录 `Suspended`。按 Phase 0 的 46 分钟口径估算为 1.98%。

**未决**：故障路径与机制、雷神 LWF 的影响、Phase 0 短时握手的 SYN-ACK 来源。Phase 1 的 28 次样本未复现短时握手。 [Phase 2 审查](2026-12-01-phase2-ab/report.md#phase-1-审查)

**归档**：[报告](2026-12-01-phase1-controlled-experiments/report.md) · [勘误](2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md) · [证据](2026-12-01-phase1-controlled-experiments/evidence/) · [脚本](2026-12-01-phase1-controlled-experiments/scripts/) · [脱敏记录](2026-12-01-phase1-controlled-experiments/REDACTION.md)

## 2026-12-01 — Phase 2 受控 A/B

已修订 Phase 1 的发送重传、并发吞吐和 SNI 矩阵结论，明确 DNS、MTU、WFP 与近端 SYN 代答的判断边界，并核查 Steam `Rate=30000`。当前准备了固定目标探针和配对步骤，现场实验待热点、独立设备、`WKU` 接入或解绑授权。 [报告与协作步骤](2026-12-01-phase2-ab/report.md) · [探针](2026-12-01-phase2-ab/scripts/s09_remote_probe.ps1)

## 2026-12-01 — Phase 2.1 自然恢复现场

晚间仍接入 `WKU-VPN`，同一校园解析器返回新商店地址，Steam WebHelper 已与之建立连接。旧商店地址固定复测两次超时。图片样本可达，视频仍未证实恢复，内容 CDN 日志确认晚间游戏下载有字节进展。Steam 下载速度限额关闭。本轮记录到下午 Windows 启动及晚间新 Steam 会话，恢复原因仍待验证。 [报告](2026-12-01-phase2.1-spontaneous-recovery/report.md) · [证据](2026-12-01-phase2.1-spontaneous-recovery/evidence/) · [脱敏记录](2026-12-01-phase2.1-spontaneous-recovery/REDACTION.md)
