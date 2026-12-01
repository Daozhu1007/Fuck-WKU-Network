# 脱敏记录 — 2026-12-01 Phase 1

本文件记录 Phase 1 归档的脱敏范围、替换规则、逐文件统计与未上传内容。原始文件未修改。

## 1. 范围与生成方式

| 项目 | 说明 |
|---|---|
| 原始材料 | `evidence/phase1/`（23 个已归档文件 + 1 个本地映射文件） |
| 原始位置 | 采集机本地，由仓库根 `.gitignore` 的 `/evidence/` 排除，不进入仓库 |
| 归档副本 | 本目录的 `evidence/`（23 个文件） |
| 生成方式 | `scripts/99_redact.py` 读取原始字节 → 按固定规则替换 → 写出副本 |
| 判定依据 | `evidence/phase1/00-environment/redact-map.json`（本地，含原值，不入库） |

原则与 Phase 0 一致：

1. 只替换与自然人、设备、账号、校园内网拓扑有关的值；**不改动任何测量数字、时间戳、状态码、退出码、字节数**。
2. 公网 IP、ASN、CDN 主机名、Akamai 边缘 IP 全部保留——它们是路径分析的直接证据。
3. 替换是确定性的：同一原值在所有文件中映射为同一占位符。
4. 文本统一以 UTF-8 写出（Phase 1 的采集产物本身就是 UTF-8；Phase 0 曾保留混合编码，本轮不需要）。

## 2. 占位符对照

| 占位符 | 含义 | 次数 |
|---|---|---:|
| `{{CLIENT_IP}}` | 采集终端 WLAN 地址 | 4 |
| `{{GW}}` | 默认路由网关 | 2 |
| `{{CAMPUS_DNS}}` | 校园 DNS 解析器 | 10 |
| `{{WSL_GW}}` | WSL 虚拟网卡地址 | 1 |
| `{{AP_BSSID}}` | 所连 AP 的 BSSID | 2 |
| `{{MAC}}` | 物理/虚拟网卡 MAC（含 PowerShell 截断形式） | 2 |
| `{{HOST}}` | 主机名 | 1 |
| `{{USER}}` | 用户目录名 | 8 |
| `{{CDN_TOKEN}}` | Steam CDN 签名 URL 的 `token=` 值 | 2 |
| `{{PRIVATE_IP_1..16}}` | 其余 RFC1918 / 链路本地地址（校园内网跳点、WSL 网段、历史网段） | 45 |

`{{PRIVATE_IP_n}}` 按首次出现顺序编号，映射关系如下（仅列语义，不列原值）：

| 占位符 | 出现位置 | 语义 |
|---|---|---|
| `{{PRIVATE_IP_1..4}}` | `00-environment` | 未连接适配器的 169.254 地址 |
| `{{PRIVATE_IP_5}}` | `00/03` | 回环 127.0.0.1（Residual proxy 配置） |
| `{{PRIVATE_IP_6}}` | `00-environment` | 有线网卡静态 IP |
| `{{PRIVATE_IP_7..9}}` | `04-path` | 校园首跳（两个不同网关）与核心网段 |
| `{{PRIVATE_IP_10..11}}` | `04-path` | 出口 B 的两级校园网关 |
| `{{PRIVATE_IP_12..14}}` | `04-path` | 出口 C 的两级网关与第二个校园出口 |
| `{{PRIVATE_IP_15}}` | `08-wsl-stack` | WSL eth0 地址 |
| `{{PRIVATE_IP_16}}` | `08-wsl-stack` | WSL 的 DNS 转发地址 |

> 说明：`00-environment/environment.txt` 中 `netsh wlan show interfaces` 段落因 PowerShell 解码为乱码（GBK 被按 UTF-8 读取），SSID/信道/速率以同目录 `wlan_utf8.txt` 为准；两处 MAC/BSSID 均已替换。

## 3. 逐文件替换统计

| 文件 | 替换次数 | 类别 |
|---|---:|---|
| `00-environment/environment.txt` | 27 | CLIENT_IP、GW、CAMPUS_DNS、MAC×2、AP_BSSID、USER、WSL_GW、PRIVATE_IP_1..6 |
| `00-environment/wlan_utf8.txt` | 2 | MAC、AP_BSSID |
| `01-handshake/bands_long.csv` | 0 | — |
| `01-handshake/bands_short.csv` | 0 | — |
| `02-sni-ip/matrix.txt` | 0 | — |
| `03-tls/cert_identity.txt` | 2 | 回环（残留 proxy 提示行） |
| `03-tls/tls_detail.txt` | 4 | CLIENT_IP、回环 |
| `04-path/icmp_path.txt` | 16 | CAMPUS_DNS、PRIVATE_IP_7..13 |
| `04-path/icmp_path_extra.txt` | 20 | CAMPUS_DNS、PRIVATE_IP_7..14 |
| `05-throughput/scaling.txt` / `.csv` | 0 | — |
| `06-loss/retransmit.txt` | 0 | — |
| `06-loss/retransmit_run1.txt` | 0 | — |
| `06-loss/retransmit_run3_mixed.txt` | 0 | — |
| `06-loss/retransmit_long.txt` | 0 | — |
| `07-steam-audit/audit.txt` | 1 | CDN_TOKEN |
| `07-steam-audit/session_events.txt` | 1 | CDN_TOKEN |
| `07-steam-audit/rates_2026-12-01.txt` | 0 | — |
| `08-wsl-stack/wsl_connect.txt` | 2 | PRIVATE_IP_15、PRIVATE_IP_16 |
| `08-wsl-stack/wsl_throughput.txt` | 0 | — |
| `09-remote-probe-smoketest.txt` | 3 | CLIENT_IP、GW、HOST |
| `10-akamai-customer/customer_ab.txt` | 0 | — |
| `summary.txt` | 0 | — |
| **合计** | **78** | |

## 4. 保留的公开信息

| 项目 | 处理 | 理由 |
|---|---|---|
| `184.29.46.x`、`23.x`、`205.234.x`、`101.6.15.130`、`112.90.90.90`、`111.1.166.69` 等公网地址 | 保留 | 路径与边缘判定的直接证据 |
| `store.steampowered.com`、`cdn.akamai.steamstatic.com` 等域名 | 保留 | 实验对象 |
| 证书 subject / issuer / SAN | 保留 | 用于识别应答方身份，均为公开证书信息 |
| 公网 traceroute 跳点（联通、Cogent、Telia、GTT、NTT、CN2、移动） | 保留 | 出口判定的证据 |
| Steam AppID、`BytesToDownload`、cellid | 保留 | 非个人标识 |

自动扫描确认：归档目录内不存在客户端内网地址、WSL 地址、MAC、BSSID、主机名、用户名、Steam 账号 ID、CDN token。

## 5. 未上传内容

- `evidence/phase1/`（原始 22 个文件 + `redact-map.json`，含原值）
- 仓库根 `evidence/` 下 Phase 0 的未脱敏原始材料

以上均由仓库根 `.gitignore` 的 `/evidence/` 与 `/scripts/` 排除。

## 6. 校验

- `MANIFEST.sha256` 覆盖本目录内除自身以外的全部文件（23 个证据 + 16 个脚本 + `report.md` + 本文件 + `ERRATUM-phase0.md`）。
- 脱敏仅做字符串替换，未重排任何行，未改动字段顺序。
