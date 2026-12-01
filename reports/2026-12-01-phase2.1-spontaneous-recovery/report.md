# WKU-VPN × Steam Phase 2.1 自然恢复现场

2026-12-01，北京时间。用户约 23:30 看到 Steam 可以打开游戏详情，视频仍在加载，下载显示 0%。23:38:46 开始取证，先保全 WLAN、Steam 套接字和日志，随后发起少量独立请求。期间保持 Steam 主进程及网络配置，读取下载设置时仅打开独立的设置窗口。原始证据保存在采集机的 `evidence/phase21/`。 [环境快照](evidence/00-environment.json) · [脱敏记录](REDACTION.md)

**商店部分恢复，与解析应答和实际对端变化同时出现。** 同一校园解析器从下午的 `184.29.46.118` 改答 `23.63.226.116`，晚间 Steam WebHelper 与新地址建立了连接，旧地址固定复测两次超时。当前静态图片可完整接收，视频播放仍未证实，游戏内容已有实质传输。Windows 在 15:09 启动，之后仍复现故障。Steam 在 23:35 新开会话。现有证据无法区分 CDN 调度、客户端会话和时段的各自贡献。 [DNS](evidence/03-dns-wlan-A.txt) · [套接字](evidence/02-steam-tcp.json) · [固定探针](evidence/04-phase2-probe.jsonl)

## 网络环境

| 核查项 | 下午至晚间的观测 |
|---|---|
| WLAN | `WKU-VPN`、同一 Intel AX211、5 GHz/信道 36。采集机原始 BSSID 与 Phase 1 的快照一致。两次均为 99% 信号、−25 dBm。 |
| 地址与路由 | IPv4 租约在 23:36:50 记录为重新取得。同一客户端 IPv4、网关和校园 DNS 地址见于 Phase 0/1 及晚间。晚间唯一默认路由走 WLAN 的 IPv4，WLAN 无 IPv6 地址。WSL 虚拟网卡仍在线，Windows VPN 配置与额外默认路由均未检出。 |
| 代理 | 下午和晚间均为 WinINET `ProxyEnable=0`、WinHTTP 直连。晚间高级 WinHTTP 代理、PAC、自动检测关闭，采集进程无代理环境变量。Clash 服务仍在，现有 `hosts` 有效条目和 NRPT 规则均为 0。 |
| 雷神 | Phase 0/1 和晚间 `nnndisfilter` 均为 Running，`nt_nnndisfilter` 在 WLAN 上启用。Phase 2 固定探针首尾核对通过。NDIS Operational 通道关闭，期间绑定和过滤行为缺少逐时记录。 |

[晚间环境及对照结果](evidence/00-environment.json) · [Phase 0 代理基线](../2026-12-01-steam-connectivity/evidence/01-processes/proxy_dns.txt) · [Phase 1 环境](../2026-12-01-phase1-controlled-experiments/evidence/00-environment/)

## Windows 与 Steam 时间线

| 时间 | 记录 |
|---|---|
| 13:05:46–13:06:45 | Windows 启动，13:06:11 连接 `WKU-VPN`，Steam 13:06:26 启动并成功登录。Phase 0 记录商店错误页和缓慢下载。 |
| 14:46:59–14:47:32 | DJMAX（AppID 960170）下载以 `Disabled (Suspended)` 暂停。14:47:24 网络配置文件断开，随后系统关机。 |
| 15:09:30–15:10:01 | 本次 Windows 启动。15:09:55 WLAN 连回 `WKU-VPN`，有 NetworkProfile 和 NCSI 事件。此后至 23:53 的所查事件里未见另一轮系统启动、睡眠恢复或 SSID 切换。 |
| 15:53 批次 | Phase 1 仍解析到 `184.29.46.118`，商店三个 HTTPS 请求均超时，一个收到 HTTP 200 的部分正文。 |
| 约 23:30 | 用户报告详情页可见、视频仍加载、下载仍显示 0%。这是现场估计时间。 |
| 23:35:17–23:35:53 | Steam 启动并在 23:35:24 登录，客户端版本仍为 `1794536281`。访问历史显示 23:35:30 首页、23:35:47–48 详情页。23:35:31 已有首页脚本日志及慢速字体回退，23:35:53 对应详情导航附近的 CEF `LoadEnd`。 |
| 23:36:47、23:40:15 | 同一 SSID 出现 WLAN 11004/11010/11005 安全事件和 DHCP 50067/50065。下午及晚间多次出现同型事件。无配套 WLAN 8000/8001 或 NetworkProfile 10001，首次记录的详情页访问早于这两组事件。 |
| 23:38:48–23:39:42 | 首份持久化 TCP 快照中，最早一条仍存活的新商店地址连接创建于 23:38:48。CEF 同一详情页在 23:38:56 再次入历史，23:38:57 有 `LoadEnd`。 |

可复核的商店改善窗口介于 **15:53 批次仍失败**与 **23:35:30–53 出现首页脚本和详情页访问证据**之间。`LoadEnd` 和访问历史提供导航时间，用户目视提供渲染状态。两者时间精度不同。Windows 的 DNS Client Operational 日志关闭，第一份缓存读取未取得条目，无法回溯应答变更的分钟。WinINET 变更通道的 8 条记录集中在 12:13:33–40，晚间窗口无此类记录。补查覆盖至 23:53:12。 [Windows 时间线](evidence/01-windows-timeline.tsv) · [事件覆盖](evidence/01-event-coverage.json) · [Steam 会话](evidence/02-steam-sessions.txt) · [访问历史](evidence/02-store-history.json) · [下午试跑](../2026-12-01-phase1-controlled-experiments/evidence/09-remote-probe-smoketest.txt)

## DNS 与实际连接

23:42 向当前 WLAN 校园解析器各查询一次 A 记录，与 Phase 0/1 同一解析器的结果对照。

| 域名 | 下午 | 晚间 |
|---|---|---|
| `store.steampowered.com` | `184.29.46.118` | `23.63.226.116` |
| `store.akamai.steamstatic.com` | `23.55.179.24`、`23.55.179.16` | `23.220.68.{144,145,152,156,165,173}` |
| `cdn.akamai.steamstatic.com` | `23.55.179.24`、`23.55.179.9` | `23.220.68.145`、`23.220.68.157` |
| `shared.fastly.steamstatic.com`、`video.fastly.steamstatic.com` | Phase 0 的 `cdn.steamstatic.com` 已有同一个 Fastly 地址 | 两个域名均为 `146.75.123.52` |

23:39 快照中 WebHelper 有 6 条 `Established` 到 `23.63.226.116:443`，23:43 的正常解析商店请求也实连该地址。三个独立观测指向同一商店对端。套接字表没有 HTTP Host、TLS SNI 或资源 URL，无法逐条归属到详情页或子资源。`146.75.123.52:443` 也有已建连样本，该共享地址本身无法确认视频传输。 [下午 DNS](../2026-12-01-steam-connectivity/evidence/03-connectivity/dns_campus.txt) · [晚间 DNS](evidence/03-dns-wlan-A.txt) · [Steam 套接字](evidence/02-steam-tcp.json) · [独立 HTTPS](evidence/04-natural-https.jsonl)

## 出口路径

23:43 各对旧、新商店 IP 运行一次与 Phase 1 同口径的 `tracert -d -h 14 -w 900`。旧地址的第 4 跳 `60.12.37.193`、第 9–14 跳的有应答地址与 Phase 1 一致，个别跳的应答与时延有波动。新地址与旧地址共享第 2–4 跳，以及第 12–13 跳 `38.142.245.9`、`38.88.224.178`。第 1、7–11、14 跳的应答地址或应答状态有差异。两次跟踪均在 14 跳以内未到目标。TCP 实际转发和回程、公网 NAT 源地址、是否改走另一个校园出口均无直接证据。 [旧 IP 路径](evidence/03-trace-184.29.46.118.txt) · [新 IP 路径](evidence/03-trace-23.63.226.116.txt) · [Phase 1 路径](../2026-12-01-phase1-controlled-experiments/evidence/04-path/icmp_path.txt)

## Phase 2 固定 IP、TLS 与吞吐

23:40:48–23:41:55 原样执行一次 [Phase 2 的 `s09_remote_probe.ps1`](../2026-12-01-phase2-ab/scripts/s09_remote_probe.ps1)。两轮串行 IPv4 HTTPS GET，保留域名与证书校验，12 s 建连阶段、20 s 总时限、2 MiB 正文上限。`run_valid=true`，进程退出码 28 来自首个 curl 超时。下表的 TLS 为从请求开始至握手完成的累计时间。KB/s 为十进制，速度取 curl 报告的传输平均值。 [JSONL](evidence/04-phase2-probe.jsonl) · [退出状态](evidence/04-phase2-probe-exit.json)

| 固定对端 | 今晚 | 下午对照 |
|---|---|---|
| 商店 `184.29.46.118` | 2/2 建连阶段超时，均 0 B、无 TLS 完成记录 | Phase 0 失败与部分正文并存。Phase 1 固定商店矩阵两次超时，15:53 系统解析的三次 HTTPS 也未完成。 |
| 商店 `23.57.64.115` | 1/2 完整。两次均 HTTP 200，TLS 分别 1.359 s、0.777 s。第一轮 759,093 B 后总超时，第二轮 1,049,797 B、16.947 s、61.9 KB/s。 | Phase 1 固定矩阵两次完整 200，均约 1.03 MB、9.82 s、105 KB/s，TLS 0.635–0.654 s，使用 `-k`。 |
| 静态 `23.55.179.24` | 2/2 完整 200，同为 38,081 B。TLS 0.453–0.479 s，30.8–41.8 KB/s。 | Phase 0 的同节点图片样本可达，样本对象为 34,296 B。Phase 1 15:53 同对象同 IP HTTP 200，38,081 B、44.7 KB/s。 |
| 清华 `101.6.15.130` | 2/2 完整 206，均为请求的 262,144 B。TLS 0.120–0.132 s、559–590 KB/s。 | 历史清华样本采用不同载荷和窗口，速率不做等量对比。 |

正常解析商店首页实连 `23.63.226.116`，TCP 0.227 s、TLS 0.686 s、TTFB 1.486 s，收到 HTTP 200 和 329,662 B 后在 20 s 总限超时。23:49 对晚间实际访问的详情 URL 单次独立 GET 在建连阶段超时。自然解析静态图片走 `23.220.68.145`，TLS 0.271 s、TTFB 0.453 s、38,081 B 完整 200，约 79.6 KB/s。图片很小，客户端请求和背景下载也有差异，这些速率用于单个样本的对比。一次根据旧 CEF 轮转日志选取的另一个详情 URL 样本经日期核对排除在晚间详情判断之外。 [新地址测量](evidence/04-natural-https.jsonl) · [实际详情 URL 样本](evidence/04-observed-detail.json) · [排除样本](evidence/04-excluded-detail.json) · [Phase 0 HTTPS](../2026-12-01-steam-connectivity/evidence/03-connectivity/https_probe.txt) · [Phase 1 矩阵](../2026-12-01-phase1-controlled-experiments/evidence/02-sni-ip/matrix.txt)

## 游戏下载与实际限额

- **限额。** 23:51:59 在 Steam「设置 → 下载」核实「限制下载速度」关闭，无数值上限显示。下载地区为中国－宁波。「流式传输时限制下载」开启，晚间所查日志只有远程连接服务初始化，未见已建立的 Remote Play 串流。下午会话的限额开关没有同期 UI 证据。`Rate=30000` 是 Phase 2 已核对的旧连接速率字段。 [设置摘录](evidence/05-download-options-ui.txt) · [串流日志覆盖](evidence/05-remote-play-log-inventory.json) · [Phase 2 参数核查](../2026-12-01-phase2-ab/report.md#steam-rate-30000)
- **DJMAX。** 下午 Phase 1 复核均值 0.923 Mbps，暂停前清单为 605,026,672 / 15,672,752,048 B。晚间 23:37:26 从同一字节数恢复任务，23:37:41 和 23:38:42 日志为 1.893、1.890 Mbps，23:39:17 因优先级再次暂停。23:43 和 23:51 的清单仍为原来的 605,026,672 B，未能证实此任务有新持久进度。 [下午审计](../2026-12-01-phase1-controlled-experiments/evidence/07-steam-audit/) · [下载日志](evidence/05-content-log.txt) · [清单快照](evidence/05-content-manifests.json)
- **晚间游戏。** 23:39:36 进入 4,190,508,624 B 正文下载。随后速率日志为 1.469–1.893 Mbps。同一内容 CDN `dl.steam.clngaa.com` 在 23:44:47 和 23:49:49 分别记下 70,084,795 B 和 70,300,976 B，23:39:32 记录到该域名对端 `219.152.87.114:80`。该 CDN 下午也使用过，晚间会话的 CellID 仍为 199。两次清单快照仍为 0 B，字节传输由内容日志独立证实，客户端百分比的刷新机制和完整安装情况未验证。 [下载日志](evidence/05-content-log.txt) · [清单快照](evidence/05-content-manifests.json)

## 分项结论

| 功能 | 现场判定 |
|---|---|
| 商店 HTML | 部分恢复。客户端详情可见，日志及新对端连接支持。独立首页请求已收到正文但未完成，详情探针仍有超时。 |
| 静态资源 | 所测图片在新旧地址均可完整下载。新地址单次样本更快，下午也有成功样本。整页字体、脚本和所有图片的就绪状态未知。 |
| 视频 | 用户仍看到加载。近期小型 CEF 缓存样本未定位到该片源，Fastly 共用地址已建连只能证实连接。持续播放和视频 CDN 吞吐未确认。 [缓存检查范围](evidence/04-video-cache-selection.json) |
| 游戏下载 | 内容传输已有进展，仍在约 1.5–1.9 Mbps 的晚间样本范围。原 DJMAX 任务因优先级暂停，晚间游戏的全量完成未观察到。 |

今晚最清楚的变化是商店和 Akamai 静态资源的解析应答转向新地址，且 Steam 确实开始连接新的商店对端。旧商店地址仍异常，同一固定备用地址的完整样本也比下午慢。已观测的接入方式、网关、系统代理和雷神绑定没有对应的开关变化。下午的系统启动与晚间的 Steam 新会话有独立时间证据。DNS/CDN 选择、该会话的缓存和连接重建、上游路径状态、时段负载可以同时变化，本轮没有足够的配对样本将其中一项定为原因。
