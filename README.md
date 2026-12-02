# Fuck-WKU-Network

本项目研究温州肯恩大学（WKU）校园网的接入与出口架构、带宽分配机制和连接不稳定的根因，并验证可在正常校园接入条件下实施的网络优化。Steam 提供容易复现和量化的实验流量，开源镜像、软件分发和本机事件为其他对照。

当前优先研究 **FWN-02 校园网络机制**。先识别低速作用在哪一层，再判断哪些问题可以通过官方接入和资源来源优化，哪些需要校方或运营商调整。FWN-01.2 保留为同一校园接入下的历史路径对照。

## 专项调查

| 日期 | 专项 | 核心结论 | 报告 |
|---|---|---|---|
| 2026-12-02 | FWN-02 校园网络机制 | 两条直连流合计 5 秒平均 26.3 Mb/s，低速随目的路径和时段变化。七天日志区分了周期性无线安全事件、关机和切网 | [FWN-02 研究报告](reports/2026-12-02-fwn-02-campus-network/report.md) |
| 2026-12-01 | Steam 商店错误页、下载长时间 0% | `WKU-VPN` 上不同目标的建连和吞吐差异明显。故障机制、位置与本机过滤驱动的影响仍待对照 | [Phase 1 修订报告](reports/2026-12-01-phase1-controlled-experiments/report.md) |
| 2026-12-01 | 跨网络、跨设备与 NDIS 对照 | 已完成审查修订、Steam 参数核查和固定目标探针。现场配对待条件齐备 | [Phase 2 报告与步骤](reports/2026-12-01-phase2-ab/report.md) |
| 2026-12-01 | 自然恢复现场 | 商店使用了新对端，旧节点仍超时。静态图片可达，视频待核实，游戏下载日志已有内容传输 | [Phase 2.1 取证报告](reports/2026-12-01-phase2.1-spontaneous-recovery/report.md) |
| 2026-12-02 | FWN-01 Steam 下载提速 | WKU-VPN 上三地实测约 231–239 KB/s，已恢复宁波 | [FWN-01 实测报告](reports/2026-12-02-fwn-01-steam-downloads/report.md) |
| 2026-12-02 | FWN-01.1 下载提速方案研究 | 优先验证独立接入或 Steam 游戏内容中转，提速待实测 | [FWN-01.1 研究报告](reports/2026-12-02-fwn-01.1-solution-research/report.md) |
| 2026-12-02 | FWN-01.2 下载提速验证 | 新加坡节点的 DJMAX 内容块实测约 3 MB/s，Steam 客户端提速待验证 | [FWN-01.2 实测报告](reports/2026-12-02-fwn-01.2-speed-validation/report.md) |

完整索引见 [reports/INDEX.md](reports/INDEX.md)。

## 仓库结构

```
reports/
  INDEX.md                          # 调查索引
  <date>-<slug>/
    report.md                       # 实验结果与结论
    REDACTION.md                    # 脱敏记录（替换规则、逐文件统计、未上传说明）
    MANIFEST.sha256                 # 归档文件校验和
    evidence/                       # 脱敏后的原始证据
    scripts/                        # 本轮使用的复现脚本
```

## 归档约定

- **原始证据不修改**：未脱敏的原始文件只保留在采集机上，不进入本仓库；归档副本由原始文件逐字节生成，只做脱敏替换。
- **脚本按阶段归档**：保留当轮版本。已执行与待执行的状态、涉及的脱敏规则见各报告及 `REDACTION.md`。
- **公开 IP 保留**：公网跳点、CDN 边缘地址是路径分析的直接证据，不做替换；RFC1918 内网地址、设备标识、账号标识全部替换。
- **可复核**：`MANIFEST.sha256` 覆盖归档目录中除自身以外的文件。

## 已归档调查

- 2026-12-01 — [Steam 网络连接异常](reports/2026-12-01-steam-connectivity/report.md)
