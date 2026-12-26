# 显卡现货与二手行情

真实日历模式从 2025 年 1 月 1 日开市。本季现货在 1、4、7、10 月 1 日更新，季度内保持同一批。采购日期按已知供货节点向后排至季度，实际全球到货依地区和供应商而异。场地、机柜和现金仍限制采购。已有设备照常运行，已签的租约和工单照常履行。

## 游戏数据

游戏直接读取 [hardware_stock.json](../data/hardware_stock.json)。`stock` 管理季度日期和现货型号，`repeat_from` 指定最后一季结束后的循环起点，`cards` 管理规格、价格、场地与上市日期，`used_pricing` 管理二手报价和回收折旧。显卡的 `slot` 用于存档。增加型号时应追加到列表末尾，保留原有编号和型号键。

显卡插画按型号键读取 `assets/gpu_<key>.png`，使用 160 × 104 透明像素画布。增加型号时，在图库中添加对应的 PNG。现货、二手、租用和已装设备都通过同一个型号键读取插画。

## 季度现货

| 开始日期 | 本季现货 |
| --- | --- |
| 2025-01-01 | A100 80GB、H100、MI300 |
| 2025-04-01 | A100 80GB、RTX 5090、RX 9070 XT |
| 2025-07-01 | H800、RTX 5060 Ti 16GB、RTX 5090、B200 |
| 2025-10-01 | Radeon AI PRO R9700、RTX PRO 6000 Blackwell、MI350X、B300 |
| 2026-01-01 | Radeon AI PRO R9700、H100、RTX PRO 5000 72GB、MI355X、B200 |
| 2026-04-01 | RTX 5060 Ti 16GB、RTX PRO 6000 Server、MI350X、B300 |
| 2026-07-01 | Arc Pro B70、RTX PRO 6000 Blackwell、MI355X |
| 2026-10-01 | RTX 5090、Radeon AI PRO R9700、MI350P、RTX PRO 5000 72GB、B300 |

若上市延期到 2027 年，现货沿用后四季度的已知设备轮换。经典日历模式仍按原有的六款设备经营。已存在的历史模式存档会扩展设备目录并保留现金、机柜和设备。

## 二手价格

开局已有流通的 A100、H100、H800 和 MI300 可以从二手渠道采购。其余型号在首次现货后的下一季度进入二手渠道。二手收购和购买看同一季的市场行情。老一代设备随时间降价。同类新货增加时，老卡进一步降价；本季没有该型号现货时，二手供给更紧，报价可能上涨。出售自有设备时，还会在当季二手报价上扣除折旧和回收差价。

例如 2025 年 4 月新货切换后，A100 受到新型号替代，二手报价从 ¥55,200 降到 ¥42,090。H100 退出本季现货后，二手报价从 ¥110,400 升到 ¥122,820。游戏的报价、显存门槛、功耗与场地条件是平衡参数。

## 日期来源

B200 取已知云实例支持节点后入库；B300 取 2025 年 8 月参考日期后入库。RTX PRO 6000 Server 采用 2026 年 1 月的 EC2 G7e 支持记录，MI350P 采用 2026 年 9 月标为可用的公开 OEM 配置。[AWS EC2 SDK 记录](https://github.com/aws/aws-sdk-go-v2/blob/main/service/ec2/CHANGELOG.md) · [Epoch AI 硬件数据](https://github.com/epoch-research/training-cost-trends/blob/HEAD/data/Chip%20dataset-Grid%20view.csv) · [MLPerf MI350P 配置](https://github.com/mlcommons/inference_results_v6.1/blob/5174fca85775/closed/Dell_AMD/systems/XE7745_8xMI350P_2xEPYC-9455.json)

RTX、Radeon 工作站与消费级板卡参考公开的硬件目录，MI350X 与 MI355X 参考 AMD 设备资料，Arc Pro B70 参考 2026 年已经可运行的实机项目和 Intel 软件支持。[板卡规格目录](https://github.com/RonnyMuthomi/GPUs-Specs/blob/HEAD/gpu_1986-2026.csv) · [AMD 设备资料](https://github.com/ROCm/aiter) · [Intel B70 支持资料](https://github.com/intel/llm-scaler)
