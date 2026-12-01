# Fuck-WKU-Network

WKU 校园网路径质量的公开诊断归档。

方法固定为：**只读采集 → 客户端探针 → 对照实验 → 证据归档**。每条结论都能在 `evidence/` 找到对应的原始输出，每个探针都能在 `scripts/` 找到可复现脚本。

## 专项调查

| 日期 | 专项 | 核心结论 | 报告 |
|---|---|---|---|
| 2026-12-01 | Steam 商店错误页、下载长时间 0% | 到 Akamai 商店边缘的 TCP SYN 丢失约 20%、有效吞吐约 16 KB/s；Steam 国内 CDN 约 0.9 Mbps；同一张网卡到清华镜像 / Cachefly 可达 1–3 MB/s。故障点在出口路径与目标网段质量，不在 Windows、Steam 客户端、DNS 或代理配置 | [report.md](reports/2026-12-01-steam-connectivity/report.md) |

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
- **脚本原样归档**：脚本是当轮实际执行的版本，只把绝对路径、内网地址和账号标识替换为占位符；占位符清单见各目录的 `REDACTION.md`。
- **公开 IP 保留**：公网跳点、CDN 边缘地址是路径分析的直接证据，不做替换；RFC1918 内网地址、设备标识、账号标识全部替换。
- **可复核**：`MANIFEST.sha256` 覆盖归档目录内的全部文件。

## 已归档调查

- 2026-12-01 — [Steam 网络连接异常](reports/2026-12-01-steam-connectivity/report.md)
