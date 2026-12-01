# WKU-VPN × Steam —— Phase 1 受控实验报告

- 实验窗口：2026-12-01 15:22 → 16:04（Asia/Shanghai）
- 采集终端：Windows 11（10.0.26300），Intel AX211，WLAN `WKU-VPN`（5 GHz / ch36 / 802.11ac / 400 Mbps 接收）
- 同一终端另有 WSL2 Ubuntu（内核 6.6.87.2-microsoft-standard-WSL2）作为第二协议栈
- 状态：**未重置网络、未修改任何网络配置、未解绑驱动、未抓包**（均需管理员或事先授权）
- Phase 0 审查勘误见同目录 [`ERRATUM-phase0.md`](ERRATUM-phase0.md)
- 全部原始证据见 [`evidence/`](evidence/)，脚本见 [`scripts/`](scripts/)
- 本文已按 Phase 2 审查修订。跨网络与跨设备实验使用 [Phase 2 方案](../2026-12-01-phase2-ab/report.md)。

---

## 0. 结论摘要

### 0.1 现场观测

**C1. 同一网卡到不同目的地的样本吞吐相差逾百倍。**

| 目的地 | 路径类型 | 实测 |
|---|---|---|
| Cachefly `205.234.175.175` | 美国 | **3.30–3.57 MB/s**（31.4 MB / 8.8–9.5 s） |
| 清华镜像 `101.6.15.130` | 教育网 | **2.78 MB/s**（Phase 1 两次实测） |
| Apple `111.1.166.66` | 移动/Akamai 中国合作节点 | 页面 254,714 B，传输段约 3.8 MB/s |
| NVIDIA `112.90.90.90` | 联通/Akamai 中国合作节点 | 页面 724,632 B，传输段约 2.7 MB/s |
| IBM `23.62.105.36` | Akamai 美国 | 页面 215,472 B，传输段约 **304 KB/s** |
| Microsoft `23.55.210.102` | Akamai 美国 | 页面 201,253 B，传输段约 **141 KB/s** |
| Steam `23.57.64.115` | Steam 边缘（nginx） | 商店页 1,031,564 B，总用时 9.82 s，传输段约 **119 KB/s** |
| Steam `23.55.179.24` | Steam 内容（nginx） | **25–100 KB/s**（并发 1→4 见 C4） |
| **Steam `184.29.46.118`** | 联通→Cogent→111.87.3.x | **0–21 KB/s，且频繁无法完成** |

**C2. `184.29.46.118` 在 80 和 443 端口均出现建连延迟，几个同期对照地址更稳定。**

- 8 轮交错、6 s 阈值下，`.118:443` 8/8 建立，其中 **4/8 落在 1.2–3.3 s**，另外 4/8 约 195–250 ms。
- 12 次 25 s 阈值下，**8 次成功，4 次在约 21.0 s 返回 `WSAETIMEDOUT`**（`soerr=10060`）。
- 同一 IP 的 80 端口也出现类似延迟（`217 / 230 / 237 / 401 / 427 / 1291 / 3215 / 3243 ms`）。8443 端口 8 次均未在 6 s 内建立连接。
- 同一 `/24` 的 `.119`、`.120` 各 8/8 在 408–450 ms 建立连接。`23.57.64.115` 的 8/8 样本在 201–214 ms 建立连接。
- 建连延迟与重传时序相符。SYN、SYN-ACK 及各方向丢包率仍待验证。

**C3. 同一商店域名在不同边缘的 HTTP 结果不同。**

强制 SNI × IP 矩阵。两轮请求均使用 `--resolve` 和 `-k`，切换域名时同时改变 TLS SNI 和 HTTP Host。

| SNI \ IP | 184.29.46.118 | 184.29.46.119 | 23.57.64.115 | 23.1.17.37 |
|---|---|---|---|---|
| `store.steampowered.com` | 18 s 建连超时 ×2 | 403 @1.67–1.70 s ×2 | **200，1,031,564 / 1,031,560 B @9.82–9.83 s** | 18 s 建连超时 ×2 |
| `cdn.akamai.steamstatic.com` | 第 1 轮 18 s 建连超时。第 2 轮 **403，327 B @16.08 s，退出码 0** | 403 @1.68 s ×2 | 403 @0.84–0.86 s ×2 | 18 s 建连超时 ×2 |

`store.steampowered.com` 在 `.115` 两次完整收到 HTTP 200 的首页正文，在 `.118` / `.37` 两次建连超时。`.118` 的 CDN 域名有一次完整收到 HTTP 403 错误正文。两轮的样本量和连接状态差异不足以判定 SNI 的独立作用。

**C4. 该 Steam 静态节点在这组样本中的聚合吞吐增长有限。**

| 目标 | C=1 | C=2 | C=4 |
|---|---|---|---|
| `cdn.akamai.steamstatic.com`（38 KB 对象 ×6/流） | 73.0 KB/s | 92.7 KB/s | **100.2 KB/s** |
| Cachefly 对照 | 1.16 MB/s | — | 1.21 MB/s |

并发从 1 增至 4 时，聚合吞吐增加约 37%，本轮最高约 0.80 Mbps。共享瓶颈、拥塞、服务端行为、流量管理均待区分。

**C5. Windows TCP 计数器记录了采样窗口内本机全系统的发送与重传。**

| 测量 | 数据量 | 耗时 | 吞吐 | 系统发送分段 | 系统重传段 | 重传 / 发送 |
|---|---|---|---|---|---|---|
| Akamai 内容（16:04） | 380,810 B | 5.02 s | 75.9 KB/s | 796 | 0 | 0.000% |
| Akamai 内容（15:56，40 对象） | 1,523,240 B | 60.2 s | 25.3 KB/s | 3,842 | 6 | 0.156% |
| Cachefly（16:04） | 31,457,280 B | 9.54 s | 3.30 MB/s | 6,032 | 2 | 0.033% |
| Cachefly（15:57） | 10,485,760 B | 3.83 s | 2.74 MB/s | 1,712 | 0 | 0.000% |

计数来自 Windows `netstat -s -p tcp` 的 IPv4 系统级计数器，含其它连接。脚本分母为发送分段增量，按 Windows 定义不含重传。下载正文由远端发送，其数据段的丢失和重传无法由本机发送计数推算。撤回以 0.156% 作为丢包输入的 Mathis 估算。下行丢包与普通拥塞均仍待验证。 [Microsoft TCP 计数器定义](https://learn.microsoft.com/en-us/windows/win32/api/tcpmib/ns-tcpmib-mib_tcpstats_w2k)

**C6. 同一宿主上的 Windows 与 WSL2 复现了相近的结果。**

| 测试 | Windows | WSL2 Linux |
|---|---|---|
| `.118:443` 8 次建连 | 195, 209, 220, 250, 1225, 1230, 2294, 3218 ms | 1215, 1237, 3298, 433, 2243, 210, 210, 207 ms |
| `.118:80` 8 次建连 | 217, 230, 237, 401, 427, 1291, 3215, 3243 ms | 230, 220, 1253, 224, 213, 202, 3286, 460 ms |
| `.118:8443` | 8/8 超时 | 8/8 超时 |
| `.119:443` | 409–450 ms | 421–456 ms |
| `23.55.179.24:443` | 99–125 ms | 115–151 ms |
| store 页面 → `.115` | 1,031,564 B / 9.82 s | 1,032,106 B / 9.88 s |
| 内容节点吞吐 | 73–100 KB/s | 88 KB/s |
| 清华镜像 | 2.78–3.04 MB/s | 2.78 MB/s |

WSL2 的 Linux 探针也出现了约 1.2 s / 3.3 s 的建连时延，说明复现条件无需 Steam/CEF 或 Schannel。两组仍共享 Windows 宿主、物理网卡和出口。本机 WFP / Hyper-V 网络过滤及 NDIS LWF 的作用待独立设备或授权解绑实验验证。 [Microsoft WSL 网络说明](https://learn.microsoft.com/en-us/windows/wsl/networking)

**C7. 审计窗口内有实际下载进度，最后一条会话状态为 `Suspended`。**

```
content_log.txt 2026-12-01 速率行：98 行，13:08:08 → 14:46:37（98.5 min）
均值 0.923 Mbps（最低 0.678，最高 1.014）
appmanifest: BytesDownloaded = 605,026,672 / BytesToDownload = 15,672,752,048 = 3.86%
14:46:59  AppID 960170 state changed : ... Update Started, (Suspended)
```

按 46 分钟 × 0.9 Mbps 推算为 310.5 MB，即 **1.98%**（Phase 0 写成 0.2%）。日志于 14:46:59 记录 `Suspended`，触发原因未知。

### 0.2 未确认（本轮无法判定，需额外条件）

**U1. 路径劣化的机制和位置。**
本轮观察到不同目标表现有差异。校园接入、上游互联、CDN 或服务器行为仍待对照区分。

**U2. 雷神残留 NDIS 过滤驱动（`nnndisfilter`）是否有贡献。**
驱动仍在 Running 且绑定 WLAN。WSL2 流量同样经过该网卡，驱动的影响待授权 A/B 验证。

**U3. Phase 0 记录的 9–14 ms 握手是否为真。**
本轮对 `.118` 的 Windows 20 次 + WSL 8 次建连均高于 50 ms。`.118` 的 ICMP 样本约 198 ms，较快的 TCP 建连约 200–250 ms。Phase 0 的短时握手本轮未复现，SYN-ACK 来源仍未知。

**U4. QUIC/UDP 行为。**
本机 curl 8.18 不含 HTTP/3，未测。

### 0.3 已有证据的边界

| 假设 | 本轮能支持的判断 |
|---|---|
| 本机 Windows TCP 栈 / Schannel / Steam 客户端 | WSL2 也能复现，单一客户端组件解释力下降。共享的宿主网络与过滤组件仍待验证 |
| 443 端口特有的机制 | 80 也有建连延迟。特定端口的额外影响仍未知 |
| 近端设备代答 SYN（9–14 ms） | C2/U3：该短时握手在 28 次样本中未复现，特定端口或间歇代答仍待验证 |
| DNS 污染/劫持与 CDN 调度 | 三种查询均取得地址。固定地址后仍见建连或传输异常，故单靠 DNS 查询超时解释不了这些失败。应答真实性、DNS 分流及调度影响仍待验证 |
| 远端路径 MTU / MSS | 网关 DF 仅覆盖首跳。已收正文说明特定时刻有数据传递。故障流的包长、MSS 与 PMTU 仍未知 |
| 本地接入和目的地路径拥塞 | C1：对照目标当时有可用带宽。C5 只提供本机系统级发送计数，下行丢包和目标路径拥塞仍待验证 |
| Phase 0 的"6 连接 35 KB/s 聚合压制" | 缺少脚本和原始数据，已撤回。本轮 C4 重测为 73→100 KB/s |
| "下载 0.2% / 卡死" | C7：98.5 分钟写入 605 MB，3.86%，最后被挂起 |

---

## 1. 实验矩阵与执行记录

| 编号 | 目的 | 脚本 | 执行时间 | 样本 |
|---|---|---|---|---|
| E0 | 环境快照（只读） | `s00_environment.ps1` | 15:22:58 | 1 |
| E1 | 建连时延分档（Windows） | `s01_handshake.py` | 15:23:18–15:26:30 | 8 轮 × 10 目标 + 12 次长超时 |
| E2 | SNI × IP 受控矩阵 | `s02_sni_ip_matrix.sh` | 15:26:54–15:30:47 | 2 轮 × 8 组合 + 3 次基线 |
| E3 | TLS 与证书身份 | `s03_tls_detail.sh` / `s03b_cert_identity.sh` | 15:30:56 / 15:33 | 3 + 4 目标 |
| E4 | ICMP 路径（只作旁证） | `s04_path_hops.sh` / `s11_path_extra.sh` | 15:34:32 / 15:51:47 | 4 + 5 目标 |
| E5 | 吞吐-并发标定 | `s05_throughput_scaling.sh` | 15:38:04–15:39:10 | C=1,2,4 × 2 目标 |
| E6 | 重传统计（系统计数器） | `s06_retransmit_counters.sh` | 15:39 / 15:45 / 15:55 / 15:58 / 16:04 | 5 轮（含 2 轮被 `netstat` 反查阻塞） |
| E7 | 下载记录审计 | `s07_steam_audit.sh` | 15:22 | 98 条速率行 |
| E8 | 第二协议栈对照 | `s08_wsl_stack.sh` / `s08b_wsl_throughput.sh` | 15:46–15:48 / 15:58 | 8 轮 × 8 目标 |
| E9 | Akamai 其它客户对照 | `s10_akamai_customer_ab.sh` | 15:50:07 | 2 轮 × 6 目标 + 明文 HTTP |
| E10 | 跨设备/跨网络旧版探针（仅本机试跑） | `s09_remote_probe.ps1` | 15:53 | TCP 2 次/目标、商店 3 次，加两个下载请求 |

各请求留存的字段以原始证据为准。旧版 E10 的下载请求未记录退出码，商店与下载使用运行时的系统 DNS 结果。跨网络 A/B 使用 [Phase 2 版脚本](../2026-12-01-phase2-ab/scripts/s09_remote_probe.ps1)。

---

## 2. 逐项结果

### 2.1 E1 建连时延分档（替代 Phase 0 的"成功率"）

6 s 阈值下 10 个目标 × 8 轮交错（`01-handshake/bands_short.csv`）：

```
target                     n    ok      min   median  分布
store_vip_443              8     8      195      737  {50-500ms:4, 0.5-1.5s:2, 1.5-4s:2}
store_vip_80               8     8      217      414  {50-500ms:5, 0.5-1.5s:1, 1.5-4s:2}
store_vip_8443             8     0        -        -  {timeout:8}
store_119_443              8     8      409      422  {50-500ms:8}
store_120_443              8     8      408      412  {50-500ms:8}
store_alt_443              8     8      201      203  {50-500ms:8}
store_new_443              8     8      197      225  {50-500ms:6, 0.5-1.5s:1, 1.5-4s:1}
akamai_static              8     8       99      116  {50-500ms:8}
steam_api                  8     8      198      220  {50-500ms:8}
cachefly                   8     8      236      240  {50-500ms:8}
```

25 s 阈值、单目标 12 次（`bands_long.csv`）：

```
成功 8 次：225, 224, 226, 214, 200, 1207, 220, 232 ms
失败 4 次：21044, 21043, 21027, 21033 ms  (soerr=10060 WSAETIMEDOUT)
```

`.118` 的建连分布较宽，分别观察到约 210 ms、1.2–3.3 s 和约 21 s 超时。较长时延与 TCP 握手重试相符，握手包的方向及丢包率未知。本轮 25 s 阈值下 8/12 成功与 Phase 0 的 6 s 阈值下 4/20 成功有不同的采样时段和判定窗口。

### 2.2 E2 SNI × IP（本报告的核心对照）

见 §0.1 C3。补充细节：

- `.118` 的商店域名两轮皆停在 TCP 建连阶段（`conn=0.000000`）。CDN 域名第 2 轮 TCP、TLS、TTFB 分别为 0.205 s、11.036 s、16.076 s，收到 327 B 的 HTTP 403（`exit=0`）。
- 系统 DNS 基线（15:29:49–15:30:43）的第 1 次 `http=200 size=87,980 conn=1.24s tls=1.93s ttfb=4.83s total=18.04s exit=28`，因此 87,980 B 为超时前收到的部分正文。第 2、3 次均建连超时。
- 三种查询方式在 15:30 都返回 `184.29.46.118`，AliDNS 在 15:15 曾给出 `23.1.17.37`。`.37` 在本轮两次超过 18 s 阈值。

### 2.3 E3 谁在应答

| IP | 证书 | HTTP | 结论 |
|---|---|---|---|
| `23.57.64.115` | Let's Encrypt，`CN=store.steampowered.com`，单 SAN | `Server: nginx`，200，1.03 MB | 观察到匹配域名的证书及完整商店首页正文 |
| `184.29.46.119` | DigiCert/GeoTrust，`CN=www.ibm.com` | `Server: AkamaiGHost`，403 | 观察到不匹配域名的证书和 HTTP 拒绝 |
| `23.1.17.37` | 未取到（连接失败） | 无 | 本项探测超时 |
| `184.29.46.118` | 未取到（连接失败） | 无 | 本项探测超时。E2 另有 CDN 域名 403 |

`.119` 完成了一次错误响应（TLS 约 1.25 s、HTTP 约 1.67 s）。HTTP 探针使用 `-k`，因此可见 HTTP 403。按商店域名正常校验证书时会遇到主机名不匹配。

### 2.4 E4 ICMP 路径（只作出口指示，不作 TCP 路径证明）

`.118` 与 `.37` 的 ICMP 探针观察到相同的部分上游跳点，其它目标呈现不同的跳点组合。下表列出第 4–6 跳等可见信息，校园内网跳点已按 `REDACTION.md` 脱敏。

| 目的地 | 第 4 跳 / 第 5 跳 | 上游 | RTT 参考（目标或最近可测跳） | 结果 |
|---|---|---|---|---|
| `184.29.46.118`、`23.1.17.37` | `60.12.37.193`（联通浙江） | 219.158 → Cogent `38.142.245.x` → `111.87.3.x` | 198 ms | 不可用 |
| `184.29.46.119` | `{{PRIVATE_IP_14}}` → `131.125.11.1` | Cogent `38.99` → Level3 `154.54` | 234 ms | 403 正常 |
| `23.57.64.115`、IBM `23.62.105.36` | `{{PRIVATE_IP_10}}` → `{{PRIVATE_IP_11}}` → `{{PRIVATE_IP_12}}` | Telia `65.175` → GTT `213.200` → Akamai `23.192` | 199 ms | 商店可用 |
| Apple `111.1.166.69` | `39.172.109.1` → 移动 `112.13.191.201` | 移动 `111.0.27.226` | 10 ms | 3.8 MB/s |
| NVIDIA `112.90.90.90` | `60.12.37.193` → `221.4.0.38` | 联通 `120.80.73.229` | 38 ms | 2.7 MB/s |
| `23.55.179.24` | `122.225.234.113`（电信） | CN2 `59.43` → `202.84` | 78 ms | 25–100 KB/s |
| Microsoft `23.55.210.102` | `122.228.184.81` | 163 `202.97` → NTT `129.250` | 274 ms | 141 KB/s |

商店超时的两个地址观察到 Cogent 和 `111.87.3.x` 的相关跳点，商店请求完成的 `.115` 观察到 Telia/GTT 和 `23.192`。这组 ICMP 样本提供路径相关线索。TCP 路径、选路策略与故障位置仍待验证。

同时修正 Phase 0 的一处：`184.29.46.118` **会回 ICMP**（198–199 ms / TTL 48，4 次探测收到 3 次），并非"被过滤"。

### 2.5 E5/E6 吞吐与重传

见 §0.1 C4、C5。补充：

- 并发 1→2→4 时，按聚合值除以连接数得到的平均单流速率约为 73、46、25 KB/s，聚合值为 73.0、92.7、100.2 KB/s。
- Cachefly 在同样测试结构下 C=1 就有 1.16 MB/s，C=4 为 1.21 MB/s（受 4 MB 分片与链路瞬时状态影响）。
- `06-loss/` 中另有 0.418% 与 0.285% 两条系统级比例。原记录的前后计数行不完整，无法单独复核对应窗口。所有发送计数均无法估计目标下载流的下行丢包。

### 2.6 E7 下载记录审计

见 §0.1 C7。`rates_2026-12-01.txt` 是 98 行完整序列（Phase 0 归档里只有 7 行，见勘误 E-04）。本会话记录的 0.678–1.014 Mbps 仅描述采样速率。`Rate=30000` 的配置核查见 [Phase 2 报告](../2026-12-01-phase2-ab/report.md#steam-rate-30000)。

### 2.7 E9 其它 Akamai 客户对照

```
pass2: IBM        215,472 B  ttfb 1.54s  total 2.25s   → 传输段 ~304 KB/s
       Microsoft  201,253 B  ttfb 2.23s  total 3.66s   → 传输段 ~141 KB/s
       Apple      254,714 B  ttfb 0.08s  total 0.14s   → 传输段 ~3.8 MB/s
       NVIDIA     724,632 B  ttfb 2.02s  total 2.29s   → 传输段 ~2.7 MB/s
       Steam     13,839 B（截断）ttfb 14.36s total 15.0s → ≤21 KB/s
pass1: Microsoft 15 s 超时，0 字节；Steam 15 s 超时，0 字节
```

这些样本中 IBM/Microsoft 的传输段较两个国内目标慢。Steam 商店 `.118` 一次未在时限内建立连接，一次只收到 13,839 B。不同目标使用不同资源和路径，这组对照只能描述样本中的目的地差异。

### 2.8 E8 第二协议栈

见 §0.1 C6。WSL 的 `resolv.conf` 指向 `{{PRIVATE_IP_16}}`，仍通过同一宿主接入，作为客户端协议栈对照。

---

## 3. 假设记分卡

| # | 假设 | 支持证据 | 反对证据 | 判定 |
|---|---|---|---|---|
| H1 | 本机过滤驱动/软件干扰 | 雷神 LWF 仍 Running 且绑定 WLAN | WSL 与 Windows 均复现，二者共享宿主和网卡 | 仍待跨设备和授权解绑对照 |
| H2 | WKU-VPN 接入侧异常 | 在该 SSID 下多次观察到劣化 | 只有一个接入网络的观测 | 仍待跨网络对照 |
| H3 | 上游/互联路径异常 | `.118` 与 `.37` 的部分 ICMP 跳点相同 | ICMP 路线只作旁证，同一路线目标样本少 | 拥塞点与路径归属未定 |
| H4 | DNS/CDN 调度问题 | DNS 曾返回不同地址，固定地址后结果也有差异 | 有 DNS 应答，固定 `.118` 时仍有建连超时 | 有边缘选择差异，解析与调度机制未定 |
| H5 | 目标服务器或 CDN 行为 | `.118` 的 TLS 和 TTFB 有多秒样本 | 路径差异与边缘差异并存 | 仍待对照 |
| H6 | 主动流量管理与普通拥塞 | 并发 1→4 的聚合值为 73.0→100.2 KB/s | 系统级发送计数无法比较两种机制 | 都有可能，位置与机制未定 |

目前可以确认样本中存在按目的地表现不同的建连和传输问题。跨网络与跨设备对照可进一步约束来源，见 [Phase 2 方案](../2026-12-01-phase2-ab/report.md)。

---

## 4. 与 Phase 0 结论的差异

| Phase 0 | Phase 1 |
|---|---|
| `184.29.46.118` ICMP 被过滤 | 会回 ICMP，198 ms |
| SYN 丢包约 20% | 建连结果为不同时间与阈值下的样本，SYN 丢包率未知 |
| 6 连接聚合 35 KB/s | 已撤回。重测 C=4 为 100 KB/s |
| 故障在"联通→Cogent→日本 NTT" | ICMP 只提供候选路径，TCP 的故障位置仍未知 |
| 商店 ~16 KB/s | `.118` 有建连超时和正文未完成，`.115` 完成首页，传输段约 119 KB/s |
| 下载 46 分钟 0.2% | 46 分钟 1.98%；全程 98.5 分钟 605 MB = 3.86% |
| `-21 ERR_NETWORK_CHANGED` 是症状码 | 不变，仍是症状 |

---

## 5. 本轮未执行的操作与所需条件

| 项目 | 为什么没做 | 需要什么 | 能解决什么 |
|---|---|---|---|
| 解绑雷神 LWF 做 A/B | 待事先授权 | 本机管理员 | 观察症状是否随 WLAN 绑定状态变化 |
| 抓包（SYN 的 TTL / 重传 / ICMP） | 本轮未做 | 管理员 | 核查 9–14 ms 异常和单流重传 |
| 跨网络（手机热点）复测 | 当时无第二网络 | 手机热点 | 观察症状是否随接入网络变化 |
| 跨设备（同 SSID 另一台机）复测 | 当时无第二设备 | 第二台设备 | 观察症状是否在独立设备复现 |
| QUIC/HTTP3 | 本机 curl 无 HTTP/3 | 换用支持 H3 的客户端 | UDP 侧行为 |

后续配对实验使用 [Phase 2 协作步骤](../2026-12-01-phase2-ab/report.md#人工协作步骤) 中的同一版探针和固定阈值。

---

## 6. 证据索引

| 文件 | 内容 |
|---|---|
| `evidence/00-environment/environment.txt` | 适配器、IP、路由、DNS、MTU、绑定、驱动状态、代理、进程、Steam 清单（netsh 段因 PowerShell 解码问题为乱码，以 `wlan_utf8.txt` 为准） |
| `evidence/00-environment/wlan_utf8.txt` | SSID / BSSID / 信道 / 速率 / 信号（UTF-8） |
| `evidence/01-handshake/bands_short.csv` | 8 轮 × 10 目标的建连时延（含目标、端口、角色、退出错误） |
| `evidence/01-handshake/bands_long.csv` | `.118:443` 25 s 阈值 12 次 |
| `evidence/02-sni-ip/matrix.txt` | SNI × IP 矩阵、基线、三个解析器结果 |
| `evidence/03-tls/tls_detail.txt` | `curl -v` 全量握手与响应头 |
| `evidence/03-tls/cert_identity.txt` | 每个边缘的证书 subject/issuer/SAN |
| `evidence/04-path/icmp_path.txt` / `icmp_path_extra.txt` | 9 个目标的 ICMP 路径与逐跳 RTT |
| `evidence/05-throughput/scaling.txt` / `scaling.csv` | 并发 1/2/4 的字节数与聚合吞吐 |
| `evidence/06-loss/retransmit.txt` / `retransmit_run1.txt` / `retransmit_run3_mixed.txt` / `retransmit_long.txt` | 四次重传计数测量。`run1` 与 `run3_mixed` 含被终止的 `netstat` 反查在事后补写的块（计数器回退可见），final 与 long 为干净记录 |
| `evidence/07-steam-audit/audit.txt` | 速率序列 98 行、会话事件、清单字段、派生计算 |
| `evidence/07-steam-audit/rates_2026-12-01.txt` | 完整速率序列 |
| `evidence/08-wsl-stack/wsl_connect.txt` | Linux 栈 8 轮 × 8 目标 |
| `evidence/08-wsl-stack/wsl_throughput.txt` | Linux 栈吞吐 |
| `evidence/09-remote-probe-smoketest.txt` | 异地探针在本机的冒烟测试 |
| `evidence/10-akamai-customer/customer_ab.txt` | 6 个非 Steam/Steam 目标的对照 |
| `evidence/summary.txt` | 由 `s12_analyze.py` 从上述原始文件重新生成 |

---

## 7. 复现命令

```bash
# 环境
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/s00_environment.ps1 -OutDir evidence/phase1

# 建连时延（约 4 分钟）
python -I scripts/s01_handshake.py evidence/phase1

# SNI × IP（约 4 分钟）
bash scripts/s02_sni_ip_matrix.sh evidence/phase1

# 证书与 TLS
bash scripts/s03_tls_detail.sh evidence/phase1
bash scripts/s03b_cert_identity.sh evidence/phase1

# 路径
bash scripts/s04_path_hops.sh evidence/phase1
bash scripts/s11_path_extra.sh evidence/phase1

# 吞吐与重传
bash scripts/s05_throughput_scaling.sh evidence/phase1
bash scripts/s06_retransmit_counters.sh evidence/phase1

# 下载审计
bash scripts/s07_steam_audit.sh evidence/phase1

# 第二协议栈
wsl -d Ubuntu bash /mnt/d/Code/Fuck-WKU-Network/reports/2026-12-01-phase1-controlled-experiments/scripts/s08_wsl_stack.sh /mnt/d/Code/Fuck-WKU-Network/evidence/phase1
wsl -d Ubuntu bash /mnt/d/Code/Fuck-WKU-Network/reports/2026-12-01-phase1-controlled-experiments/scripts/s08b_wsl_throughput.sh /mnt/d/Code/Fuck-WKU-Network/evidence/phase1

# 其它 Akamai 客户对照
bash scripts/s10_akamai_customer_ab.sh evidence/phase1

# 汇总
python -I scripts/s12_analyze.py evidence/phase1 > evidence/phase1/summary.txt
```
