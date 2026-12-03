# FWN-02.1 WKU-VPN 直连限速与提速

2026-12-03，北京时间。Fastly 主流稳定在约 **33 Mb/s** 后，加入同址、另一 Fastly 地址或清华镜像的下载，主流都会让出带宽，竞争流退出后恢复。这把共享瓶颈的实测范围扩展到了不同目的路径。同期 DJMAX 的 29 个分钟级 Steam 读数中位数为 **1.855 Mb/s**，范围 1.655–2.984 Mb/s。Steam 慢流的瓶颈仍需沿实际内容路径定位。 [竞争实验](evidence/scope/https.jsonl) · [Steam 客户端日志](evidence/steam-client.txt)

## 共享瓶颈与作用范围

FWN-02 记录了同一 Fastly 地址从 2.89 变为 0.48 MB/s，也观察到不同用途的流量可以共存。本轮先复跑原矩阵的重复测量，Fastly 与中科大单流正文分别为 22.94 与 9.86 Mb/s。随后保持 Fastly 主流连接，约第 7 秒加入一条竞争流，9 秒后结束。主流和同对端竞争流均为有效 TLS 下命中缓存的内核文件 Range，Fastly 回复的缓存机均位于 LGA。主流、竞争流和停止后的计量窗分别取试验起点后的第 2–7、9–15、17–24 秒，区间右端点不计。 [FWN-02](../2026-12-02-fwn-02-campus-network/report.md) · [复跑](evidence/calibration/https.jsonl) · [时序一](evidence/pulse/https.jsonl) · [时序二](evidence/pulse-tuna/https.jsonl)

| 北京时间 | 竞争源 | 主流前段 | 主流 + 竞争流 | 主流后段 |
|---|---|---:|---:|---:|
| 19:04:34 | 同一 Fastly 地址 | 18.62 | 15.15 + 15.66 | 33.31 |
| 19:13:50 | 同一 Fastly 地址 | 33.01 | 19.55 + 13.47 | 33.01 |
| 19:14:19 | 清华镜像 | 3.85 | 7.41 + 10.97 | 9.92 |
| 19:14:47 | 清华镜像 | 2.53 | 3.13 + 9.85 | 13.86 |
| 19:15:15 | 同一 Fastly 地址 | 33.02 | 15.69 + 16.75 | 33.03 |

单位为 Mb/s。19:13:50 这一轮共同覆盖的 8 个整秒里，两条流合计 **32.87–33.13 Mb/s**，原连接先让出约 13.5 Mb/s，再拿回约 13.5 Mb/s。19:03:10 的同地址并发只有 12.39 Mb/s，独跑也有明显波动。清华加入时仍约 10–11 Mb/s，原 Fastly 流处于低速状态。此处能识别某些样本里共享的吞吐上沿，具体队列及管理方需结合其他目的地址和设备计数。 [秒级数据](evidence/pulse-tuna/https.jsonl) · [网关和网卡采样](evidence/pulse-tuna/link.csv)

后续以主流连续 3 个完整秒达到至少 29 Mb/s 为门槛，再加入另一地址。保持原连接，四次均看到竞争流退出后主流恢复。对照包括同一域名的另一 Fastly 地址 `151.101.193.176`（NYC 缓存）和清华 `101.6.15.130`。这支持高负载时两条目的路径会竞争共同资源。瓶颈可能位于终端接入、校园出口或路径的其他共享部分。 [门槛实验](evidence/scope/https.jsonl) · [链路采样](evidence/scope/link.csv)

| 北京时间 | 加入的来源 | 主流前 3 秒 | 主流 + 竞争流 | 竞争流退出后主流 |
|---|---|---:|---:|---:|
| 19:24:19 | 清华镜像 | 32.98 | 24.32 + 3.98 | 32.66 |
| 19:24:54 | 另一 Fastly IPv4 | 33.03 | 25.42 + 5.04 | 31.28 |
| 19:25:29 | 另一 Fastly IPv4 | 32.86 | 14.03 + 14.73 | 32.26 |
| 19:26:04 | 清华镜像 | 32.06 | 23.82 + 7.84 | 31.79 |

并发值只统计两条流都覆盖的完整秒。退出后的值从竞争流最后收到正文后的下第二个整秒起取 4 秒，单位为 Mb/s。 [门槛实验原始计量](evidence/scope/https.jsonl)

后续 ICMP 跟踪在前三跳出现同一组应答，第 4 跳起分叉。Fastly `.65.176` 第 8 跳出现 GTT 登记的 `65.175.57.117`，`.193.176` 第 5 跳出现 Kean 登记的 `131.125.11.1`，清华第 4 跳为 `60.12.37.193`。这是不同路径的旁证，HTTPS 的逐流转发、回程与瓶颈位置还需流记录。门槛实验期间网关应答 149/150，中位往返 3 ms，WLAN 无 8000–8003 事件。 [本轮路径](evidence/icmp-path.txt) · [FWN-02 地址登记](../2026-12-02-fwn-02-campus-network/evidence/public-rdap.json) · [链路采样](evidence/scope/link.csv)

## 流量整形

固定 Fastly IPv4 做了 16 秒传输，前一笔结束后分别间隔 2、25、25、2 秒。两次 2 秒间隔的末 5 个完整秒中位数约 33.0 Mb/s，两次 25 秒间隔约 10.4 和 9.4 Mb/s。长间隔也没有呈现更大的起始超额流量。探针间隔内 Steam 继续下载，连接和 CDN 缓存机也会变动。现有时序可以说明共享上沿和短时供给变化，尚不足以识别令牌桶、排队整形或超额丢弃。先前本机 TCP 发送重传计数也无法量化下行丢包。 [静置实验](evidence/burst/https.jsonl) · [Phase 2 审查](../2026-12-01-phase2-ab/report.md#下载方向丢包与普通拥塞) · [RFC 3290](https://www.rfc-editor.org/rfc/rfc3290.html#appendix-A)

## 应用分类和协议

- 中科大两个官方域名的六次交错请求固定到共同 DNS 地址 `218.104.71.170`，证书有效且每次收到相同 8 MiB。默认域名和联通域名的正文中位数为 **11.35、11.16 Mb/s**。这组数据约束该服务上域名变化的影响，Steam 的应用分类仍待核对。 [域名配对](evidence/aliases/https.jsonl)
- 同一 DJMAX depot 清单的三个块，直连 Akamai 和东京缓存共六次均未收齐。五次 HTTP 200 有部分正文，其中按正文时长折合约 0.07–0.29 Mb/s。Steam 实际使用的两个国内 CDN 对独立探针返回 HTTP 403，随后停止向相应端点请求。正式客户端的日志仍记录两个 CDN 在传输。这说明慢速也能在独立进程的部分 Steam 内容路径复现，客户端登录态、对端和 CDN 服务供给仍是变量。此前换地区依旧约 0.24 MB/s，旧商店边缘的失败也曾随着对端变化而改变。 [内容块](evidence/steam/https.jsonl) · [客户端](evidence/steam-client.txt) · [FWN-01](../2026-12-02-fwn-01-steam-downloads/report.md) · [FWN-01.2](../2026-12-02-fwn-01.2-speed-validation/report.md) · [商店历史](../2026-12-01-phase2.1-spontaneous-recovery/report.md)
- 用 Windows 原生 .NET 10 / MsQuic 固定 `151.101.65.176:443`，保留 Fastly 的主机名和 TLS 校验。HTTP/2 三次均完整收到相同的 16 MiB，HTTP/3 三次在约 9 秒时超时，均未收到响应头。Cloudflare 的 HTTP/3 测量域名用同一方法做 HEAD，HTTP/2 返回 200，HTTP/3 超时。所测环境的 HTTP/3 下载收益未成立。超时位置还需独立设备或上下游观测定位。 [同址协议对照](evidence/protocol/https.jsonl) · [Cloudflare 对照](evidence/protocol/control.jsonl) · [.NET HTTP/3](https://learn.microsoft.com/en-us/dotnet/core/extensions/httpclient-http3) · [主机名校验](https://learn.microsoft.com/en-us/dotnet/core/extensions/httpclient-sni)

## 直连提速

**按当前实测选择发行方或其公开镜像。** 在同一 `WKU-VPN` 接入上用正常 DNS 串行完成了两次 `linux-6.12.tar.xz` 下载。Fastly 用 **73.10 秒**，清华用 **116.48 秒**，本组用 Fastly 少花 **37%** 的时间。两次均收到 147,906,904 B，SHA-256 相同并与 Kernel.org 的发布清单一致。较早的 2 MiB 筛选中 Fastly 降至约 6 Mb/s、清华约 11 Mb/s，说明应依据当时的速度和成功率选源。使用支持同一版本的镜像地址即可切换。 [整文件实测](evidence/full/https.jsonl) · [小样本筛选](evidence/screen/https.jsonl) · [内核发布方 SHA-256](https://cdn.kernel.org/pub/linux/kernel/v6.x/sha256sums.asc) · [清华镜像目录](https://mirrors.tuna.tsinghua.edu.cn/legacy_index)

**把重载下载错开。** 在已接近吞吐上沿时，结束竞争下载让原任务从 14.03–25.42 回到 31.28–32.66 Mb/s，在四次测试中提高 1.23–2.30 倍。Fastly 处于低速时，清华仍可同时达到约 10 Mb/s，因此先观察两条业务是否确实在争用共享容量。 [门槛实验](evidence/scope/https.jsonl) · [定时竞争对照](evidence/pulse-tuna/https.jsonl)

双镜像固定分段的收益不稳定。自然解析下，32 MiB 单源与 Fastly / 清华按 20 / 12 MiB 分段的完成时间中位数为 **10.55、12.14 秒**。调为 24 / 8 MiB 后，在 Fastly 实际对端相同的样本中，双源为 **10.14–21.16 秒**，单源两次均为 **10.13 秒**。另一个 Fastly 地址的单源样本用了 53.78 秒。全部成功样本的 8 个 4 MiB 区间哈希一致。两个来源同时竞争共享资源时，分段仍需等待最慢的一段。 [20 / 12 实测](evidence/segments/https.jsonl) · [24 / 8 实测](evidence/segments-tuned/https.jsonl)

## 校园接入对照

普通 `WKU` 曾出现在现场扫描中，19:32:59 用已保存的配置发起连接时系统报告网络不可用。确认恢复到 `WKU-VPN`，两侧复测的清华和 Fastly 各收到相同的 4 MiB。普通 `WKU` 的吞吐、独立设备和校园有线接入仍缺配对数据。 [关联尝试](evidence/access-attempt.json) · [尝试前](evidence/access-vpn-before/https.jsonl) · [恢复后](evidence/access-vpn-after/https.jsonl)

## 校方配置调整

公开校方材料给出了校园出口与教学资源的保障链路。账号、SSID、目的前缀或 Steam 类别的具体速率配置需要信息技术中心查验。可提交北京时间 **19:13:50** 的 Fastly `151.101.65.176:443` 分摊样本和同时段两个 Steam HTTP CDN 的速率，由 IT 对齐账号会话、实际出口、匹配类别、队列占用和超额丢弃计数。若确认配置限额，向 `ithelpdesk@wku.edu.cn` 或 0577-55870707 申请核对账号服务等级、修正错配或由管理员按校方流程调整类别配额。若确认队列或互联拥塞，可由 IT 调整出口调度或联系上游改善对应目的路径。更改前后复测同一目标、相同字节及实际应用进度。 [WKU 信息技术中心](https://www.wku.edu.cn/zh-hans/students/suoyin) · [学校网络建设资料](https://www.wku.edu.cn/sites/main.prod.dpmgr.wku.edu.cn/files/2024-12/gaizhangbanwenzhoukenendaxue2023-2024xuenianbenkejiaoxuezhiliangbaogao_0.pdf#page=10) · [采购公示](https://www.ygcgw.com.cn/news/000669921272.html)

## 复核

原生 Windows WLAN 只有一个 IPv4 默认出口。采集时 IPv6 无默认路由，雷神过滤驱动仍绑定。curl 明确以 WLAN 源地址直连，.NET 协议对照核对了目的地址的 WLAN 路由。同批资料用 `Mb/s` 表示十进制兆比特每秒。正文速率由实收字节乘 8 除以总耗时减 TTFB 得到，下载方案的完成时间包含建连。限时竞争与静置样本使用有效的部分 HTTP 206 正文按整秒计量。 [接入记录](evidence/scope/conditions.json) · [脱敏记录](REDACTION.md) · [归档校验和](MANIFEST.sha256)

在归档目录打开 PowerShell 7，使用 Windows 自带 curl 和 Python 3.10。Steam 内容块实验另需 HTTPX 和本机的相应 depot 清单，HTTP/3 实验使用带 MsQuic 的 .NET。下面复跑受控竞争和同文件选源。

```powershell
$out = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ('FWN-02.1-' + (Get-Date -Format 'yyyyMMdd-HHmmss')))
.\scripts\run.ps1 -Plan scope -OutputDir (Join-Path $out.FullName 'scope')
.\scripts\run.ps1 -Plan full -OutputDir (Join-Path $out.FullName 'full') -ProbeArgs @('--alternate', 'tuna', '--natural-dns')
```
