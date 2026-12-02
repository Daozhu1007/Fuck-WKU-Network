# FWN-01 Steam 下载提速实测

2026-12-02，北京时间。同一台电脑通过 WKU-VPN 继续下载队列中的 DJMAX RESPECT V（AppID 960170），按宁波 → 上海 → 南京 → 宁波切换 Steam 下载地区。Steam 下载限额关闭，系统代理关闭。凌晨 01:43 的读数来自另一项下载，晚间重新取基线。 [Phase 2.1](../2026-12-01-phase2.1-spontaneous-recovery/report.md)

## 实测结果

**换区没有带来有效提速。** 南京较首轮宁波快约 3.2%，较回切后的宁波快约 1.7%。已恢复中国－宁波，DJMAX 继续下载。

| 下载地区 | CellID | Steam 平均速率 | 两条 Steam 读数的范围 | 较首轮宁波 |
|---|---:|---:|---:|---:|
| 宁波 | 199 | 231.1 KB/s | 229.9–232.4 KB/s | 基线 |
| 上海 | 47 | 232.6 KB/s | 229.5–235.6 KB/s | +0.6% |
| 南京 | 200 | 238.6 KB/s | 233.6–243.5 KB/s | +3.2% |
| 宁波（回切） | 199 | 234.5 KB/s | 233.9–235.1 KB/s | +1.5% |

三个地区请求了不同 CellID。前三组退出时，Steam 均记录了对 `dl.steam.clngaa.com` 和 `xz.pphimalayanrt.com` 的实际连接。上海替换了前者的对端（`219.152.87.114` → `219.152.87.117`），南京替换了后者的对端（`116.136.165.62` → `1.189.232.60`）。回到宁波时，Steam 日志新建了 `st.dl.eccdnx.com` 和 `dl.steam.clngaa.com` 的下载接口。 [Steam 内容日志摘录](evidence/steam-content.txt)

每次切换地区触发一次 Steam 重启，从挂起到重新进入 `Downloading` 约需 126–133 秒。四次进入下载阶段时，Steam 记录的已下载字节从 1,237,040,400 B 增至 1,276,306,432 B，确认下载任务有实际进展。 [Steam 内容日志摘录](evidence/steam-content.txt)

晚间实验时段的 Windows WLAN 日志有覆盖，未记录 Wi‑Fi 断开。四组在下载阶段内的约 10 秒 WLAN 采样区间均有接收字节。稳定性结论限于这次短测。 [接入及事件核查](evidence/conditions.json) · [采样记录](evidence/)

## 复测方法

在 Steam「设置 → 下载 → 下载地区」选择相邻地区，按客户端提示重启 Steam。每次等内容日志中的 DJMAX 进入 `update started` 后，再读 `Current download rate`。表中均值和范围只用对应下载阶段内的 Steam 日志样本，按 1 Mbps = 125 KB/s 换算。CellID 表示客户端向 Steam 请求内容节点使用的地区，实际连接以内容日志记录为准。WLAN 接收计数每约 10 秒读取一次，用于核对持续收包，计数包含网卡上的全部流量。 [Steam 下载区域说明](https://help.steampowered.com/en/faqs/view/5AC5-8056-E88F-F3FF)

在归档目录下运行以下命令可采集一个约 60 秒的窗口。读取内容日志时填入该次实验的本地时间和 AppID。

```powershell
.\scripts\measure-wlan.ps1 -Phase ningbo | Export-Csv -NoTypeInformation -Encoding utf8 .\wlan.csv
.\scripts\read-steam-content.ps1 -Start '2026-12-02 20:25:25' -AppId 960170
```

## 外部条件

若要在 WKU-VPN 上持续提速，需要 Valve 分配一条在当前校园出口有更高可用带宽的内容路径，或由校方与上游检查并改善现有 Steam CDN 路径。本轮数据只能确认测试条件下下载偏慢，具体瓶颈位置仍未知。

若目标是尽快装好游戏，Steam 自带的「通过本地网络传输游戏文件」是可用选项。需要另一台在线且空闲、已有最新游戏文件的自有或授权设备，两端使用允许设备互通的局域网。本机没有相应的发送端，本轮无局域网传输实测。 [Steam 局域网传输条件](https://help.steampowered.com/en/faqs/view/46BD-6BA8-B012-CE43)
