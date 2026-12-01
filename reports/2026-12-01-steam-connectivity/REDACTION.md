# 脱敏记录 — 2026-12-01 Steam 连接异常

本文件记录本次归档的脱敏范围、替换规则、逐文件统计，以及未上传内容。原始文件未被修改。

## 1. 范围与原则

| 项目 | 说明 |
|---|---|
| 原始材料 | `evidence/`（31 个文件）、`scripts/`（16 个文件）、`诊断报告.md` |
| 原始位置 | 采集机本地（不进入仓库） |
| 归档副本 | 本目录的 `evidence/`、`scripts/`、`report.md` |
| 生成方式 | 读取原始文件字节流 → 按固定规则替换 → 写出副本；原文件只读 |
| 完整性校验 | 48 个原始文件在脱敏前后 SHA-256 全部一致；归档副本的校验和见 `MANIFEST.sha256` |
| 替换事件 | 4,338 次 |

原则：

1. 只替换与自然人、设备、账号、校园内网拓扑有关的值；不重写任何测量结果、时间戳、状态码、吞吐数字。
2. 公网 IP、ASN、CDN 主机名保留——它们是路径分析的直接证据。
3. 替换是确定性的：同一原值在所有文件中映射为同一占位符，便于交叉核对报告与证据。
4. 原始文件保持原编码（UTF-8 / GBK / ISO-8859 混合）和原始行尾，不做转码。

## 2. 占位符对照表

| 类别 | 占位符 | 含义 |
|---|---|---|
| 内网 IPv4 | `{{CLIENT_IP}}` | 采集终端地址 |
| | `{{GW}}` | 默认路由网关 |
| | `{{HOP1_A}}` / `{{HOP1_B}}` | traceroute 第 1 跳（两条出口各自的首跳） |
| | `{{CORE_GW}}` | 校园核心网关（traceroute 第 2 跳） |
| | `{{CAMPUS_DNS}}` | 校园 DNS 解析器（同时位于转发路径第 3 跳） |
| | `{{DHCP_SRV}}` | DHCP 服务器 |
| | `{{EXIT_B_GW}}` | 出口 B 的校园侧网关 |
| | `{{LAN_HOST_1}}` / `{{LAN_HOST_2}}` | 历史日志中的其他内网主机地址 |
| | `{{CAMPUS_NET}}` / `{{CAMPUS_BCAST}}` | 校园网段与广播地址 |
| | `{{WSL_LO_IP}}` / `{{WSL_IP}}` / `{{WSL_GW}}` / `{{WSL_SUBNET}}` / `{{WSL_BCAST}}` | WSL2 虚拟网络地址 |
| | `{{HIST_LAN_1}}` / `{{HIST_LAN_2}}` / `{{HIST_LAN_GW}}` | 历史日志中的家庭/热点网络地址 |
| IPv6 链路本地 | `{{WSL_IPV6_LLA}}` | WSL 虚拟网卡的链路本地地址 |
| 主机名 | `{{HOST}}` | 采集终端主机名（Windows 与 Steam 日志中的 `LOCAL_HOSTNAME`） |
| 用户目录 | `{{USER}}` | `C:\Users\<user>` 中的用户名 |
| 绝对路径 | `{{ARCHIVE_ROOT}}` | 采集机上的原始归档根目录（Windows / WSL 两种写法） |
| Steam 账号 | `[U:1:{{U1_ID}}]` | 日志中的 Steam 账号 ID |
| SteamID64 | `{{STEAMID64}}` | 与上述账号对应的 64 位 ID（头像缓存文件名） |
| MAC | `{{MAC}}` | 物理网卡 / 虚拟网卡 / Wi-Fi Direct 的 MAC |
| AP BSSID | `{{AP_BSSID}}` | 所连 AP 的 BSSID |
| WLAN 接口 GUID | `{{WLAN_IF_GUID}}` | WLAN 接口 GUID |
| 设备实例 GUID | `{{DEVICE_GUID}}` | 事件日志中的设备实例路径 GUID |
| 非校园 SSID | `{{REDACTED_SSID}}` | Wi-Fi 配置档列表中的非校园网络名（保留 `WKU-VPN`、`WKU`、`WKU-VISITOR`） |
| CDN token | `{{CDN_TOKEN}}` | Steam 内容 CDN 签名 URL 中的 `token=` 值 |
| 商店会话 ID | `RRRR…`（24 个 `R`） | 未登录商店页面的匿名 `g_sessionID`，等长替换以保持响应体字节数不变 |

## 3. 替换统计

| 类别 | 替换次数 |
|---|---:|
| Steam 账号 ID `[U:1:…]` | 2,172 |
| 绝对路径 | 1,677 |
| 用户目录 | 267 |
| 内网 IPv4 | 149 |
| 非校园 Wi-Fi 配置档 | 27 |
| MAC | 19 |
| CDN token | 10 |
| 主机名 | 6 |
| IPv6 链路本地地址 | 3 |
| SteamID64 | 3 |
| 商店会话 ID | 3 |
| AP BSSID | 2 |
| 设备实例 GUID | 2 |
| WLAN 接口 GUID | 1 |
| **合计** | **4,338** |

逐文件明细（仅列出发生替换的文件；其余 14 个文件未命中任何规则）：

| 文件 | 原大小 (B) | 归档大小 (B) | 替换次数 | 脱敏类别 |
|---|---:|---:|---:|---|
| `00-baseline/adapters.txt` | 1,176 | 1,136 | 4 | MAC |
| `00-baseline/adapters_hidden.txt` | 1,931 | 1,871 | 6 | MAC |
| `00-baseline/eventlog_network.txt` | 15,701 | 15,659 | 2 | 设备实例 GUID |
| `00-baseline/ipconfig_all.txt` | 3,096 | 3,009 | 15 | IPv6 链路本地、内网地址、主机名、MAC |
| `00-baseline/routes.txt` | 3,362 | 3,345 | 20 | IPv6 链路本地、内网地址 |
| `00-baseline/vpn_processes.txt` | 234,210 | 220,898 | 1,664 | 绝对路径 |
| `01-processes/proxy_dns.txt` | 28,756 | 28,765 | 2 | 内网地址 |
| `01-processes/wlan_installed.txt` | 3,037 | 3,151 | 30 | 非校园 SSID、WLAN 接口 GUID、AP BSSID、MAC |
| `02-steam-logs/connection_tail.txt` | 400,000 | 397,844 | 2,185 | Steam 账号 ID、内网地址 |
| `02-steam-logs/console_tail.txt` | 200,000 | 199,998 | 10 | 内网地址 |
| `02-steam-logs/content_tail.txt` | 300,000 | 299,730 | 10 | CDN token |
| `02-steam-logs/webhelper_tail.txt` | 400,000 | 400,786 | 273 | SteamID64、用户目录、主机名 |
| `03-connectivity/dns_campus.txt` | 2,595 | 2,655 | 12 | 内网地址 |
| `03-connectivity/dns_nslookup.txt` | 2,827 | 2,897 | 14 | 内网地址 |
| `03-connectivity/https_probe.txt` | 3,856 | 3,835 | 7 | 内网地址 |
| `06-loss-stats/tcp_stats.txt` | 1,057 | 1,060 | 1 | 内网地址 |
| `08-store-edges/body_23.48.187.203.html` | 449,455 | 449,455 | 1 | 商店会话 ID（等长） |
| `08-store-edges/body_23.57.64.115.html` | 563,567 | 563,567 | 1 | 商店会话 ID（等长） |
| `08-store-edges/body_23.62.134.98.html` | 530,895 | 530,895 | 1 | 商店会话 ID（等长） |
| `09-wsl-crosscheck.txt` | 1,603 | 1,594 | 7 | 内网地址 |
| `10-exit-map/traces.txt` | 4,813 | 4,893 | 28 | 内网地址 |
| `scripts/10-dns-probe.sh` | 1,378 | 1,380 | 3 | 绝对路径、内网地址 |
| `scripts/11-https-probe.sh` | 2,274 | 2,260 | 3 | 绝对路径、内网地址 |
| `scripts/12-tcp-test.ps1` | 1,618 | 1,593 | 1 | 绝对路径 |
| `scripts/13-store-repeat.sh` | 1,601 | 1,593 | 1 | 绝对路径 |
| `scripts/14-size-matrix.sh` | 2,366 | 2,358 | 1 | 绝对路径 |
| `scripts/15-loss-stats.ps1` | 2,783 | 2,761 | 2 | 绝对路径、内网地址 |
| `scripts/16-throughput.sh` | 1,395 | 1,387 | 1 | 绝对路径 |
| `scripts/17-edge-compare.sh` | 1,360 | 1,352 | 1 | 绝对路径 |
| `scripts/18-wsl-crosscheck.sh` | 2,278 | 2,266 | 1 | 绝对路径 |
| `scripts/19-exit-map.sh` | 598 | 590 | 1 | 绝对路径 |
| `scripts/20-cdn-matrix.sh` | 1,711 | 1,703 | 1 | 绝对路径 |
| `scripts/21-interleaved.ps1` | 1,281 | 1,256 | 1 | 绝对路径 |
| `report.md` | 27,467 | 27,455 | 28 | 绝对路径、AP BSSID、Steam 账号 ID、用户目录、内网地址、主机名 |

## 4. 保留的公开信息

| 项目 | 处理 | 理由 |
|---|---|---|
| Akamai / Fastly / Cachefly / AWS / 腾讯云等公网 IP 与主机名 | 保留 | 路径质量分析的直接证据；均为公开可路由地址 |
| 公网 traceroute 跳点（联通、Cogent、NTT、移动国际等） | 保留 | 用于判定出口与上游互联路径 |
| `WKU-VPN`、`WKU`、`WKU-VISITOR` | 保留 | 报告的核心对象是校园 SSID 本身 |
| Steam `cellid` / `CurrentCellID` | 保留 | 下载区域编号，非个人标识 |
| 商店页面 HTML 响应体（`08-store-edges/body_*.html`） | 仅替换匿名会话 ID | 页面为未登录状态获取的公开商店内容，其中 `accountid` / SteamID64 是页面自带的第三方公开账号，不是采集者账号；采集者账号标识在其它证据中已全部替换 |

自动扫描确认：归档目录内不存在 RFC1918 地址（回环除外）、IPv6 链路本地地址、MAC、主机名、用户名、用户目录、本人 Steam 账号 ID、CDN token、Cookie/Authorization/密码类字段。

## 5. 未上传内容

以下内容**只保留在采集机本地**，不进入 Git 仓库（由仓库根目录 `.gitignore` 排除）：

- `evidence/`（未脱敏原始证据，31 个文件，3,173,125 B）
- `scripts/`（未脱敏原始脚本，16 个文件，23,418 B）
- `诊断报告.md`（未脱敏原始报告，27,467 B）
- `.redaction-report.json`（本地脱敏统计）

## 6. 证据文件数量说明

本轮采集计划中有 33 个证据文件，磁盘上实际存在 31 个。

差额的两个文件是 `14-size-matrix.sh` 声明要写出的 `store_root.html` 与 `appdetails.json`。该轮所有 `store.steampowered.com` 请求均超时（`http=000 size=0`），curl 没有写出任何内容；见 `evidence/05-payload-size/size_matrix.txt`。本次归档不补测、不重建这两个文件，因此按实际存在的 31 个文件归档。

## 7. 校验

- `MANIFEST.sha256` 覆盖本目录内除自身以外的全部文件（31 个证据 + 16 个脚本 + `report.md` + 本文件）。
- 原始文件未修改：脱敏前后 48 个原始文件的 SHA-256 一致。
- HTML 响应体字节数保持不变（449,455 / 563,567 / 530,895 B），与报告中的实测 `size=` 一致。
