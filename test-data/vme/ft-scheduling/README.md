# VME/ZVT 指令复制与 GEMM 调度

本次实验用 **32×32×32、行主序、带符号 INT8 GEMM** 对比 FT-off / FT-on。每条路径用 `mcycle` 计时，包含实际执行的 A 准备、tile 清零、K 循环、`vtse32` 和最后的 fence。四 tile 复用每轮处理 4 个 K 分量，共 8 轮、32 条 MAC。验证全部 1024 个 INT32 输出。tile 转置版另校验 1024 字节的 A 面板。FPGA/硅上吞吐、完整模型推理和注错覆盖率属于其他实验。

## 从哪里看

- [交互时空图](waveforms/timeline.html)有六个标签，覆盖 31/32 项原调度、`mt4` 提前和下一 K 预取。原调度标签为 FT-on，其余标签可切换 FT-off / FT-on。横轴统一以 `k=20` 的 `mt0` 原件首拍为第 0 拍。可切换标量退休缓冲高亮、RVV ROB 高亮或关闭高亮。队列位置从 0 开始。
- [调度周期总表](results/tile-reuse-scheduling-summary.csv)包含 84 种排法、154 组排法和深度组合。空字段表示该档缺少实测。[原调度深度扫描](results/original-credit-sweep.csv)、[优化排法深度扫描](results/optimized-credit-sweep.csv)和 [16 项搜索](results/16-credit-search.csv)保留原始口径。
- [旧式两 tile 和四 tile 对照](results/legacy-gemm32-scheduling.csv)、[PackA / 直接跨步装 A / 提前完成回传对照](results/legacy-copy-overhead.csv)是前期定位实验。后者同时改变了软件路径、物理退休深度或完成链，读表时要带着各列配置。
- [复现说明](repro/README.md)给出关键 ELF 的构建、仿真和波形导出方式。[来源清单](repro/provenance.json)记录原始波形路径、时间区间和 SHA-256。

## 实测结论

| 调度或条件 | 可见退休名额 | FT-off | FT-on | FT-on 跨 K |
|---|---:|---:|---:|---|
| 四 tile 复用原调度 | 31 | 1317 | 1334 | 首五次 48 拍，末两次 49 拍 |
| 四 tile 复用原调度 | 32 | 1317 | 1327 | 全部 48 拍 |
| `mt4` 提前或已有下一 K 预取版 | 31 或 32 | 1317 | 1327 | 全部 48 拍 |
| 下 A 提前后分段预取 | 27 | 1317 | 1327 | 全部 48 拍 |
| 上 A 拆 3+1、左 B 拆 2+2，16 项最快版 | 16 | 1333 | 1389 | 51 / 55 / 51 / 55 / 51 / 55 / 54 |
| 同一 3+1 / 2+2 排法 | 25–27 的实测档及 32 | 1318 | 1330 | 全部 48 拍 |

- **指令复制与空拍。** 一条 MAC 的 PE 输入从 4 拍变成原件与复制件交替的 8 拍。观察到的连续 load 回传节奏是每 3 拍一条。同轮计算能与访存重叠时，多出的 PE 输入拍只改变组内相位。原调度 32 项时 FT 额外占 **10 拍**。其中末条 MAC 原件首拍到第一条输出 store 握手从 **14** 到 **20** 拍。这个区间有自己的结束事件，和单条 MAC 输入交接不同。
- **31 项原调度的两次 49 拍。** 以 `k=20` 的 `mt0` 原件首拍为 0，上一轮 `mt12` 的完成握手在 31 项为 +8、32 项为 +4。31 项的下半 A 首条 load `vle8.v v24, (a4)` 在 +9 才分发，32 项在 −2 已分发。右半 B 末条 `vle8.v v6, (a0)` 的 remap 回数两档均为 +10。随后 `v24` 的 LSU → RVV 回包在 +13 / +12，remap 回数在 +14 / +13，顺序均为 31 / 32。多出的一拍已经出现在 LSU 回包一级，后面的 load 仍保持每 3 拍回一条。两次跨 K 各多 1 拍，最后一轮内部再多 5 拍，合计 7 拍。
- **容量作用在标量 RetirementBuffer。** 标量分发为 `vtmms` 登记完成和顺序信息，VME 按 `rob_tag` 回传。旧 MAC 在队头时，年轻 `addi` 和 `vle8.v` 即使完成，也要等按序退休才能回收名额。本实验的 `vtmms` 写 tile，走 ZVT RS 和 VME 完成路径。RVV ROB 的占用主要来自向量 load。16 项最快版在 `k=20` 的 +35 至 +43 有下一轮 `vle8.v v20, (a2)` 等待，期间 LSU 有空位，退休队头为旧 `mt4`。
- **容量门槛取决于判据。** 对 3+1 / 2+2 排法，25 项追平自身 32 项总周期。26 项起稳态逐拍分发和自身 32 项一致。27 项起稳态 `nSpace` 始终大于 0。若目标为 **1317 / 1327**，实测的下 A 提前后分段预取在 27 项就达标，28 项起稳态也与自身 32 项逐拍一致且不满。这里的稳态从 `k=4` 首拍到 `k=28` 首拍之前。首轮、末轮和算子首尾另计。16 项搜索在当时实测的候选中没有找到无阻塞排法。

## 逐拍证据

| 文件 | 用途 |
|---|---|
| [原调度 31 项](waveforms/original-31-credit-k20-rtl.csv) / [32 项](waveforms/original-32-credit-k20-rtl.csv) | 退休空位、VME 首拍与完成、lane 0 分发、LSU 原始回包、mapping 入队和 remap 出队 |
| [16 项最快版](waveforms/16-credit-split-prefetch-k20.csv) | 从旧 `mt4` 占队头到下一轮 `v20` 分发。可同时核对 LSU 空位 |
| [25 / 26 项分拆预取](waveforms/split-prefetch-25-vs-26-k20.csv) | +19 同拍应发 `vle8.v v14, (a2)` 和 `addi a2, a5, 0x70`。26 项两条都发，25 项少发后一条 |
| [旧式双 tile 的跨 K 窗口](waveforms/legacy-interleave-cross-k.csv) | 早期追踪标量分发和退休背压的代表窗口，保留原来的事件和时间口径 |

原件首拍按 `zvtPeArray.cntEn=1 && cnt=0 && pass=0` 识别，FT-off 没有 `pass`。VME 整条输入交接按 `uopVld & uopRdy == 1111`，完成回传按 `vmeRtVld && vmeRtRdy`；LSU → RVV 回包按相应的 valid/ready，remap 回数按 `pop_mapinfo`。主时间线在下降沿采样，握手由下一上升沿采纳。FT-on 与 FT-off 是编译配置，不是注错运行。主要深度扫描在物理 **32 项**的环上限制前端可见名额，和实体 16 项的早期对照分开解读。
