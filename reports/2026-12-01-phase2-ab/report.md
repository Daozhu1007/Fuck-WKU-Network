# WKU-VPN × Steam Phase 2 受控 A/B

2026-12-01（Asia/Shanghai）。Phase 1 已按审查修订。本阶段完成只读条件核查和探针准备，四组现场 A/B 均待执行。 [Phase 1 报告](../2026-12-01-phase1-controlled-experiments/report.md) · [本机只读摘录](evidence/01-local-readonly.txt)

## Phase 1 审查

### 下载方向丢包与普通拥塞

Windows `netstat` 的重传和发送段数是本机 IPv4 TCP 的系统级计数，混有该窗口内的其它连接。原报告所列的 0–0.156% 是本机发送统计。下载正文由服务器发送，两者方向不同。撤回将该值代入 Mathis 公式的估算，以及据此排除下行丢包和普通拥塞的结论。 [计数器定义](https://learn.microsoft.com/en-us/windows/win32/api/tcpmib/ns-tcpmib-mib_tcpstats_w2k) · [Phase 1 重传记录](../2026-12-01-phase1-controlled-experiments/evidence/06-loss/)

### 并发吞吐

静态资源在 1、2、4 个并发连接下分别达到 73.0、92.7、100.2 KB/s。4 倍连接数对应约 37% 的聚合增长。数据支持该轮增长有限，拥塞、共享瓶颈、CDN 或服务器行为、主动流量管理均待区分。 [原始吞吐记录](../2026-12-01-phase1-controlled-experiments/evidence/05-throughput/scaling.csv)

### `.118` 的 HTTP 403

`cdn.akamai.steamstatic.com` 固定到 `184.29.46.118` 时，第 1 轮建连超时，第 2 轮于 15:29:11 发起，16.076 s 后完整收到 327 B 的 HTTP 403，curl 退出码为 0。商店域名固定到同一 IP 的两轮仍为建连超时。历史探针同时改变了 SNI 和 HTTP Host，并使用了 `-k`。该样本支持观察到 HTTP 拒绝，SNI 的独立作用和正常证书校验下的结果仍未知。 [矩阵原始记录](../2026-12-01-phase1-controlled-experiments/evidence/02-sni-ip/matrix.txt)

### DNS、MTU、WFP 与近端 SYN 代答

| 假设 | 现有证据能支持的范围 |
|---|---|
| DNS | 三种查询方式收到地址。固定 IP 后仍观察到失败，说明单纯 DNS 查询超时不足以解释那些失败。应答真实性、解析器转发和 CDN 调度的贡献仍未知。 |
| MTU | 既有 DF 探测到达的是网关。收到的 HTTP 正文确认若干流有数据通过，故障流的远端 PMTU、MSS 和实际数据段大小仍未知。 |
| WFP | WSL2 与 Windows 共享宿主网络和物理网卡。WSL2 样本复现了部分症状，宿主 WFP、Hyper-V 过滤与 NDIS 仍待验证。 |
| 近端 SYN 代答 | Phase 1 的 28 次 `.118:443` 建连未复现 Phase 0 的短时握手。间歇性、特定端口行为及 SYN-ACK 来源仍未知。 |

原样保留两轮的证据和历史探针。 [Phase 0 勘误](../2026-12-01-phase1-controlled-experiments/ERRATUM-phase0.md) · [WSL 网络说明](https://learn.microsoft.com/en-us/windows/wsl/networking)

### Steam Rate 30000

`Rate=30000` 对应 Steam 旧连接速率设置。Valve 记录了旧版 Steam 的 Internet connection speed 曾提供 Source 游戏的 `rate`，并在 2012 年将《Counter-Strike: Source》的默认值改为 30000，改存到游戏 `config.cfg`。Source 游戏网络速率按 B/s 表示，30000 B/s 约为 240 kbit/s，用于游戏网络流量。 [Valve 2012 更新记录](https://store.steampowered.com/oldnews/8704?l=english) · [Valve 游戏网络速率说明](https://blog.counter-strike.net/2016/09/16032/)

本机 `config.vdf` 和 Steam 注册表均有该值。当前 SteamUI 的静态证据关联了 `Rate`、缺省数值 `30000` 和配置存储，下载设置另有 `download_throttle_rate` 及 `GetDownloadThrottleRateKbps` 接口。`Rate=30000` 不适用于 Steam 游戏内容下载限额的推算。该会话是否启用了实际下载限额，需从 Steam「设置 → 下载 → 限制下载速度」读取开关、数值与单位，或核对下载管理器显示。本轮未改配置、未启动游戏下载。 [本机只读摘录](evidence/01-local-readonly.txt) · [Steam 下载限额说明](https://help.steampowered.com/en/faqs/view/71ab-698d-57eb-178c)

## 现场条件

| 优先级 | 配对 | 2026-12-01 状态 |
|---|---|---|
| 1 | 本机 `WKU-VPN` ↔ 本机手机热点 | 本机已连接 `WKU-VPN`，待开启并确认独立蜂窝数据热点 |
| 2 | 本机 ↔ 独立设备，均为 `WKU-VPN` | 待第二台可连接的 Windows 设备 |
| 3 | 本机 `WKU` ↔ 本机 `WKU-VPN` | 本机有 `WKU` 配置，现场扫描未列出 `WKU` |
| 4 | 本机 WLAN 雷神绑定启用 ↔ 解绑 ↔ 恢复 | `nt_nnndisfilter` 当前绑定 WLAN，待明确授权及可在现场操作的管理员 |

现场仅核验 SSID、路由与本机绑定状态。PowerShell 5.1 和 PowerShell 7 均通过回环 HTTPS 验证。四组现场数据待条件齐备后采集。Phase 1 旧脚本的请求口径不同，每个配对需采集两侧数据。 [本机只读摘录](evidence/01-local-readonly.txt) · [回环验证](evidence/02-local-probe-check.txt)

## 固定请求

[s09_remote_probe.ps1](scripts/s09_remote_probe.ps1) 每组运行两轮，每轮顺序请求下列四个已归档地址。`--resolve` 固定 IPv4 地址并保留原域名的 TLS SNI、HTTP Host 和正常证书校验。统一使用 TCP 443、HTTPS、HTTP/1.1 GET、12 s 连接阶段超时（含 TLS）和 20 s 总时限。单请求正文上限配置为 2 MiB，串行执行 8 次，不重试、不跟随重定向、不读 `.curlrc`，直接访问目标。 [curl 选项说明](https://curl.se/docs/manpage.html#--resolve)

| 目标 | IPv4 | 域名 | 路径与期望 |
|---|---|---|---|
| `store_vip` | `184.29.46.118` | `store.steampowered.com` | `/`，200 |
| `store_alt` | `23.57.64.115` | `store.steampowered.com` | `/`，200 |
| `steam_static` | `23.55.179.24` | `cdn.akamai.steamstatic.com` | `/steam/apps/730/library_600x900.jpg`，200 |
| `tuna_control` | `101.6.15.130` | `mirrors.tuna.tsinghua.edu.cn` | `/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso`，Range `0-262143`，期望 206 和精确的区间及字节数 |

脚本在首尾核对 SSID、四个目标实际选用的 WLAN 路由和雷神绑定状态，每条传输记录同时检查可得的源地址与实际对端。固定 IP 的服务状态或所提供的证书可能随时间变化，这类变化作为结果保留。Steam 静态资源用于路径对照，实际游戏下载业务可能采用其它 CDN。若需要使用组织规定的代理，或该接入未完成正常登录，先跳过该配对。

## 人工协作步骤

准备条件为 Windows PowerShell 5.1 或 PowerShell 7、curl.exe 8.4.0 及以上，Windows 能读取当前 Wi-Fi SSID。通过 Git 取得同一版脚本。两侧尽量使用同一 curl 发行版本及 TLS 后端，独立设备记录其差异。实验间暂停大下载、保持正常网络和安全配置。同设备更换 Wi-Fi 后先确认关联成功。以 `main`、`peer` 等代号记录设备。

在仓库根目录的 PowerShell 里执行一次以下准备命令。`evidence/phase2/` 已由仓库规则忽略。函数把每组结果写成独立的 UTF-8 JSONL 文件。

```powershell
$probe = (Resolve-Path '.\reports\2026-12-01-phase2-ab\scripts\s09_remote_probe.ps1').Path
$logDir = (New-Item -ItemType Directory -Force '.\evidence\phase2').FullName

function Save-Probe($Label, $Network, $Device = 'main', $HotspotSsid = '') {
    $probeArgs = @('-Network', $Network, '-Device', $Device)
    if ($Network -eq 'hotspot') { $probeArgs += @('-HotspotSsid', $HotspotSsid) }
    $logFile = Join-Path $logDir "$Label-$(Get-Date -Format yyyyMMdd-HHmmss).jsonl"
    powershell.exe -NoProfile -File $probe @probeArgs | Out-File -Encoding utf8 -FilePath $logFile
    "Probe exit: $LASTEXITCODE"
}
```

### 1. 本机 WKU-VPN 与手机热点

1. 本机连接 `WKU-VPN`，确认手机能用蜂窝数据提供热点，手机侧关闭 Wi-Fi 以免共享同一校园出口。此时执行 `Save-Probe hotspot-a wku-vpn`。
2. 本机切换到热点，执行 `Save-Probe hotspot-b hotspot main '实际热点名称'`。手机热点名称只用于本地校验。
3. 本机回到 `WKU-VPN`，执行 `Save-Probe hotspot-a-return wku-vpn`。前后两次校园网值用于识别时段漂移。

### 2. 独立设备连接 WKU-VPN

同一地点、邻近时段，两台设备各自直接接入 `WKU-VPN`。本机运行 `Save-Probe peer-a wku-vpn`，独立设备按同样准备步骤运行 `Save-Probe peer-b wku-vpn peer`。尽量确认两侧连到同一 AP，在现场备注是否一致即可。独立设备应使用自己的网卡和系统，避免以本机 WSL 或共享上网替代。

### 3. WKU 与 WKU-VPN

在两个 SSID 均可正常接入的地点，用同一台设备先执行 `Save-Probe campus-a wku-vpn`。切换 `WKU` 并以正常流程完成接入后执行 `Save-Probe campus-b wku`。恢复原 SSID 后执行 `Save-Probe campus-a-return wku-vpn`。记录切换时 AP、位置或信号条件是否发生明显变化。

### 4. 经授权后解绑并恢复雷神 NDIS

在拿到明确授权后，由本机管理员在设备旁操作，保持 `WKU-VPN` 与其它条件一致。用 `Get-NetAdapter` 确认 Wi-Fi 适配器名称，以下为本机的 `WLAN`。解绑可能短暂断开连接，执行前确认可用本地终端恢复。先运行 `Save-Probe driver-a wku-vpn`。确认基线日志的 `run_valid=true`、`filter_binding=enabled` 后，再执行以下步骤。 [Microsoft 解绑说明](https://learn.microsoft.com/en-us/powershell/module/netadapter/disable-netadapterbinding)

```powershell
$adapter = 'WLAN'
$filter = 'nt_nnndisfilter'
$before = Get-NetAdapterBinding -Name $adapter -ComponentID $filter -ErrorAction Stop
if (-not $before.Enabled) { throw 'Expected the filter to be enabled before this experiment.' }

try {
    Disable-NetAdapterBinding -Name $adapter -ComponentID $filter -ErrorAction Stop
    Read-Host 'Wait for WKU-VPN to reconnect, then press Enter'
    if ((Get-NetAdapterBinding -Name $adapter -ComponentID $filter -ErrorAction Stop).Enabled) {
        throw 'The filter binding is still enabled.'
    }
    Save-Probe driver-b wku-vpn
} finally {
    Enable-NetAdapterBinding -Name $adapter -ComponentID $filter -ErrorAction Stop
    Get-NetAdapterBinding -Name $adapter -ComponentID $filter -ErrorAction Stop
}
# After Wi-Fi reconnects and Enabled is True:
Save-Probe driver-a-return wku-vpn
```

如终端提前结束，在本机管理员窗口重新执行 `Enable-NetAdapterBinding -Name WLAN -ComponentID nt_nnndisfilter`，确认 `Enabled=True` 且原 SSID 恢复可用。三份结果应分别记为 `enabled`、`disabled`、`enabled`。

## 结果核对

1. 每组应有 `start`、8 条 `probe` 和 `run_valid=true` 的 `end`。比较脚本 SHA-256、请求目标、Range、超时和时间戳。缺少 `end`、路由不符或状态中途变化时保留日志并标注无效。退出码取第一条失败的 curl 退出码，预检或采集无效时脚本以 1 退出。单个请求超时可以是有效样本。
2. `curl_exit` 直接取自 curl 进程。`response_complete` 表示已完整接收 HTTP 响应。HTTP 403 可以完整接收，`resource_ok` 仍为 `false`。HTTP 200 配上退出码 28 表示已见响应头但传输超时，`bytes` 只记已收到的部分。证书校验失败保留原样。`http_status=0` 代表无 HTTP 状态，`source_matches=null` 代表 curl 未提供源地址。
3. 同一目标逐轮对比 `tcp_s`、`tls_s`、`ttfb_s`、`total_s` 和完成状态。吞吐比较使用 `resource_ok=true` 且响应大小可比的样本。`speed_Bps` 为 curl 传输平均值，比较正文段时用 `bytes / (total_s - ttfb_s)`。商店首页内容可能按地区或时段变化。
4. 热点改善或两个校园 SSID 有差异，说明表现关联接入及其后续路径，故障位置仍未知。两个独立设备同样异常，会降低单一设备解释的可信度。只有同机症状随 WLAN 绑定状态改善并在恢复后再次出现，才支持该绑定对症状有贡献。
5. 回传对应 JSONL、条件代号和切换时间。按 [脱敏记录](REDACTION.md) 复核后归档。
