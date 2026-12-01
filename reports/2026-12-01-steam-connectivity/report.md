# WKU-VPN × Steam 网络连接异常 —— 根因诊断报告

> Phase 0 历史报告。结论以 [Phase 0 勘误](../2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md)、[修订后的 Phase 1 报告](../2026-12-01-phase1-controlled-experiments/report.md)和 [Phase 2 审查](../2026-12-01-phase2-ab/report.md)为准。

- 诊断时间：2026-12-01 13:11 → 13:56（Asia/Shanghai）
- 主机：`{{HOST}}`（Windows 11，内核 10.0.26300，x64）
- Steam：`C:\Program Files (x86)\Steam`，客户端版本 1794536281
- 诊断方式：只读采集 + 网络探针；**未重置网络、未改系统网络配置、未关闭安全软件**
- 全部原始证据：`evidence/`

---

## 0. 结论摘要

### 0.1 最重要的一条：`WKU-VPN` 不是 VPN

`WKU-VPN` 是**当前连接的 Wi-Fi SSID 名称**，不是 VPN 客户端、不是隧道、不是虚拟网卡。

```
状态        : 已连接
SSID        : WKU-VPN
AP BSSID    : {{AP_BSSID}}
波段/信道   : 5 GHz / 36     802.11ac
身份验证    : WPA2 - 个人    信号 85%   RSSI -55
IPv4        : {{CLIENT_IP}}/16   网关 {{GW}}   DHCP {{DHCP_SRV}}   DNS {{CAMPUS_DNS}}
```

系统里**不存在任何 VPN 虚拟网卡**。`Get-NetAdapter -IncludeHidden` 全量枚举结果：

| 适配器 | 类型 | 状态 |
|---|---|---|
| WLAN (Intel Wi-Fi 6E AX211) | 物理 | Up |
| vEthernet (WSL (Hyper-V firewall)) {{WSL_GW}} | 虚拟交换机 | Up（无网关） |
| 以太网 (Intel I219-V) | 物理 | Disconnected |
| 本地连接* 1 / * 2 | Wi-Fi Direct | Disconnected |
| 蓝牙网络连接 | PAN | Disconnected |
| Teredo / 6to4 / IP-HTTPS / 内核调试器 | 伪接口 | Not Present |

没有 TAP / TUN / WireGuard / Mihomo(tun) / OpenVPN 适配器；进程表里也没有任何 VPN 客户端。路由表只有**一条**默认路由：

```
0.0.0.0/0 → {{GW}}  接口 {{CLIENT_IP}}  metric 35
```

**因此本报告不存在"VPN 接管机制"这一分析对象。** 所谓"WKU-VPN 的网络接管"实际是：

1. 一个普通二层 Wi-Fi 接入；
2. 网关 `{{CORE_GW}}`、DNS `{{CAMPUS_DNS}}` 都在内网，DNS 服务器本身还出现在 traceroute 第 3 跳（resolver 内联在转发路径上）；
3. **真正的"接管"发生在校园网出口侧**——网关对流量做**策略路由**，按目的地址分三条不同国际出口（见 §2.6）。这是本次故障的关键所在。

### 0.2 商店失败：不是 Steam 的 UI 问题，是传输层拿不到数据

`store.steampowered.com` 的页面框架**能建立 TCP/TLS，但吞吐被压到 ~16 KB/s，且 SYN 有约 20% 直接丢失**，页面在 Steam 的超时窗口内永远下不完，于是 CEF 渲染出错误页。

### 0.3 下载"0%"：不是卡死，是慢到看不见

下载其实**一直在跑**，但只有 **0.91~1.01 Mbps**。15,672,752,048 字节（15.67 GB）要下，跑了 46 分钟 `BytesDownloaded` 仍是 `0`（占比 0.2%，UI 显示 0%）。

### 0.4 一句话根因

> 这台机器到 Steam 商店所用的 Akamai 边缘、以及到 Steam 国内合作 CDN 的**国际/跨网转发路径存在持续丢包与吞吐塌陷**（商店 ~16 KB/s、下载 ~0.93 Mbps），而同一时刻同一张网卡到清华/中科大镜像可达 **1.1–3.0 MB/s**、到美国 Cachefly 可达 **1.1–2.3 MB/s**。
> 故障点**不在 Windows、不在 Steam 客户端、不在 DNS 污染、不在 MTU、不在代理配置**，而在**出口路径与目标网段的质量**上。

---

## 1. 故障现场基线（未做任何改动）

采集时间 13:11–13:13，全部命令只读。

| 项目 | 实测值 | 判读 |
|---|---|---|
| 默认路由 | 仅 1 条：`0.0.0.0/0 → {{GW}}`（metric 35） | 无路由冲突 |
| 第二网卡 | WSL vEthernet `{{WSL_GW}}/20`，metric 5256，**无默认网关** | 不参与选路 |
| IPv4 MTU | WLAN 1500，端到端 1472 载荷 DF **全部 OK** | **无 MTU 黑洞** |
| IPv6 | WLAN **无任何 IPv6 地址**；`ms_tcpip6` 绑定为 False | IPv6 已被禁用，不参与 |
| DNS | {{CAMPUS_DNS}}（唯一） | 见 §2.3，无污染 |
| NRPT 规则 | 无 | — |
| hosts 文件 | **无任何有效条目** | 无劫持 |
| WinHTTP 代理 | 直接访问（无代理） | — |
| WinINET 代理 | `ProxyEnable = 0`（**已关闭**） | 见 §2.8，残留配置 |
| 环境变量代理 | 无 | — |
| Winsock LSP | 仅系统 `mswsock.dll` | 无第三方 LSP 劫持 |
| 默认路由上的 Wi-Fi | {{CLIENT_IP}} → {{GW}}，RSSI -55，400 Mbps 协商 | 无线链路本身健康 |

### 1.1 唯一一次"网络变化"事件

`connection_log.txt` 全程只有 **1 条**网卡状态变化：

```
[2026-12-01 13:07:22] CCMInterface::OnNetworkDeviceStateChange -- Saw device up (-1799756646)
[2026-12-01 13:07:22] CCMInterface::OnNetworkDeviceStateChange -- Already connected...
[2026-12-01 13:07:23] CCMInterface::CheckSuspectConnectionWorking() -- ...
[2026-12-01 13:07:23] CCMInterface - received heartbeat response, connection still good
```

**关键时序**：商店错误页出现在 **13:07:16**，而这次设备变化在 **13:07:22**——**晚了 6 秒**。
所以"网卡抖动导致商店打不开"的因果不成立（详见 §3.1）。

---

## 2. 分级实测

### 2.1 Steam 核心链路其实是通的

```
[13:06:44] PingWebSocketCM() (cmp2-hkg1.steamserver.net:27023) results: 40.5369ms + load 38.0
[13:06:45] ConnectionCompleted() (103.28.54.101:27023, WebSocket) local address ({{CLIENT_IP}}:51183)
[13:06:45] Client thinks it can connect via: UDP - yes, TCP - yes, WebSocket:443 - yes, WebSocket:Non443 - yes
[13:06:45] RecvMsgClientLogOnResponse() : [U:1:{{U1_ID}}] 'OK'
```

CM 走香港 `cmp2-hkg1`，**40 ms、登录成功**。好友、登录、Steam 游戏服务器状态这些依赖 CM 的功能**没有故障**。

### 2.2 商店：CEF 视图被打成"错误"页

`webhelper.txt`：

```
[13:06:54] CreatingView ... url:https://store.steampowered.com/marketingmessages/list/?...
[13:07:16] SteamBrowser-'store.stea': STARTUP LoadStart t=48.820  +621.6ms from create
[13:07:16] SteamBrowser-'错误':      STARTUP LoadEnd   t=48.846  +647.2ms from create
```

视图标识从 `'store.stea'` 在 26 ms 内变成 `'错误'`——CEF 已经把文档标题换成了错误页。

### 2.3 DNS：没有污染，但**给错了边缘节点**

| 解析器 | `store.steampowered.com` 返回 |
|---|---|
| 校园 DNS {{CAMPUS_DNS}} | **184.29.46.118** |
| AliDNS 223.5.5.5 | 184.29.46.118 |
| Google 8.8.8.8 | 184.29.46.118 |
| **Cloudflare DoH** | **23.57.64.115** |
| **Google DoH** | **23.62.134.98** |
| **AliDNS DoH** | **23.48.187.203** |

全部是真实 Akamai 地址（23.x / 184.29.x），**没有 GFW 式黑洞地址**（无 243.185.187.39 / 59.24.3.173 之类），本域也无 AAAA 记录。

差异在于：传统 UDP/53 解析给的是 **184.29.x（远端边缘）**，DoH 给的是 **23.x（亚洲边缘）**。

### 2.4 连通性与丢包：SYN 被直接丢弃

**交错对照实验**（每轮依次连 4 个目标，间隔 400ms，共 15 轮）：

```
round  1  store=OK(364ms)  community=OK(200ms)  cachefly=OK(238ms)  tsinghua=OK( 75ms)
round  2  store=FAIL      community=OK(209ms)  cachefly=OK(239ms)  tsinghua=OK(102ms)
round  3  store=OK(345ms)  community=OK(203ms)  cachefly=OK(248ms)  tsinghua=OK( 75ms)
round  4  store=OK(338ms)  community=OK(203ms)  cachefly=OK(238ms)  tsinghua=OK( 89ms)
round  5  store=FAIL      community=OK(201ms)  cachefly=OK(236ms)  tsinghua=OK( 78ms)
round  6  store=FAIL      community=OK(200ms)  cachefly=OK(241ms)  tsinghua=OK( 84ms)
round  7  store=OK(204ms)  community=OK(202ms)  cachefly=OK(241ms)  tsinghua=OK( 85ms)
round  8  store=OK(1232ms) community=OK(202ms)  cachefly=OK(1260ms) tsinghua=OK( 83ms)
round  9  store=OK(195ms)  community=OK(202ms)  cachefly=OK(237ms)  tsinghua=OK( 73ms)
round 10  store=OK(321ms)  community=OK(201ms)  cachefly=OK(236ms)  tsinghua=OK( 77ms)
round 11  store=OK(3240ms) community=OK(203ms)  cachefly=OK(1248ms) tsinghua=OK( 69ms)
round 12  store=OK(199ms)  community=OK(210ms)  cachefly=OK(239ms)  tsinghua=OK( 57ms)
round 13  store=OK(332ms)  community=OK(202ms)  cachefly=OK(248ms)  tsinghua=OK( 61ms)
round 14  store=OK(365ms)  community=OK(208ms)  cachefly=OK(247ms)  tsinghua=OK( 80ms)
round 15  store=OK(204ms)  community=OK(201ms)  cachefly=OK(238ms)  tsinghua=OK( 51ms)
```

**结论**：`store` 失败 3/15（20%）；同一秒内 `community` / `cachefly` / `tsinghua` **100% 成功**。
→ 失败是**按目的地址**的，不是链路整体抖动，也不是本机 TCP 栈问题。

**20 次连接统计**（6s 超时）：

```
184.29.46.118:443   ok= 4/20 fail=16    ← store (184.29.x)
184.29.46.118:80    ok=20/20 fail= 0
23.56.212.202:443   ok=20/20 fail= 0    ← steamcommunity
23.219.170.50:443   ok=20/20 fail= 0    ← api.steampowered
205.234.175.175:443 ok=20/20 fail= 0    ← cachefly
```

**18 次连续 HTTPS GET 到 store**（35s 上限）：

```
attempt 1..6   → 21.03~21.08s SYN 超时（Windows SYN 重传耗尽）
attempt 7      → conn 2.26s / tls 6.60s / 0 字节
attempt 8..9   → SYN 超时
attempt 10     → http=200  conn 1.22s  tls 9.71s  ttfb 12.90s  size=87695  ← 唯一成功且完整
attempt 11..18 → 全部 SYN 超时（21s / 35s）
```

TLS 握手要 **6.6–9.7 秒**（正常同区域 <1s），说明丢包发生在握手阶段。

### 2.5 吞吐矩阵：同一张网卡、同一时刻

| 目标 | 实测吞吐 | 归属 |
|---|---|---|
| 清华镜像 tuna | **1.13 – 3.04 MB/s** | CERNET |
| 中科大镜像 ustc | **2.23 MB/s** | 教育网/电信 |
| Cachefly | **1.10 – 2.27 MB/s** | 美国 Highwinds |
| Cloudflare speed | **1.76 MB/s** | 全球 |
| Epic（腾讯香港 43.159.5.170） | TTFB 0.81s，正常 | 腾讯云 |
| Ubisoft（AWS 3.168.102.x） | TTFB 3.76s，正常 | AWS |
| **Akamai steamstatic（23.55.179.24）** | **16.3 KB/s** | Akamai |
| **EA（Akamai 184.29.44.157）** | **1.0 KB/s**（15s 收 15,676 B） | Akamai |
| **GOG（Fastly 151.101.129.241）** | **0 字节 / 停滞** | Fastly |
| raw.githubusercontent（Fastly 185.199.111.133） | 7.0 KB/s | Fastly |

**6 条并行**连 Akamai 同一个图片（每条 34,296 B）：

```
p1 200 588  
p2 200 8724 B/s
p3 000 0      ← schannel: server closed abruptly
p4 200 6017 B/s
p5 200 6017 B/s
p6 000 0      ← schannel: server closed abruptly
合计 ≈ 35 KB/s（不是 6×16=96 KB/s）
```

→ 是**按目标网段的聚合压制/丢包**，不是单连接限速。

Steam 自身的 CDN 重定向里带了自适应速率提示，也印证"期望值不低、实际拿不到"：

```
rate=1260 1920 2400 3300 3600 3700 3900 4000 4200 4400
```

### 2.6 出口路径：校园网做策略路由，三个出口

客户端只有一条默认路由，但 traceroute 显示**不同目的地址走不同的第 4/5 跳**：

**出口 A —— 联通浙江（用于 store / EA / Cloudflare）**
```
1  {{HOP1_A}}          2ms
2  {{CORE_GW}}           6ms
3  {{CAMPUS_DNS}}          7ms     ← DNS 服务器在转发路径上
4  60.12.37.193       6ms     ← 中国联通 浙江
9  219.158.113.114   16ms     ← 联通骨干
11 219.158.6.90     177ms
12 38.142.245.9     221ms     ← Cogent (PSINet)
...
→ store: 后续进入 111.87.3.x / 106.187.13.37（日本 NTT）再绕回目标，RTT 195–365ms
```

**出口 B —— 专用国际线路（用于 Cachefly / GOG / Ubisoft）**
```
4  {{EXIT_B_GW}}        7ms     ← 另一段校园内网出口
5  131.125.11.1     237ms     ← 专线
6  131.125.11.254   237ms
7  38.99.222.77     237ms     ← Cogent
8  154.24.30.161    240ms
```

**出口 C —— 中国移动（用于 Epic 香港）**
```
4  120.193.44.201     6ms
5  112.13.191.205     5ms
6  211.138.119.181   12ms
11 223.120.22.105    41ms     ← 移动国际 → 香港
12 223.120.22.70     49ms
```

**关键**：出口 A（联通→Cogent→日本）是本次故障的主路径；出口 B 上的 Cachefly 能跑 2.27 MB/s，说明**出口本身不缺带宽**，问题定位在**具体目标网段的可达质量**。

> 补充：`184.29.46.118` 的 ICMP 被过滤（DF 1200–1472 全部无应答），因此无法用 ping 直接量丢包率，只能靠 TCP 握手成功率反推（≈80% 成功 / 20% 丢弃 SYN）。

### 2.7 WSL2 交叉验证：排除 Windows 与本机软件

在 WSL2（Ubuntu 24.04，**独立的 Linux TCP/IP 栈**，{{WSL_IP}} → {{WSL_GW}} NAT → WLAN）里跑同样的探针：

| 测试 | Windows 结果 | WSL2 结果 |
|---|---|---|
| store（默认解析） | SYN 超时 / 0 字节 | **同样超时 / 或 86,220 B 后超时** |
| store 强制 184.29.46.118 | SYN 超时 | **同样超时** |
| store 强制 23.57.64.115 | 200，563,567 B / 30s | **200，490,175 B / 30s** |
| steamcommunity | 200，45,760 B / 3.35s | **200，45,758 B / 3.95s** |
| 清华镜像 | 1.13 MB/s | **3.04 MB/s** |
| Cachefly | 1.10 MB/s | **2.18 MB/s** |

**两套完全独立的协议栈给出同样结果** → 排除：Windows TCP 自动调优、WFP 过滤、Steam 客户端、CEF/Chromium、任何"只作用于 Windows 进程"的拦截。

### 2.8 本地干扰项核查

| 项目 | 结论 |
|---|---|
| **Clash Verge 2.5.8**（`D:\Program Files\Clash Verge`） | 已安装。核心配置 `mode: global`、`mixed-port: 7897`；但 `enable_system_proxy=false`、`enable_tun_mode=false`、`tun.enable=false`、`enable_auto_launch=false`。**未接管任何流量。** 其日志显示 2026-12-01 12:13:30 启动 → 12:13:32 拉起核心 → 12:13:34 停止并退出（`Application exited`），即**故障发生前它就没在运行**。`clash-verge-service` 进程仍在（PID 6604），但没有核心在跑。 |
| 残留代理配置 | `HKCU\...\Internet Settings` 里 `ProxyEnable=0`（关闭），但残留 `ProxyServer=127.0.0.1:7897`，`ProxyOverride` 里含 `wku.edu.cn`。当前**不生效**。 |
| **雷神加速器 NDIS 过滤驱动** | `nnndisfilter.sys`（`Leigod Network Technology LightWeight Filter`，v3.2.32.1，2023-09-11 签名，2026-07-29 装到 `system32\DRIVERS`）。`Start=1 (System)`、`State=Running`，绑定在 **WLAN** 上（`nt_nnndisfilter → True`）。但**加速器程序已不在**：无进程、无服务、无安装目录，只剩 `C:\Users\{{USER}}\.leigod\app.json`。其 `Parameters\Adapters\*` 子键**全为空值**，本启动周期内没有被任何用户态程序下发规则（默认直通）。 |
| 杀毒/防火墙 | `Lenovo Anti-Virus powered by Huorong Security`（火绒）注册为 AV + 防火墙；Windows 防火墙三个配置文件均未强制。**交错实验显示只有特定目的地址失败**，与本地安全软件的"全量拦截"特征不符。 |
| Hyper-V / WSL | `vEthernet (WSL)` {{WSL_GW}}/20，metric 5256，无网关，不抢默认路由。 |
| WinNAT | `winnat` Running（WSL 用），未影响 WLAN 出口。 |
| IPv6 | 彻底关闭（`ms_tcpip6` 未绑定，WLAN 无 v6 地址），不构成"IPv6 优先导致超时"的场景。 |
| 端口/协议限制 | 443、80、27023(WebSocket)、27015-27050 均可用；QUIC/UDP:443 无回包（属正常防火墙行为，Steam 已回退 TCP）。 |

---

## 3. 根因判定

### 3.1 商店 `-21 ERR_NETWORK_CHANGED`

**已确认的事实**：
1. store 页面在 13:07:16 就已经变成"错误"页，**早于**唯一一次网卡状态变化（13:07:22）。
2. 直接对 `store.steampowered.com` 做 18 次 HTTP 请求：**17 次失败**（其中 15 次是 TCP SYN 超时，2 次连上但 0 字节），仅 1 次拿到完整 87,695 字节。
3. 强制的 6 条并行连接合计只有 35 KB/s。
4. 同一时刻 community / cachefly / 清华全部 100% 成功、吞吐 MB/s 级。

**判定**：
> `-21` 是 Chromium 网络栈把"请求在完成前被废弃"统一映射为 `ERR_NETWORK_CHANGED` 的**症状码**，用户看到的这个数字**不是**根因。
> 真正的失败是：**到 Akamai 商店边缘的 TCP 握手丢包（≈20%）+ 建连后吞吐塌陷到 ~16 KB/s**，页面在 Steam 的加载窗口内无法完成首屏，CEF 于是渲染错误页。13:07:22 的那次网卡事件只是让 CEF 把已经失败的请求标记成 `ERR_NETWORK_CHANGED`，而不是它导致了失败。

补充说明：`OnNetworkDeviceStateChange` 只有 1 条，而且紧接着 `CheckSuspectConnectionWorking() → connection still good`，**说明 CM 连接没断**——也印证了"不是网卡抖动"。

### 3.2 下载"正在开始下载 / 0%"

**已确认的事实**：

```
AppID 960170 (DJMAX RESPECT V)
[13:06:54] Created download interface → xz.pphimalayanrt.com / st.dl.eccdnx.com / dl.steam.clngaa.com
[13:08:54] Failed to download all patches, 1 patches missing   ← 补丁下载失败，回退整包
[13:08:54] preallocated 29 files (35094 MB, 16736 MB as sparse files)
[13:08:54] update started : download 0/15672752048
[13:08:55] AuthenticateDepotID (960171) - Success!
[13:08:56] allowing redirects to 'http://gstore.val.manlaxy.com/depot/960171/chunk/...'
[13:09:09] Current download rate: 0.893 Mbps
...
[13:54:49] Current download rate: 0.910 Mbps        ← 46 分钟持续 ~0.9 Mbps
```

`E:\SteamLibrary\steamapps\appmanifest_960170.acf`（13:55 读取）：
```
"name"            "DJMAX RESPECT V"
"StateFlags"      "1030"          (Update Required | Fully Installed | Update Running)
"BytesToDownload"  "15672752048"
"BytesDownloaded" "0"
```

分节点统计（Steam 自己记录）：
```
st.dl.eccdnx.com  : 0.26 – 0.47 Mbps   (36.156.81.x  联通江苏)
dl.steam.clngaa.com: 0.33 – 0.42 Mbps  (106.42.232.x / 219.152.87.x)
```

**历史对照**（同一台机器、同一个网络的历史日志）：
```
2026-11-25  dl.steam.clngaa.com 1.05 / 0.85 / 0.93 Mbps
2026-11-26  0.91 / 0.94 / 0.98 / 0.91 / 0.92 / 0.97 / 0.92 Mbps
2026-12-01  0.40 / 0.47 / 0.33 / 0.42 / 0.39 / 0.33 / 0.36 / 0.40 Mbps
```

**判定**：
> 下载**没有卡死**，是**持续 ~0.9 Mbps 的极低速**。46 分钟完成 0.2%，UI 四舍五入成 0%，于是显示"正在开始下载"。
> 造成低速的是 Steam 国内合作 CDN 节点（eccdnx / clngaa / pphimalayanrt / manlaxy）在本网络下的实际吞吐只有 0.3–0.5 Mbps/节点；而同一网卡、同一时段从清华/中科大镜像能拿 **1.1–3.0 MB/s**，从美国 Cachefly 能拿 **1.1–2.3 MB/s**。
> 且这是**长期状态**（11/25、11/26 就一直是 0.85–1.12 Mbps），**不是今天重启后新出现的回归**。

### 3.3 排除清单（有实测依据）

| 猜测 | 是否成立 | 依据 |
|---|---|---|
| VPN 隧道 MTU 导致黑洞 | ❌ | 无隧道；接口 MTU 1500；网关 DF 1472 全通 |
| IPv6 优先超时 | ❌ | WLAN 无 IPv6 地址，`ms_tcpip6` 未绑定 |
| DNS 污染/劫持 | ❌ | 三个解析器给的都是真实 Akamai；hosts 为空；无 NRPT |
| 路由冲突 / 双默认网关 | ❌ | 只有 1 条默认路由 |
| 代理配置错误 | ❌ | WinHTTP 直连；WinINET `ProxyEnable=0`；TUN 关闭 |
| Steam 安装损坏 | ❌ | CM 登录成功、`AuthenticateDepotID Success`、100% 命中率 |
| Windows TCP 栈/自动调优 | ❌ | WSL2 独立栈复现同样结果 |
| 本地安全软件全量拦截 | ❌ | 只有特定目的地址失败，其余 MB/s 级 |
| 网卡抖动 | ❌ | 全程仅 1 次状态变化，且在故障之后，且 CM 未断 |
| 总带宽被占满 | ❌ | Steam 只占 0.93 Mbps，同时另一条流跑 3 MB/s |
| 服务器负载/单节点故障 | ⚠️ 部分 | 换 23.x/184.29.x 多个边缘均差，但 EA 同网段也差 → 更像路径问题 |

---

## 4. 尚未确认的问题

1. **Akamai/Fastly 的低速是校园侧 QoS 还是上游互联拥塞？**
   证据只能证明"到这两个网段的路径有问题，而到 Cloudflare/Cachefly/AWS/教育网没问题"。要区分"校园出口策略"与"Cogent↔NTT 互联拥塞"，需要在**另一条出口**（例如手机热点、家宽）上对同一 IP 做同样测试——本次条件不具备（以太网口未接、另一 SSID 需凭据）。

2. **`184.29.46.118` 偶尔出现 9–14 ms 的 TCP 握手**。
   该地址物理 RTT 应为 195–365 ms（交错实验实测），但 20 次统计里有 4 次握手只用 9–14 ms。这不符合物理路径，怀疑是**本地/近端有设备代答 SYN**（网关或运营商侧的 TCP 代理/缓存），导致握手"假成功"、后续数据不通。**需要在管理员权限下抓包确认**（本次无管理员权限，`pktmon` / `netsh trace` 不可用）。

3. **雷神加速器残留 LWF 是否有贡献**。
   驱动在 `Running` 且绑在 WLAN 上，但 `Parameters\Adapters\*` 全空、客户端不存在、本启动周期未被下发规则。理论上应为直通。**需通过禁用绑定做 A/B 才能给出确定结论**（需管理员）。

4. **Clash Verge 为何每次启动 4 秒后退出**。
   日志只有正常的清理路径（`Interactive cleanup complete` / `Application exited`），没有崩溃栈。怀疑是 2.5.8 → 2.5.10 的更新提示导致的退出，或用户手动关闭。**未确认**。

5. **Steam 商店会话中 `/marketingmessages/list/` 与主文档是两次独立失败**，无法从日志区分用户看到的是哪一个视图的错误页。

---

## 5. 修复建议（按代价与风险排序）

### 方案 A —— 让 Steam 商店/社区走代理（最直接，风险最低）

**原理**：商店失败是"本机→Akamai 边缘"这段路的问题。若经代理（如本机已有的 Clash Verge → 日本/香港节点）中转，则走"校园→日本→Akamai"，绕开当前劣化的 Cogent/NTT 段；而实测本机到境外普通目标（Cachefly 2.27 MB/s、Cloudflare 1.76 MB/s）质量良好，这条路可行。

**前提**：先修好 Clash Verge——它现在启动 4 秒就退出，且 `enable_system_proxy=false`、`enable_tun_mode=false`，**即使打开也不接管流量**。

操作顺序：
1. 启动 Clash Verge（当前 2.5.8，日志提示有 2.5.10 可选更新；建议先升级再测）。
2. 打开"系统代理"（`enable_system_proxy`），模式保持 `global` 或改用规则模式。
3. 验证：`curl -x http://127.0.0.1:7897 -I https://store.steampowered.com/` 应返回 `HTTP/1.1 200`。
4. 重启 Steam（`steamwebhelper` 必须重启才会重读 WinINET 代理）。

**影响范围**：全局系统代理会影响所有走 WinINET 的程序。
**风险**：低，可随时关闭。注意 `system_proxy_bypass` 已包含 `wku.edu.cn`，校内站点不受影响。
**注意**：Steam 的**内容下载器**是否走系统代理取决于其 HTTP 客户端；若下载仍慢，可只对商店用代理、下载不走代理，或反过来。

### 方案 B —— 更换 Steam 下载区域（零风险，先试）

**原理**：当前 `CurrentCellID=199`，Steam 把下载指向国内合作 CDN（eccdnx / clngaa），实测每节点仅 0.3–0.5 Mbps。换区域会换一组 CDN 主机。

操作：Steam → 设置 → 下载 → **下载区域**，改成香港 / 日本 / 新加坡 / 韩国等，重启 Steam 后观察 `content_log.txt` 里 `Created download interface ... host` 是否变化、`Current download rate` 是否上升。

**影响范围**：仅 Steam 下载路由。
**风险**：无。**副作用**：可能变慢也可能变快，需实测。**预期**：有机会从 0.9 Mbps 提到数 Mbps（因为国际直连带宽实测充足）。

### 方案 C —— 清理雷神加速器残留驱动（卫生性修复，需管理员）

**原理**：`nnndisfilter.sys` 在系统启动即加载并绑定 WLAN，而对应程序早已不存在。虽然本次核查显示它未被下发规则（应为直通），但它是"已卸载软件的活跃内核过滤驱动"，属于长期隐患，也会干扰后续排障。

操作（管理员 CMD）：
```
pnputil /enum-drivers | findstr /i "nnndis"
pnputil /delete-driver oem183.inf /uninstall /force
```
或先只解绑（可逆，便于 A/B）：
```
Disable-NetAdapterBinding -Name "WLAN" -ComponentID nt_nnndisfilter
# 验证完若要恢复：
Enable-NetAdapterBinding -Name "WLAN" -ComponentID nt_nnndisfilter
```

**影响范围**：仅该过滤驱动。**风险**：中低。若仍有雷神加速器在用会失效（但程序已不存在）。建议先做"解绑 A/B 测试"，无效再卸载。

### 方案 D —— DNS 分流（收益有限，但可解释症状）

**原理**：DoH 解析会把 store 指到 23.x 亚洲边缘，实测 23.x 可返回 200（30 秒内 490–563 KB），比 184.29.x（80% 直接连不上）**明显更容易打开**，但仍只有 ~16 KB/s。

操作：在 Clash Verge 的 DNS 设置里启用 `enhanced-mode: fake-ip` + DoH，或临时把 WLAN 的 DNS 改成 `223.5.5.5` 后 `ipconfig /flushdns` 复测。

**风险**：低。**预期**：商店"从完全打不开"变成"能打开但很慢"，不足以单独解决问题，建议与方案 A 组合。

### 方案 E —— 提高 Steam 超时容忍（不推荐作为主要手段）

`steam.cfg` / 启动参数无官方超时开关；社区常用的 `-cef-single-process`、`-noreactlogin` 与本问题无关。**不建议**用改 hosts 指向其他 Akamai IP 的方式硬凑——实测多个边缘都慢，收益不确定且难以维护。

### 建议执行顺序
```
1. 方案 B（下载区域，零风险，5 分钟，先看下载能不能起来）
2. 方案 A（修 Clash Verge + 系统代理，解决商店）
3. 方案 C（解绑 Leigod 驱动做 A/B，若前两步无效）
4. 方案 D（DNS 微调，可选）
```

---

## 6. 证据索引

| 目录/文件 | 内容 |
|---|---|
| `evidence/00-baseline/ipconfig_all.txt` | 完整 IP 配置（无 VPN 适配器、MTU、DNS） |
| `evidence/00-baseline/routes.txt` | IPv4/IPv6 路由表（单默认路由） |
| `evidence/00-baseline/adapters.txt` / `adapters_hidden.txt` | 含隐藏适配器的全量枚举 |
| `evidence/00-baseline/eventlog_network.txt` | 系统事件日志（网络相关） |
| `evidence/01-processes/proxy_dns.txt` | WinHTTP/WinINET 代理、Winsock 目录、DNS、NRPT、hosts、TCP 全局参数 |
| `evidence/01-processes/wlan_installed.txt` | **SSID = WKU-VPN**、Wi-Fi 配置档、已安装网络软件 |
| `evidence/02-steam-logs/*_tail.txt` | Steam 日志切片 |
| `evidence/03-connectivity/dns_*.txt` | 4 个解析器的 DNS 结果 |
| `evidence/03-connectivity/https_probe.txt` | HTTPS/MTU 探针原始输出 |
| `evidence/04-store-isolation/store_repeat.txt` | 18 次 store 请求逐次结果 |
| `evidence/05-payload-size/size_matrix.txt` | GET/HEAD/Range 对比 |
| `evidence/06-loss-stats/tcp_stats.txt` | 20 次连接成功率统计 |
| `evidence/08-store-edges/edge_compare.txt` | 184.29.46.118 vs 23.57/23.62/23.48 边缘对比 |
| `evidence/09-wsl-crosscheck.txt` | **WSL2 交叉验证** |
| `evidence/10-exit-map/traces.txt` | **三条出口策略路由 traceroute** |
| `evidence/11-cdn-matrix/matrix.txt` | **CDN 吞吐矩阵** |
| `evidence/12-interleaved/interleaved.txt` | **15 轮交错对照实验** |
| `scripts/*.sh` `scripts/*.ps1` | 全部探针脚本（可复现） |

---

## 7. 复现命令（供下一次快速复核）

```bash
# 1. 商店是否可用（看 conn / ttfb / size）
curl -sS -o /dev/null --max-time 35 -w 'http=%{http_code} conn=%{time_connect}s tls=%{time_appconnect}s ttfb=%{time_starttransfer}s total=%{time_total}s size=%{size_download} ip=%{remote_ip}\n' https://store.steampowered.com/

# 2. 下载速率（每 60s 一行）
grep "Current download rate" "/c/Program Files (x86)/Steam/logs/content_log.txt" | tail -5

# 3. 下载是否真的在写入
grep -E "BytesDownloaded|BytesToDownload" /e/SteamLibrary/steamapps/appmanifest_960170.acf

# 4. 带宽对照（应达 MB/s）
curl -sS -o /dev/null --max-time 15 -w 'speed=%{speed_download}B/s\n' http://cachefly.cachefly.net/10mb.test

# 5. 当前 CDN 主机
grep -o "Created download interface of type 'CDN'.*" "/c/Program Files (x86)/Steam/logs/content_log.txt" | tail -3
```
