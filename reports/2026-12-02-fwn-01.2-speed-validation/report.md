# FWN-01.2 Steam 下载提速验证

2026-12-02，北京时间。全程接入 WKU-VPN，沿用 DJMAX RESPECT V（AppID 960170）和原 Steam 游戏库。现有新加坡节点经 Akamai 在两分钟内传输了 **367.95 MB** 的 DJMAX 内容块，平均 **3.07 MB/s**，最慢的 10 秒窗口为 **2.06 MB/s**。Steam 客户端直连仍约 **0.24 MB/s**，客户端提速验收待完成。 [FWN-01.1](../2026-12-02-fwn-01.1-solution-research/report.md)

## Steam 客户端实测

| 条件 | 实测下载速度 | 内容来源 |
|---|---:|---|
| 宁波直连（CellID 199） | 234.8 KB/s，73,016,832 B / 311 s | `st.dl.eccdnx.com`、`dl.steam.clngaa.com` |
| 香港直连（CellID 33） | 235.2 KB/s，六条稳定下载读数的均值 | 创建了东京 SteamCache 接口，退出时仍有两个国内 CDN 的下载连接 |
| 回切宁波（CellID 199） | 240.5 KB/s，恢复下载后的首条读数 | `st.dl.eccdnx.com`、`dl.steam.clngaa.com` |

先在 Steam 内切换到香港，随后恢复宁波。香港任务从 22:21:28 下载至 22:26:50 挂起。以香港和回切宁波后两次启动的进度差计，322 秒内新增 57,055,184 B，折合 177.2 KB/s。一处地区误选在重启前已纠正，实际会话以内容日志里的 CellID 为准。 [宁波基线](evidence/steam-ningbo-baseline.txt) · [香港日志](evidence/steam-hongkong.txt) · [回切日志](evidence/steam-ningbo-return.txt) · [Steam 下载区说明](https://help.steampowered.com/en/faqs/view/21F5-8D5D-0141-7A5E)

显式发给回环代理的内容块请求成功。给 Steam 单独传入代理环境变量并启动的命令被自动审批拒绝，返回 `blocked by policy`。TUN 和临时系统路由的客户端复验仍待授权。结束时系统代理仍为直连，临时 Mihomo 进程已退出，WLAN 日志在测试时段无断开记录。 [代理正控](evidence/process-proxy-control.jsonl) · [接入与恢复核查](evidence/conditions.json)

## 游戏内容块实测

从本机缓存的 DJMAX depot 960171 清单选块，向 `steampipe.akamaized.net` 发 HTTPS 请求。以 HTTP 200 且实收长度与清单一致的完整块计量。Mihomo v1.19.32 只监听回环地址，探针显式选择代理路径。先筛 14 个现有节点，再用 12 条并发连接复测。表中的时长排除预热。 [SteamPipe 文档](https://partner.steamgames.com/doc/sdk/uploading) · [SteamKit 内容块请求与长度校验](https://github.com/SteamRE/SteamKit/blob/master/SteamKit2/SteamKit2/Steam/CDN/Client.cs)

| 同一 Akamai 来源 | 测量窗口 | 实收完整块 | 平均速率 | 10 秒窗口最低 |
|---|---:|---:|---:|---:|
| 直连 | 50 s | 0 B | 0 MB/s | 0 MB/s |
| 新加坡 VLESS | 60 s | 181,742,880 B | **3.029 MB/s** | **2.296 MB/s** |
| 美国 VLESS | 60 s | 172,235,536 B | 2.871 MB/s | 1.979 MB/s |
| 美国 Hysteria2 | 60 s | 0 B | 0 MB/s | 0 MB/s |
| 新加坡 VLESS（另一组块） | 120 s | 367,954,592 B | **3.066 MB/s** | **2.064 MB/s** |

前四组使用同一清单的同一确定性块序列，顺序执行。美国 Hysteria2 同一节点在先前 20 秒筛选中曾达到 2.578 MB/s。回切宁波且游戏恢复下载后，用新加坡节点换一组块再测两分钟。探针与 Steam 同时使用 WKU-VPN，探针接收的内容块未写入游戏库。 [单块筛选](evidence/node-screen.jsonl) · [吞吐筛选](evidence/node-shortlist.jsonl) · [一分钟复测](evidence/node-confirm.jsonl) · [直连对照](evidence/akamai-direct.jsonl) · [重复测量](evidence/node-repeat.jsonl)

同一个新加坡节点中转 `cache2-tyo3.steamcontent.com` 时，30 秒平均 **2.726 MB/s**，三个 10 秒窗口最低 **1.785 MB/s**。Steam 在香港直连会话中创建过这个缓存接口，可用作分流复验的目标。 [CDN 交叉筛选](evidence/cdn-cross-check.jsonl) · [东京缓存复测](evidence/node-repeat.jsonl)

## 长期使用成本与影响

现有节点已能承载实测流量。通过节点传输 10 GB 内容会产生至少 10 GB 的下行转发，订阅扣量取决于服务商计费。按 3 MB/s 估算，10 GB 的纯网络传输约 56 分钟，宁波基线约 11 小时 50 分钟。

在回环代理复测前和复测中，各用独立的 curl 进程直连 GitHub 三次，均收到 HTTP 200，总耗时中位数分别为 1.44 s 和 1.54 s。同场运行的 Steam 直连任务在 Akamai 复测窗口内记录了 220.0 和 207.1 KB/s，复测结束后记录 234.9 KB/s。这组时序样本覆盖一个 HTTPS 目标和同一台电脑上的 Steam 下载。 [直连对照](evidence/unrelated-direct.jsonl) · [Steam 同场读数](evidence/steam-ningbo-return.txt)

客户端复验可先用新加坡节点，按 `steam.exe` 与实测内容 CDN 的交集分流，只在大体积下载时启用。之后用同一任务的 Steam 字节进度和代理命中记录验证，再观察日常应用的延迟。规则范围控制了送往节点的流量，下载仍会占用共享接入带宽。 [Mihomo 路由规则](https://wiki.metacubex.one/en/config/rules/) · [Mihomo TUN 配置](https://wiki.metacubex.one/en/config/inbound/tun/)

## 复测

复用 [Steam 日志提取脚本](../2026-12-02-fwn-01-steam-downloads/scripts/read-steam-content.ps1) 记录 AppID、进度、CellID 和速率。内容块探针使用 Python 3.10 和 HTTPX 0.28。将 `$manifest` 设为本机相应 depot 清单，将 `$proxy` 设为已选节点的回环 HTTP 代理地址。省略 `--proxy` 可测同一 CDN 的直连。

```powershell
python .\scripts\measure-depot.py --manifest $manifest --depot 960171 --origin https://steampipe.akamaized.net --proxy $proxy --seconds 120 --offset 4000
```
