# FWN-01.1 Steam 下载提速方案研究

2026-12-02，北京时间。基于 Phase 0 至 Phase 2.1 和 FWN-01 的调查结果，筛选能改善实际游戏下载速度的方案。晚间追加读取 DJMAX RESPECT V（AppID 960170）的 14 条 Steam 下载速率日志，均值约 234 KB/s。候选方案的实际提速待测。

## 判断依据

- FWN-01 在宁波、上海、南京请求了不同 CellID，实际连接的内容节点有变化。四组下载阶段的均速仍在约 231–239 KB/s，Steam 下载限额关闭。 [FWN-01 实测](../2026-12-02-fwn-01-steam-downloads/report.md)
- 此前同一接入到 Cachefly 的样本约为 3.3–3.6 MB/s。现有结果支持按目的地表现不同，Steam CDN 供给、上游拥塞和校园流量管理的贡献仍待区分。此前商店恢复涉及另一组节点。 [Phase 1 吞吐对照](../2026-12-01-phase1-controlled-experiments/report.md) · [Phase 2 审查](../2026-12-01-phase2-ab/report.md) · [Phase 2.1 商店取证](../2026-12-01-phase2.1-spontaneous-recovery/report.md)

## 方案排序

| 方案 | 可行性及条件 |
|---|---|
| 更换接入 | 普通 `WKU` 是首选校园对照。学校资料将其描述为接入国内运营商。本机有 `WKU` 配置，本次现场只扫到 `WKU-VPN`。独立蜂窝热点适合短测，宿舍运营商有线宽带可作为长期选项，覆盖情况需现场确认。 [学校网络接入说明](https://admission.wku.edu.cn/sites/admission.prod.dpmgr.wku.edu.cn/files/2024-07/%E6%96%B0%E7%94%9F%E9%A1%BB%E7%9F%A52024.pdf#page=5) |
| 同一 SSID 下中转 Steam 内容流量 | 本机已有 Clash Verge 和节点配置，节点可用性与吞吐待核验。适合验证的中转方案应能确认实际内容连接走候选节点。两段链路中较慢的一段限制总吞吐。奇游列有「Steam 下载与更新」模式，可作为替代候选。 [Mihomo TUN 文档](https://wiki.metacubex.one/en/config/inbound/tun/) · [奇游功能说明](https://www.qiyou.cn/games/209571.html) |
| 从已有副本安装或更新 | 授权设备上有最新版游戏时，优先使用 Steam 本地网络传输或备份恢复。局域网传输要求两端 Steam 在线且设备互通。单次下载用 LanCache 的收益低，缓存命中才能省去已有内容的上游传输。 [Steam 局域网传输](https://help.steampowered.com/zh-cn/faqs/view/46BD-6BA8-B012-CE43) · [Steam 备份恢复](https://help.steampowered.com/en/faqs/view/4593-5CB7-DC3C-64F0) · [LanCache FAQ](https://lancache.net/docs/faq/) |

继续换相邻下载区、单独给商店开代理、增加并发和修改本机 BBR 的验证优先级低。此前四倍连接数仅使所测静态资源的聚合吞吐提高约 37%，测量对象与实际游戏下载不同。BBR 的发送速率控制作用于数据发送端。 [Phase 2 审查](../2026-12-01-phase2-ab/report.md) · [BBR 机制](https://datatracker.ietf.org/doc/draft-ietf-ccwg-bbr/)

## 候选路径实测标准

推荐用同一个 DJMAX 下载任务按直连、候选路径、恢复直连做一次对照。保持下载区与游戏库一致，等每段进入稳定下载阶段，按 Steam 实际新增的下载字节与用时计算速率，记录内容连接与是否有停顿。持续 1 MB/s 是本轮建议的实用门槛。按十进制计量，每下载 10 GB 的网络传输时间从约 12 小时降至约 2 小时 47 分钟。

本轮只读核对日志与接入状态。系统配置未修改，临时路由和切换接入的实测待用户授权。
