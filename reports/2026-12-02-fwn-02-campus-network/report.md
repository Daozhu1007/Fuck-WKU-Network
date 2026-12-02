# FWN-02 校园网络机制研究

2026-12-02，北京时间。`WKU-VPN` 上同一台电脑的 Steam 下载约 **1.88 Mb/s** 时，两条直连 Fastly 流合计 **5 秒平均 26.3 Mb/s、单秒峰值 32.9 Mb/s**。同一 Fastly 对端 IP 两次均命中缓存并返回相同字节，正文速率相隔约 4 分钟由 **2.89 降至 0.48 MB/s**。实测支持目的路径及其短时状态影响吞吐，约 2 Mb/s 的全设备下行上限与观测不相容。Steam 慢流是否命中显式限额、分类方式及瓶颈归属仍需校方和上游数据定位。 [直连矩阵](evidence/matrix-https.jsonl) · [重复测量](evidence/repeat-https.jsonl) · [Steam 同期日志](evidence/steam-background.txt)

## 为什么会慢

校方 2023–2024 学年报告记载校园骨干为 10 Gb/s 互联，国际专线、教科网及三家运营商合计出口为 6.4 Gb/s，其中有保障的国际带宽为 1.4 Gb/s。招生材料将 `WKU` 描述为国内互联网接入，将 `WKU-VPN` 描述为访问美肯及互联网资源的校园接入。2026–2027 年采购公示拟分别采购教师与学生各 600 Mb/s 的电信国际优质资源链路，列出的用途包括教学直播、选课和数据库。上述数字分别对应当年的校级设施和采购计划。当前各 SSID 可用容量与账号配置仍待核实。 [学校教学质量报告](https://www.wku.edu.cn/sites/main.prod.dpmgr.wku.edu.cn/files/2024-12/gaizhangbanwenzhoukenendaxue2023-2024xuenianbenkejiaoxuezhiliangbaogao_0.pdf#page=10) · [校园接入说明](https://admission.wku.edu.cn/sites/admission.prod.dpmgr.wku.edu.cn/files/2024-07/2024freshman1_0.pdf#page=5) · [2026–2027 年采购公示](https://www.ygcgw.com.cn/news/000669921272.html)

终端通过 `WKU-VPN` 的 Wi-Fi 接入，本机只有一条 WLAN IPv4 默认路由。学校采购公示所述跨校 IPsec 位于学校链路。约 23:00 从同一终端向公网对端发起的 ICMP 跟踪共享第 2、3 跳，随后出现三种路径分支。旧 Cachefly 路径还出现了 ARIN 登记给 Kean 的 `131.125.11.1`。这些证据支持同一 SSID 上外部目的地可以经过不同上游网络。ICMP 只显示应答的跳点，出口选择算法、每条 HTTPS 流的实际出口与回程仍需流记录验证。 [本机接入](evidence/matrix-conditions.json) · [本轮 ICMP 路径](evidence/icmp-path.txt) · [公网 RDAP](evidence/public-rdap.json) · [历史路径](../2026-12-01-steam-connectivity/evidence/10-exit-map/traces.txt) · [ICMP 路由器规范](https://www.rfc-editor.org/rfc/rfc1812.html#section-4.3.2.8)

| 公网目标 | 路径指纹 |
|---|---|
| 中科大镜像默认域名和联通域名 | 第 4 跳均有 `60.12.37.193`，到默认对端的第 10 跳为联通骨干登记地址 `219.158.44.86` |
| Fastly 内核镜像的两个常用对端 | 第 4–7 跳回复为非公网地址，第 8 跳出现 GTT 登记地址 `65.175.57.117` |
| NVIDIA 的 Akamai 对端 | 第 4 跳 `122.225.234.113` 落在 APNIC 登记给 WKU 的网段，后续出现 CN2 骨干登记地址 `59.43.65.13` |

**校方公开材料确认会单独保障教学资源。** 共享出口或互联链路忙时，一般大下载可能因竞争而变慢，也可能进入校方设置的较低权重队列。查阅的公开资料未给出学生的统一 2 Mb/s 档位或 Steam 的独立限速类别。校方 2021 年采购资料确认当时已有出口负载均衡和上网行为管理设备，当前设备和启用规则待 IT 核对。 [2021 年设备维保公示](https://www.wku.edu.cn/zh-hans/2021/01/18/52997) · [DiffServ 架构与流量调节](https://www.rfc-editor.org/rfc/rfc2475.html#section-2.3)

## 怎么限的速

22:52–22:58 在原 `WKU-VPN` 接入上做了 18 个 IPv4 HTTPS/1.1 Range 请求。正常解析、证书校验有效、每组最多 2 条连接、实收约 128 MiB。Steam 原任务继续运行，22:30–22:58 的 29 条分钟级读数中位数约 1.88 Mb/s，范围 1.66–2.20 Mb/s。吞吐表中的 MB/s 按十进制，单流按 `实收字节 / (总耗时 − TTFB)` 估算，双流按两条正文时间上共同覆盖的整秒统计。内核文件各完整样本均为 HTTP 206、同一 8 MiB 区间且 SHA-256 一致。 [矩阵](evidence/matrix-https.jsonl) · [重复](evidence/repeat-https.jsonl) · [Akamai 对照](evidence/akamai-https.jsonl) · [背景流量](evidence/steam-background.txt)

| 对照 | 观察到的速率或响应 | 判读 |
|---|---|---|
| Fastly `151.101.65.176` 单流与两条同对端并发 | 单流 2.15 MB/s，并发共同覆盖 5 秒平均 3.29 MB/s，单秒 4.11 MB/s | 该对端两条流可同时超出同轮单流读数，且同一 WLAN 仍承载 Steam |
| Fastly `151.101.129.176` 两次单流 | 同 IP、同哈希、均为 `HIT`，正文约 2.89 → 0.48 MB/s，剔除 DNS 后建连约 202 → 286 ms | 相同目的 IP 和缓存命中状态下仍可大幅波动，符合路径或服务端资源随时间变化 |
| Fastly 与中科大镜像同时下载同一片段 | 两轮共同覆盖的整秒分别平均 2.51、3.25 MB/s。中科大默认对端的完整单流为 1.04–1.39 MB/s | 外部流慢时，同一接入仍能同时传输其他目的地流量 |
| 中科大同对端两条并发 | 一条完整 206，另一条在有效 TLS 内收到 HTTP 429。其后的单流完整 206 | 一次 HTTP 层拒绝，未确定请求计量周期或聚合对象 |
| NVIDIA 的 Akamai 软件分发 | 两次同对端 `23.200.231.103`，相同 4 MiB 区间约 3.45、3.42 MB/s | Akamai 的这个服务可高速直连，品牌层面的统一低速模型不成立 |

Fastly 是 Anycast CDN，同 IP 仍可能对应不同物理节点或回程。中科大联通域名按镜像方公布的方式单流访问，取到相同字节，连接建立约 20 ms，正文 1.24 MB/s。在这组样本里，较短握手和较快正文并未绑定出现。并发实验中的 HTTP 429 是服务器或其 HTTPS 服务边缘的请求限额信号，适用范围需由服务方说明。 [系统 DNS](evidence/public-dns.json) · [Kernel.org 的 CDN 说明](https://www.kernel.org/introducing-fastly-cdn.html) · [中科大公布的镜像线路](https://mirrors.ustc.edu.cn/) · [RFC 6585 HTTP 429](https://www.rfc-editor.org/rfc/rfc6585.html#section-4)

终端的可用速率受其共享的 Wi-Fi、校园骨干、目的地对应的出口和互联路径、服务端供给及 TCP 拥塞控制共同约束。账号、设备、目的前缀或应用都有可能是校园策略的分类维度，当前能确认目的地及路径相关的表现差异，校园侧的具体匹配字段与动作未知。整形通常缓存并延迟超额包，监管可能丢弃或标记超额包，拥塞也会引起排队、丢包和 TCP 降速。判断令牌桶需看静置后可重复的突发量和持续速率。当前接收端应用字节用于估算有效吞吐，区分整形、监管和拥塞还需上下行包级数据或设备计数。 [流量调节模型](https://www.rfc-editor.org/rfc/rfc3290.html#appendix-A) · [TCP 拥塞控制](https://www.rfc-editor.org/info/rfc5681/)

此前 Phase 1 的 Steam 静态资源并发从 1 增至 4，聚合只从 73.0 增至 100.2 KB/s，且部分 Windows 和 WSL2 症状一致。Phase 2 指出系统级本机发送重传计数无法推出下载侧丢包。Phase 2.1 则记录到同一 Wi-Fi 下，Steam 商店连上新对端而旧地址仍超时。FWN-01 对实际国内内容 CDN 做过换区对照，约 231–239 KB/s。FWN-01.2 同一 Steam Akamai 内容源的直连样本 50 秒没有完整块，另一条路径上 120 秒平均 3.07 MB/s。该对照更换了公网路径和外层连接，也可能改变 CDN 实际对端。结合本轮 NVIDIA 对照，路径、具体服务或流量类别仍是候选因素，瓶颈的管理方待定位。 [Phase 1](../2026-12-01-phase1-controlled-experiments/report.md) · [Phase 2 审查](../2026-12-01-phase2-ab/report.md#phase-1-审查) · [Phase 2.1](../2026-12-01-phase2.1-spontaneous-recovery/report.md) · [FWN-01](../2026-12-02-fwn-01-steam-downloads/report.md) · [FWN-01.2](../2026-12-02-fwn-01.2-speed-validation/report.md)

## 连接不稳定与断网

回查 11 月 25 日至 12 月 2 日的七天本机事件。`WKU-VPN` 的 212 条无线安全停止记录有 143 次间隔在 1,797–1,803 秒，这 143 次附近两秒内均无 WLAN 8003 断开或 NCSI 从有网变为无网的记录。约 200 条安全停止在两秒内伴随 DHCP 收到 SSID 和缓存匹配提示。22:55:21 的一次安全事件发生在中科大下载期间，前后两秒都有正文流量，网关和公网对照也都应答。秒级观测仍可能漏过更短的停顿。 [事件配对](evidence/wlan-history.json) · [下载时序](evidence/akamai-https.jsonl) · [同期 ICMP](evidence/akamai-link.csv)

本机同一 WLAN 接口记录的 13 次 NCSI 有网到无网均为 `CapabilityReset`，其中 11 次紧邻系统关机，两次对应 12 月 2 日凌晨主动切出和切回。七天里 `WKU-VPN` 的唯一 WLAN 8003 是切出。三轮合计对网关和公网对照各采样 166 次，网关四次未应答，其中三次公网对照仍应答。短测期间没有 WLAN 8000–8003 事件。对应用所感的断网，已有证据可区分主动断开和部分目的地失败。其它接入点、认证会话、突发干扰与未复现的全站断网仍需故障发生时记录。 [七天日志](evidence/wlan-history.json) · [矩阵时序](evidence/matrix-link.csv) · [Microsoft NCSI 说明](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/troubleshoot-ncsi-guidance)

## 不依赖代理的优化与解除

| 现象 | 用户可采取的措施 | 需要校方或上游处理 |
|---|---|---|
| 只有某个下载源或 CDN 很慢 | 优先使用发行方支持的镜像或软件仓库。实测中科大镜像能以匹配的字节提供同一内核片段。已有本地副本时可用应用的授权局域网传输或离线安装 | 核对慢前缀的实际出口、互联质量及 CDN 调度，修正拥堵路径或错误分类，必要时部署经批准的院校镜像 |
| 同一接入的多类服务同时变慢 | 在 `WKU` 有覆盖且适用于所访问的资源时正常登录对照。可用已获准的校园有线接入，或咨询宿舍运营商宽带覆盖。自有蜂窝数据适合作独立对照 | 若是账号、设备或 SSID 的速率配置，公开配置口径并更正错配。若是队列持续饱和，调整分配、负载均衡或容量，让教学保障与普通流量均有可预期的服务 |
| Wi-Fi 仍显示连接但业务中断 | 发生时记录北京时间、SSID、网关、两个独立 HTTPS 站点的结果和校园认证状态。若认证门户提示会话过期，按校方页面重新登录 | 以同分钟的 AP 日志、DHCP、门户认证会话和出口记录定位。一组目标失败先查 DNS 和出口，网关与多个目标同时失败再查 AP、重传与漫游 |

本轮现场扫描只见 `WKU-VPN`，普通 `WKU`、有线、蜂窝与独立设备的配对收益尚无本轮实测。把证据交给 IT 时，最有判别力的一项是同分钟比较慢流与控制流的出口 ID、匹配到的类别、整形或监管命中以及队列利用率和丢弃计数。若同类流随队列繁忙而降速，先处理出口调度或互联。若设备有稳定的配置速率且反复命中监管，再由校方调整配置或为合规的课程下载申请相应服务级别。 [学校接入说明](https://admission.wku.edu.cn/sites/admission.prod.dpmgr.wku.edu.cn/files/2024-07/2024freshman1_0.pdf#page=5) · [WKU 信息技术中心](https://www.wku.edu.cn/zh-hans/students/suoyin) · [Steam 局域网传输](https://help.steampowered.com/zh-cn/faqs/view/46BD-6BA8-B012-CE43)

## 复核

`matrix`、`akamai`、`repeat` 每批有接入记录、HTTPS 行级计量和约 1 Hz 的 ICMP 及网卡计数。`trial_time` 与 `bytes_per_second_bin` 共用试验起点，可据 `first_body_ms`、`last_body_ms` 重算整秒并发结果。HTTPS 请求使用 curl 8.22 与 Python 3.10。三批均为 `WKU-VPN` 上单一 IPv4 默认路由，WLAN 未绑定 IPv6，既有雷神过滤驱动仍绑定。后者的贡献还需跨设备对照。 [脚本](scripts/) · [证据](evidence/) · [脱敏记录](REDACTION.md) · [校验和](MANIFEST.sha256)

在归档目录打开 PowerShell 7。把 `matrix` 换成 `akamai` 或 `repeat` 可运行相应的对照。

```powershell
.\scripts\run.ps1 -Plan matrix -OutputDir "$env:TEMP\FWN-02"
.\scripts\read-events.ps1
```
