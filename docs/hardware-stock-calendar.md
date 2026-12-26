# 显卡现货与二手行情

真实日历模式从 2025 年 1 月 1 日开市。本季现货在 1、4、7、10 月 1 日更新，季度内保持同一批。游戏结合公开上市记录和供应证据排季度到货，实际供货依地区和供应商而异。场地、机柜和现金仍限制采购。已有设备照常运行，已签的租约和工单照常履行。

「设备 → 显卡市场 → 型号目录」可浏览全部 **46 款**设备与首批游戏内到货日。现货、二手和目录都可按 **18 款游戏卡、13 款工作站卡、15 款计算卡**筛选。独立显存版本、低功耗版和明确有记录的区域型号分别建档。

## 游戏数据

游戏直接读取 [hardware_stock.json](../data/hardware_stock.json)。`stock` 管理季度日期和现货型号，`repeat_from` 指定最后一季结束后的循环起点，`cards` 管理类别、规格、价格、场地和资料日期，`used_pricing` 管理二手报价和回收折旧。显卡的 `slot` 用于存档。增加型号时应追加到列表末尾，保留原有编号和型号键。

显卡插画按型号键读取 `assets/gpu_<key>.png`，使用 160 × 104 透明像素画布。增加型号时，在图库中添加对应的 PNG。现货、二手、租用和已装设备都通过同一个型号键读取插画。

## 季度现货

| 开始日期 | 游戏卡 | 工作站卡 | 计算卡 |
| --- | --- | --- | --- |
| 2025-01-01 | Intel Arc B580 | — | A100 80GB、H100、MI300、H200 SXM、H200 NVL、HGX H20、L40S |
| 2025-04-01 | RTX 5090、RX 9070 XT、Intel Arc B570、RTX 5080、RTX 5070 Ti、RTX 5070、RTX 5090 D、RX 9070 | — | A100 80GB、Instinct MI325X |
| 2025-07-01 | RTX 5060 Ti 16GB、RTX 5090、RTX 5060 Ti 8GB、RTX 5060、RTX 5050、RX 9070 GRE 12GB、RX 9060 XT 16GB、RX 9060 XT 8GB | — | H800、B200、H200 NVL |
| 2025-10-01 | RTX 5090 D V2、RX 9060 OEM、RTX 5080 | Radeon AI PRO R9700、RTX PRO 6000 Blackwell、Intel Arc Pro B50、Intel Arc Pro B60、Radeon PRO W7900D、RTX PRO 2000 Blackwell、RTX PRO 4000 SFF、RTX PRO 6000 Max-Q、RTX PRO 4000 Blackwell、RTX PRO 4500 Blackwell、RTX PRO 5000 48GB | Instinct MI350X、B300 |
| 2026-01-01 | Intel Arc B580、RTX 5070、RX 9070 | Radeon AI PRO R9700、RTX PRO 5000 72GB、RTX PRO 4000 SFF、RTX PRO 5000 48GB | H100、Instinct MI355X、B200、H200 SXM、Instinct MI325X |
| 2026-04-01 | RTX 5060 Ti 16GB、Intel Arc B570、RTX 5080、RTX 5090 D V2、RX 9060 XT 16GB | Intel Arc Pro B60、RTX PRO 4500 Blackwell | RTX PRO 6000 Server、Instinct MI350X、B300、L40S、H200 NVL |
| 2026-07-01 | RX 9070 XT、RTX 5070 Ti、RTX 5060、RX 9060 XT 8GB | Arc Pro B70、RTX PRO 6000 Blackwell、RTX PRO 2000 Blackwell、RTX PRO 6000 Max-Q | Instinct MI355X、H200 SXM |
| 2026-10-01 | RTX 5090、RTX 5050、RX 9070 GRE 12GB | Radeon AI PRO R9700、RTX PRO 5000 72GB、Intel Arc Pro B50、Radeon PRO W7900D、RTX PRO 4000 Blackwell、RTX PRO 5000 48GB | Instinct MI350P、B300、Instinct MI325X |

若上市延期到 2027 年，现货沿用后四季度的已知设备轮换。经典日历模式仍按原有的六款设备经营。已存在的历史模式存档会扩展设备目录并保留现金、机柜和设备。

## 二手交易

开局已有流通的 A100、H100、H800 和 MI300 可以从二手渠道采购。其余型号在首次现货后的下一季度进入二手渠道。二手收购和购买看同一季的市场行情。老一代设备随时间降价。同类新货增加时，老卡进一步降价；本季没有该型号现货时，二手供给更紧，报价可能上涨。出售自有设备时，还会在当季二手报价上扣除折旧和回收差价。

二手库存每周一按型号和成色补货。部分档位当周无货，买入会扣减当前批次库存，卖回设备不会补回刚买走的库存。列表显示有货档的最低报价，详情可查看各档剩余数量、成色和日维护费。季度在一周中间切换时，现货变化会更新报价，原有批次的库存仍照常扣减。

| 档位 | 初始成色 | 相对 B 档报价 |
| --- | --- | --- |
| A 档 · 已整备 | 95% | 112% |
| B 档 · 正常使用 | 84% | 100% |
| C 档 · 重载退役 | 62% | 78% |

已购设备实际跑单才会磨损。满载一天降低 0.3 个百分点，部分负载按比例计。低于 90% 后，成色越低，月末累计的维护费越高。回收价同时受成色和持有时间影响。成色低于 90% 的空闲设备可以付费整备至 95%，日维护费回到基础水平。旧档里的自有卡从 100% 成色开始计算。

例如 2025 年 4 月新货切换后，A100 受到新型号替代，B 档参考价从 ¥55,200 降到 ¥40,710。H100 退出本季现货后，B 档参考价从 ¥110,400 升到 ¥122,820。游戏的报价、显存门槛、功耗与场地条件是平衡参数。

## 日期来源

- 游戏卡补齐已核查的 RTX 50 桌面型号、RTX 5090 D 与 D V2、RX 9070 与 9070 GRE 12GB、RX 9060 XT 的两种显存规格、RX 9060 OEM 和 Arc B570。Arc B580 是 2024 年已有设备，加入开局现货。RTX 5070 和 RX 9060 XT 的日期按规格目录口径记录，季度到货已晚于相邻的零售日期。仅有年份或传闻的 SUPER 型号保留在查证范围内，暂未排进采购批次。[公开板卡规格与日期目录](https://github.com/RonnyMuthomi/GPUs-Specs/blob/HEAD/gpu_1986-2026.csv)
- 工作站补入 Arc Pro B50、B60、Radeon PRO W7900D，以及 RTX PRO 2000、4000、4000 SFF、4500、5000 48GB 和 6000 Max-Q。多款 RTX PRO 的 2025 年 3 月日期对应目录中的公布节点，游戏安排在 2025 年第四季度销售。[板卡规格目录](https://github.com/RonnyMuthomi/GPUs-Specs/blob/HEAD/gpu_1986-2026.csv) · [NVIDIA 支持型号](https://github.com/NVIDIA/open-gpu-kernel-modules/blob/580.65.06/README.md) · [Intel 支持资料](https://github.com/intel/compute-runtime)
- H200 SXM、H200 NVL、HGX H20 和 L40S 作为开局前已有的计算设备进入现货，MI325X 进入 2025 年第二季度。B200 取已知云实例支持节点后入库，B300 取 2025 年 8 月目录日期后入库。RTX PRO 6000 Server 采用 2026 年 1 月 EC2 G7e 支持记录，MI350P 采用 2026 年 9 月标为可用的公开 OEM 配置。Rubin、MI455X 的发布及测试记录与商业供货证据分开处理。[Epoch AI 硬件数据](https://github.com/epoch-research/training-cost-trends/blob/HEAD/data/Chip%20dataset-Grid%20view.csv) · [AWS EC2 SDK 记录](https://github.com/aws/aws-sdk-go-v2/blob/main/service/ec2/CHANGELOG.md) · [MLPerf MI350P 配置](https://github.com/mlcommons/inference_results_v6.1/blob/5174fca85775/closed/Dell_AMD/systems/XE7745_8xMI350P_2xEPYC-9455.json) · [AMD MI455X 实测说明](https://github.com/ROCm/rocm-blogs/blob/37caafedde75/blogs/software-tools-optimization/mi455x-vs-mi355x/README.md)
