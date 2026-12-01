# Fuck-WKU-Network

WKU 校园网路径质量的公开诊断归档。

方法固定为：**只读采集 → 客户端探针 → 对照实验 → 证据归档**。每条结论都能在 `evidence/` 找到对应的原始输出，每个探针都能在 `scripts/` 找到可复现脚本。

## 专项调查

| 日期 | 专项 | 核心结论 | 报告 |
|---|---|---|---|
| 2026-12-01 | Steam 商店错误页、下载长时间 0% | `WKU-VPN` 上不同目标的建连和吞吐差异明显。故障机制、位置与本机过滤驱动的影响仍待对照 | [Phase 1 修订报告](reports/2026-12-01-phase1-controlled-experiments/report.md) |
| 2026-12-01 | 跨网络、跨设备与 NDIS 对照 | 已完成审查修订、Steam 参数核查和固定目标探针。现场配对待条件齐备 | [Phase 2 报告与步骤](reports/2026-12-01-phase2-ab/report.md) |
| 2026-12-01 | 自然恢复现场 | 商店使用了新对端，旧节点仍超时。静态图片可达，视频待核实，游戏下载日志已有内容传输 | [Phase 2.1 取证报告](reports/2026-12-01-phase2.1-spontaneous-recovery/report.md) |

完整索引见 [reports/INDEX.md](reports/INDEX.md)。

## 仓库结构

```
reports/
  INDEX.md                          # 调查索引
  <date>-<slug>/
    report.md                       # 完整诊断报告
    REDACTION.md                    # 脱敏记录（替换规则、逐文件统计、未上传说明）
    MANIFEST.sha256                 # 归档文件校验和
    evidence/                       # 脱敏后的原始证据
    scripts/                        # 本轮使用的诊断与探针脚本
```

## 归档约定

- **原始证据不修改**：未脱敏的原始文件只保留在采集机上，不进入本仓库；归档副本由原始文件逐字节生成，只做脱敏替换。
- **脚本按阶段归档**：保留当轮版本。已执行与待执行的状态、涉及的脱敏规则见各报告及 `REDACTION.md`。
- **公开 IP 保留**：公网跳点、CDN 边缘地址是路径分析的直接证据，不做替换；RFC1918 内网地址、设备标识、账号标识全部替换。
- **可复核**：`MANIFEST.sha256` 覆盖归档目录中除自身以外的文件。

## 已归档调查

- 2026-12-01 — [Steam 网络连接异常](reports/2026-12-01-steam-connectivity/report.md)
