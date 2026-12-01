# WKU-VPN × Steam —— Phase 1 受控实验报告

- 实验窗口：2026-12-01 15:22 → 15:58（Asia/Shanghai）
- 采集终端：Windows 11（10.0.26300），Intel AX211，WLAN `WKU-VPN`（5 GHz / ch36 / 802.11ac / 400 Mbps 接收）
- 同一终端另有 WSL2 Ubuntu（内核 6.6.87.2-microsoft-standard-WSL2）作为第二协议栈
- 状态：**未重置网络、未修改任何网络配置、未解绑驱动、未抓包**（均需管理员或事先授权）
- Phase 0 审查勘误见同目录 [`ERRATUM-phase0.md`](ERRATUM-phase0.md)
- 全部原始证据见 [`evidence/`](evidence/)，脚本见 [`scripts/`](scripts/)

---

## 0. 结论摘要

### 0.1 已确认（可直接复现，且排除了本机因素）

**C1. 同一分钟、同一网卡、同一协议栈，到不同目的地的吞吐相差 100 倍以上。**

| 目的地 | 路径类型 | 实测 |
|---|---|---|
| Cachefly `205.234.175.175` | 美国 | **3.30–3.57 MB/s**（31.4 MB / 8.8–9.5 s） |
| 清华镜像 `101.6.15.130` | 教育网 | **2.78 MB/s**（Phase 1 两次实测） |
| Apple `111.1.166.69` | 移动/Akamai 中国合作节点 | 页面 254,714 B，传输段约 3.8 MB/s |
| NVIDIA `112.90.90.90` | 联通/Akamai 中国合作节点 | 页面 724,632 B，传输段约 2.7 MB/s |
| IBM `23.62.105.36` | Akamai 美国 | 页面 215,472 B，传输段约 **304 KB/s** |
| Microsoft `23.55.210.102` | Akamai 美国 | 页面 201,253 B，传输段约 **141 KB/s** |
| Steam `23.57.64.115` | Steam 边缘（nginx） | 商店页 1,031,564 B / 9.82 s ≈ **117 KB/s** |
| Steam `23.55.179.24` | Steam 内容（nginx） | **25–100 KB/s**（并发 1→4 见 C4） |
| **Steam `184.29.46.118`** | 联通→Cogent→111.87.3.x | **0–21 KB/s，且频繁无法完成** |

**C2. `184.29.46.118:443`（解析器当前给商店的地址）不稳定，但失败是"每个 IP"的，不是"每个端口"或"每个域名"的。**

- 8 轮交错、6 s 阈值：`.118:443` 8/8 建立，但 **4/8 落在 1.2–3.3 s**（即发生过 SYN 重传），另外 4/8 约 195–250 ms（正常 RTT）。
- 12 次 25 s 阈值：**8 次成功，4 次在 21.0 s 放弃**（`soerr=10060`，Windows SYN 重传耗尽）。
- **同一 IP 的 80 端口出现同样的 1.2–3.3 s 事件**（`217 / 230 / 237 / 401 / 427 / 1291 / 3215 / 3243 ms`）→ 不是 443 端口专属策略。
- **同一 IP 的 8443 端口 8/8 无应答** → 本机/近端不存在"所有端口都代答"的代理。
- 同一 `/24` 的 `.119`、`.120` 8/8 稳定在 408–450 ms；`23.57.64.115` 8/8 稳定在 201–214 ms。
- 结论：丢包跟随 **目的 IP**（`.118`），而不是端口、不是 SNI、不是本机。

**C3. 失败与 SNI 无关，只与目的 IP 有关。**

强制 SNI × IP 矩阵（`--resolve`，2 轮）：

| SNI \ IP | 184.29.46.118 | 184.29.46.119 | 23.57.64.115 | 23.1.17.37 |
|---|---|---|---|---|
| `store.steampowered.com` | 18 s 超时 ×2 | 403 @1.67 s ×2 | **200，1,031,564 B @9.82 s** ×2 | 18 s 超时 ×2 |
| `cdn.akamai.steamstatic.com` | 18 s 超时 ×2 | 403 @1.68 s ×2 | 403 @0.86 s ×2 | 18 s 超时 ×2 |

同一分钟里，`store.steampowered.com` 在 `.115` 上**能完整加载**（1.03 MB，200 OK），在 `.118` / `.37` 上**完全不可用**。因此 15:26 起"商店打不开"不是 DNS 解析失败、不是证书问题、不是客户端问题，而是**被调度到了一个不可用的边缘**。

**C4. Steam 内容节点的吞吐随并发不增长，封顶约 100 KB/s。**

| 目标 | C=1 | C=2 | C=4 |
|---|---|---|---|
| `cdn.akamai.steamstatic.com`（38 KB 对象 ×6/流） | 73.0 KB/s | 92.7 KB/s | **100.2 KB/s** |
| Cachefly 对照 | 1.16 MB/s | — | 1.21 MB/s |

连接数增加 4 倍，聚合吞吐只增加 37%，且**始终低于 0.81 Mbps**；同一时刻对照目标在 1.2 MB/s 以上。

**C5. 吞吐塌陷期间 TCP 重传率极低（0–0.16%），不是典型的"丢包把窗口打崩"。**

| 测量 | 数据量 | 耗时 | 吞吐 | 发送分段 | 重传 | 比例 |
|---|---|---|---|---|---|---|
| Akamai 内容（16:04） | 380,810 B | 5.02 s | 75.9 KB/s | 796 | 0 | 0.000% |
| Akamai 内容（15:58，40 对象） | 1,523,240 B | 60.2 s | 25.3 KB/s | 3,842 | 6 | 0.156% |
| Cachefly（16:04） | 31,457,280 B | 9.54 s | 3.30 MB/s | 6,032 | 2 | 0.033% |
| Cachefly（15:58） | 10,485,760 B | 3.83 s | 2.74 MB/s | 1,712 | 0 | 0.000% |

按 Mathis 估算，0.156% 丢包 + 210 ms RTT 对应的单流上限约 176 KB/s，而实测 25 KB/s。**丢包可以解释一部分，但不足以解释全部**；不过计数器是系统级、样本也小，这条只能作为指示，不能作为定论。

**C6. 两套完全独立的协议栈给出几乎相同的数字 —— 本机 Windows 侧被排除。**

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

连"偶发 1.2 s / 3.3 s"这种细粒度特征都一致。Schannel、WFP、Windows TCP 自动调优、Steam/CEF、任何**只作用于 Windows 用户态**的拦截，全部排除。

**C7. 下载从未卡死，Phase 0 的进度数字算错了。**

```
content_log.txt 2026-12-01 速率行：98 行，13:08:08 → 14:46:37（98.5 min）
均值 0.923 Mbps（最低 0.678，最高 1.014）
appmanifest: BytesDownloaded = 605,026,672 / BytesToDownload = 15,672,752,048 = 3.86%
14:46:59  AppID 960170 state changed : ... Update Started, (Suspended)
```

46 分钟 × 0.9 Mbps = 310.5 MB = **1.98%**（Phase 0 写的 0.2% 错了一个数量级）。下载在 14:46:59 被 Steam 自行挂起，不是失败退出。

### 0.2 未确认（本轮无法判定，需额外条件）

**U1. 限速/劣化发生在校园出口、运营商互联，还是 Steam 侧。**
本轮能证明"到这些目的的路径慢、到另一些快"，但**没有第二个网络视角**，无法在路径之外复测同一条流。

**U2. 雷神残留 NDIS 过滤驱动（`nnndisfilter`）是否有贡献。**
驱动仍在 Running 且绑定 WLAN；WSL2 的流量同样经过该网卡，所以 WSL 交叉验证**不能**排除它。需要解绑 A/B（管理员，未执行）。

**U3. Phase 0 记录的 9–14 ms 握手是否为真。**
本轮对 `.118` 的 Windows 20 次 + WSL 8 次建连，**没有一次低于 50 ms**；`.118` 的 ICMP 现在是 198 ms、TCP 建连 200–250 ms，两者一致。该异常未复现，也未能解释。

**U4. QUIC/UDP 行为。**
本机 curl 8.18 不含 HTTP/3，未测。

### 0.3 已证伪

| 假设 | 证伪依据 |
|---|---|
| 本机 Windows TCP 栈 / Schannel / Steam 客户端 | C6：WSL2 数字几乎相同 |
| 443 端口被针对性拦截/代理 | C2：同一 IP 的 80 端口同样丢 SYN，8443 则完全无应答 |
| 近端设备代答 SYN（9–14 ms） | C2/U3：对 `.118` 的 20+8 次建连无一次 <50 ms；ICMP 与 TCP RTT 一致 |
| DNS 污染/劫持 | 三个解析器返回的都是真实可路由地址，且都能建连 |
| MTU 黑洞 | 1.03 MB 页面可在 `.115` 完整到达；87 KB/563 KB 响应体在 Phase 0 也到达过 |
| 链路带宽被占满 | C1：同一分钟对照目标 3.5 MB/s |
| 普通拥塞（丢包驱动） | C5：重传率 0–0.16%，吞吐却只有 25–100 KB/s |
| Phase 0 的"6 连接 35 KB/s 聚合压制" | 无脚本无原始数据，已撤回；本轮 C4 重测为 73→100 KB/s |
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
| E10 | 跨设备/跨网络探针（已交付，未在异地执行） | `s09_remote_probe.ps1` | 15:53 冒烟测试 | 2 次/目标 |

每次请求的原始字段都在证据文件里：时间戳、目标 IP、端口、SNI、http 状态、`time_connect`、`time_appconnect`、`time_starttransfer`、`time_total`、`size_download`、curl 退出码。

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

**判读**：`.118` 的建立时延是**三峰**的 —— 约 210 ms（物理 RTT）、约 1.2–3.3 s（一次或多次 SYN 重传）、21 s（三次 SYN 全部丢失，协议栈放弃）。控制目标全部是窄分布、单峰。这是"该目的地址的 SYN 被间歇丢弃"的直接形态，但丢包比例随时段变化（本轮 8/12 成功，Phase 0 的 6 s 阈值下 4/20），**不能用一个固定百分数描述**。

### 2.2 E2 SNI × IP（本报告的核心对照）

见 §0.1 C3。补充细节：

- `.118` 两次 rep 都是在 TCP 阶段就 18 s 超时（`conn=0.000000`），说明是建连失败而非 TLS 失败。
- 基线（系统 DNS，15:29:49–15:30:43）：attempt 1 `http=200 size=87,980 conn=1.24s tls=1.93s ttfb=4.83s total=18.04s exit=28`；attempt 2/3 18 s 超时。**即使连上，88 KB 也要 13 s 才传完，约 6.7 KB/s。**
- 三个解析器在 15:30 同时给出 `184.29.46.118`；但 15:15 时 AliDNS 曾给出 `23.1.17.37`。同一域名的解析结果在 15 分钟内发生了变化，而 `.37` 实测同样不可用（18 s 超时）。

### 2.3 E3 谁在应答

| IP | 证书 | HTTP | 结论 |
|---|---|---|---|
| `23.57.64.115` | Let's Encrypt，`CN=store.steampowered.com`，单 SAN | `Server: nginx`，200，1.03 MB | 合法商店响应；证书为域名签发，排除中间人 |
| `184.29.46.119` | DigiCert/GeoTrust，`CN=www.ibm.com` | `Server: AkamaiGHost`，403 | 共享 Akamai 边缘，未承载该站点 |
| `23.1.17.37` | 未取到（连接失败） | 无 | 不可用 |
| `184.29.46.118` | 未取到（连接失败） | 无 | 不可用 |

`.119` 上出现 IBM 的证书，是 Akamai 共享边缘按 SNI 回落到默认证书的正常现象，同时也说明**该边缘本身是健康的**（TLS 1.25 s、HTTP 1.67 s 完成）。

### 2.4 E4 ICMP 路径（只作出口指示，不作 TCP 路径证明）

`.118` 与 `.37` 走同一条出口；`.115`、`.119`、IBM、Apple、NVIDIA 各走不同出口。按第 4–6 跳可分出至少 7 条（校园内网跳点已按 `REDACTION.md` 的 `{{PRIVATE_IP_n}}` 脱敏）：

| 目的地 | 第 4 跳 / 第 5 跳 | 上游 | RTT 参考（目标或最近可测跳） | 结果 |
|---|---|---|---|---|
| `184.29.46.118`、`23.1.17.37` | `60.12.37.193`（联通浙江） | 219.158 → Cogent `38.142.245.x` → `111.87.3.x` | 198 ms | 不可用 |
| `184.29.46.119` | `{{PRIVATE_IP_14}}` → `131.125.11.1` | Cogent `38.99` → Level3 `154.54` | 234 ms | 403 正常 |
| `23.57.64.115`、IBM `23.62.105.36` | `{{PRIVATE_IP_10}}` → `{{PRIVATE_IP_11}}` → `{{PRIVATE_IP_12}}` | Telia `65.175` → GTT `213.200` → Akamai `23.192` | 199 ms | 商店可用 |
| Apple `111.1.166.69` | `39.172.109.1` → 移动 `112.13.191.201` | 移动 `111.0.27.226` | 10 ms | 3.8 MB/s |
| NVIDIA `112.90.90.90` | `60.12.37.193` → `221.4.0.38` | 联通 `120.80.73.229` | 38 ms | 2.7 MB/s |
| `23.55.179.24` | `122.225.234.113`（电信） | CN2 `59.43` → `202.84` | 78 ms | 25–100 KB/s |
| Microsoft `23.55.210.102` | `122.228.184.81` | 163 `202.97` → NTT `129.250` | 274 ms | 141 KB/s |

**判读**：校园侧确实按目的地址分流到多条上游线路（这一点 Phase 0 的推断方向成立）。**相关性**是：两个不可用的商店地址同走"Cogent → 111.87.3.x"；可用的商店地址走"Telia/GTT → 23.192"。但 ICMP 路径不等于 TCP 路径，本项只能作为**候选解释**，不能作为故障位置证明。

同时修正 Phase 0 的一处：`184.29.46.118` **会回 ICMP**（198–199 ms / TTL 48，4 次探测收到 3 次），并非"被过滤"。

### 2.5 E5/E6 吞吐与重传

见 §0.1 C4、C5。补充：

- 并发 1→2→4 时，**单流速率**从 73 KB/s 降到 46 KB/s 再降到 25 KB/s，而**聚合**几乎不动。
- Cachefly 在同样测试结构下 C=1 就有 1.16 MB/s，C=4 为 1.21 MB/s（受 4 MB 分片与链路瞬时状态影响）。
- 重传计数器为系统级，窗口内还包含其它进程流量；`segments_sent_delta` 因此被稀释。四次独立测量中，Akamai 侧为 0、0、0.156%，Cachefly 侧为 0、0.033%，方向一致：**重度丢包不是吞吐塌陷的主要机制**。

### 2.6 E7 下载记录审计

见 §0.1 C7。补充：`rates_2026-12-01.txt` 是 98 行完整序列（Phase 0 归档里只有 7 行，见勘误 E-04）。会话内速率非常平稳（0.678–1.014 Mbps，标准差很小），**这种平稳度本身更像被限速，而不是丢包随机波动**——但这是观察，不是证明。

### 2.7 E9 其它 Akamai 客户对照

```
pass2: IBM        215,472 B  ttfb 1.54s  total 2.25s   → 传输段 ~304 KB/s
       Microsoft  201,253 B  ttfb 2.23s  total 3.66s   → 传输段 ~141 KB/s
       Apple      254,714 B  ttfb 0.08s  total 0.14s   → 传输段 ~3.8 MB/s
       NVIDIA     724,632 B  ttfb 2.02s  total 2.29s   → 传输段 ~2.7 MB/s
       Steam     13,839 B（截断）ttfb 14.36s total 15.0s → ≤21 KB/s
pass1: Microsoft 15 s 超时，0 字节；Steam 15 s 超时，0 字节
```

**判读**：慢的不止 Steam——Akamai 美国线路上的 IBM/Microsoft 也只有 141–304 KB/s，比同分钟的 Cachefly/清华低一个数量级；但 **Steam 的两个自有边缘（`.115` 117 KB/s、`23.55.179.24` 25–100 KB/s）和 `.118`（≤21 KB/s + SYN 丢失）又低一个数量级**。所以至少有两层劣化：

- **第一层**：到 Akamai 美国网段的整体吞吐被压到 0.1–0.3 MB/s 量级；
- **第二层**：Steam 商店 VIP `.118`（及 `.37`）另有建连丢包与多秒 TLS，导致页面完全打不开。

### 2.8 E8 第二协议栈

见 §0.1 C6。WSL 的 `resolv.conf` 指向 `{{PRIVATE_IP_16}}`，但解析与 Windows 同源；这不是独立网络，只是独立协议栈。

---

## 3. 假设记分卡

| # | 假设 | 支持证据 | 反对证据 | 判定 |
|---|---|---|---|---|
| H1 | 本机过滤驱动/软件干扰 | 雷神 LWF 仍 Running 且绑定 WLAN | WSL 与 Windows 数字几乎相同；同刻对照目标 3.5 MB/s；0 重传 | **部分证伪**：Windows 用户态与 TCP 栈排除；NDIS LWF 未排除 |
| H2 | WKU-VPN 校园网络侧异常 | 6 条出口按目的地址分流，全部由校园网关决定 | 同一出口/同一 RTT 的目标表现差异极大（`.119` 正常） | **未确认**（无法与 H3 分离） |
| H3 | 上游/互联路径异常 | 两个不可用的商店地址同走 Cogent→111.87.3.x；可用地址走 Telia/GTT | 仅 2 个样本落在该路径；ICMP 非 TCP 路径 | **未确认，但证据最集中** |
| H4 | DNS/CDN 调度问题 | 同一域名 15 分钟内解析到 3 个不同地址；`.118`/`.37` 坏、`.115` 好 | 解析结果都是真实地址，非污染 | **确认"调度放大效应"**，非"DNS 故障" |
| H5 | 目标服务器自身异常 | `.118` TLS 5.7–11.5 s、TTFB 14 s，同分钟 `.115` TLS 0.61 s | `.37` 是另一个边缘，也同样坏，且与 `.118` 同路径 | **不能排除，不能独立成立** |
| H6 | 主动流量管理与普通拥塞 | 聚合封顶 ~100 KB/s 且与并发无关；重传 0–0.16%；对照目标 3.5 MB/s | 0.156% 丢包在 210 ms RTT 下仍能解释约 176 KB/s，实测 25 KB/s，差距不足以完全排除丢包 | **"速率被限制"强于"普通拥塞"，但限制点未知** |

**一句话**：本轮把问题从"整条链路坏"收窄成"**按目的地分层的速率与可达性劣化**"，并排除了本机；但"限制发生在校园出口、运营商互联还是 Steam 侧"这一步，**必须**有第二个网络视角才能定。

---

## 4. 与 Phase 0 结论的差异

| Phase 0 | Phase 1 |
|---|---|
| `184.29.46.118` ICMP 被过滤 | 会回 ICMP，198 ms |
| SYN 丢包约 20% | 丢包随分钟变化（8/12 成功 ↔ 4/20 成功），不能用固定比例描述 |
| 6 连接聚合 35 KB/s | 撤回；重测 C=4 为 100 KB/s |
| 故障在"联通→Cogent→日本 NTT" | 路径相关成立，但只到"候选"级别；且新增"到 Akamai 美国整体偏慢"这一层 |
| 商店 ~16 KB/s | 分两种情况：`.118` ≤21 KB/s（且常打不开）；`.115` 117 KB/s（可打开） |
| 下载 46 分钟 0.2% | 46 分钟 1.98%；全程 98.5 分钟 605 MB = 3.86% |
| `-21 ERR_NETWORK_CHANGED` 是症状码 | 不变，仍是症状 |

---

## 5. 本轮未执行的操作与所需条件

| 项目 | 为什么没做 | 需要什么 | 能解决什么 |
|---|---|---|---|
| 解绑雷神 LWF 做 A/B | 修改系统网络配置，须事先授权 | 管理员 | H1 的最后一环 |
| 抓包（SYN 的 TTL / 重传 / ICMP） | `pktmon`/`netsh trace` 需管理员 | 管理员 | 9–14 ms 异常、丢包发生位置 |
| 跨网络（手机热点）复测 | 当前无第二网络 | 手机热点 | 区分校园侧与上游/目的地 |
| 跨设备（同 SSID 另一台机）复测 | 当前无第二设备 | 第二台设备 | 区分设备相关与网络相关 |
| QUIC/HTTP3 | 本机 curl 无 HTTP/3 | 换用支持 H3 的客户端 | UDP 侧行为 |

### 已备好的命令（**未执行**，需授权）

```powershell
# 1) 雷神 LWF 解绑 A/B（可逆），需要管理员
Disable-NetAdapterBinding -Name "WLAN" -ComponentID nt_nnndisfilter
# 复测 s01/s05/s06 后恢复：
Enable-NetAdapterBinding -Name "WLAN" -ComponentID nt_nnndisfilter

# 2) 抓包（管理员）。只抓本机与目标之间的 SYN/SYN-ACK，不采集他人通信
pktmon filter remove
pktmon filter add -i 184.29.46.118 -p 443
pktmon start --capture --pkt-size 128 -f C:\temp\p1.etl
# 复现一次 s01 后
pktmon stop
pktmon etl2txt C:\temp\p1.etl -o C:\temp\p1.txt
```

### 已备好的异地探针（拿到第二网络/第二设备后直接跑）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\s09_remote_probe.ps1
```

按 A（本机 + WKU-VPN，已有）、B（另一设备 + WKU-VPN）、C（本机 + 热点）、D（本机 + 有线）四组各跑一次，对比 `tcp store_vip` 的 `ok/median/samples` 与 `akamai_static/cachefly` 的 `speed` 即可判定归属。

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
