# 06 · 门级注错与 FT 软件接口的规划与实施

> 本阶段目标：在综合得到的 TSMC12 门级网表上，完成可复现的 VCS 门级注错流程，
> 拿到代表性算子的无 FT / 生产 FT 对照覆盖率数据，
> 并补齐主机可见的 FT 失败原因上报。
>
> 第一轮正式实验使用的内仓提交为 `b73ac776`，可通过标签 `fi-m5-r1-as-run` 检出。文中沿用运行时的提交号；整理为 `FI:` 前缀后的对应提交具有相同文件树。
>
> 本文件记录计划、验收标准和各里程碑的实施记录（实施记录追加在对应里程碑下，不另开 07）。
> 已有签收证据沿用 05 §12.8、§12.10；数值待实测项标注「待核实」。

| 修订 | 日期 | 内容 |
|---|---|---|
| P1 | 2026-11-29 | 初版计划 |
| P2 | 2026-11-30 | 实施前勘误：M1 接通 `CoreAxi` 主机 CSR，原因码随仲裁事件延后、首次非零保持到核复位，验收改为主机 MMIO 并单列模块级仲裁检查，RVV 耗尽改用 `rvv_arithmetic_ft_trap_cocotb_test`；M2/M3 脚本放内仓、新增独立本地工艺宏、SRAM 单元重新核对、先正常综合再查 tag 存储；M4 不再要求试点凑齐结果类别；M5 抽样与结果分类细化 |
| M0 | 2026-11-30 | M0 实施记录 |
| M1 | 2026-11-30 | M1 实施记录 |
| P3 | 2026-11-30 | M2/M3 按用户决定改为 ffgnp0p88v0c 单角、1 GHz 约束，时序只作参考，不作通过条件；DC 由用户在独立终端执行 |
| P4 | 2026-11-30 | 用户决定：不可纠正错误只做主机上报，删除 FT 专用 trap 注入与相关仲裁/哨兵/tag 副本；M3 的 tag 副本验收改为新网表上的功能验收 |
| M2/M3 | 2026-12-01 | 完整综合证据（`b2f62229` 两套网表：身份、面积口径、时序与证据边界）；门级仿真入口（`4a6afe5b`）；两套网表无故障运行；生产 FT 网表上 RS `rob_tag` 存储位定向注错，主机读到 `11` |
| M4 | 2026-12-01 | 门级注错框架与试点（`cc4a6790`）：入口验证（实测仿真时钟 1250 ps、精度 1 ps；SEU 改为翻转 UDP 状态，并加 `Q_buf` 网络写入的负对照；SET 成对对照）、7 类分类器定向用例、两套网表 90 个故障的固定种子试点、吞吐与 M5 规模估算、全量回归 |
| M5-prep | 2026-12-01 | M5 实施准备（`a2c70151`）：两个正式负载（VME INT8 GEMM 32×32×32、官方 RVV INT8 matmul 4×4×48）接入并在两套网表上与 numpy 逐元素一致，执行单元活动证据；RVV 纠正路径真实 SEU 阳性对照；统计口径；SET 脉宽敏感性方法；144 个故障的固定种子试跑与实测吞吐；正式抽样方案 |
| M5-r1 | 2026-12-02 | M5 第一轮正式实验（`b73ac776`）：B 档 4 900 个故障，两种负载 × 两套网表，14 h 35 min；报表口径按第 2 节修正（范围取自候选表与清单、有效分母、Šidák 合成区间、SET 分组、检测拆分）；PE / RS 的 SEU SDC 显著下降，VME 与 RVV 的合计 SDC 由未保护的 MT 存储与 VRF 主导；FT 自身 SDC 单列 |
| M5-r1e | 2026-12-02 | M5 第一轮勘误：按 M1R 更正 RS 的上报语义（无 trap 注入、观测预算 4 200 拍、「不保证停机」是交付语义）；分开统计 7 个主分类 timeout 与 30 个 detected+超时；第二轮样本量建议改为「已观测 / 情景 / 功效」三档并明确区间重叠不能代替检验；SET 结论收窄到本次负载与模型；FT 自身的敏感面积按故障模型与面积口径分列（原 12.7 : 1 口径不一致，已更正）；2026-12-02 第二轮勘误：RS 上报表述统一为「满足检错上报要求、未评价上报后恢复能力」、样本量按最终 k/n 重新计算、删除跨模型敏感面积合计、修订表列数修正 |

## 里程碑概览

| 里程碑 | 简述 | 前置 | 状态 |
|---|---|---|---|
| M0 | 05 RTL 收尾：VCS 修复 + 生产回归 | — | ✅ `8fee255a` |
| M1 | `ft_cause` 软件接口 + 验收 | M0 | ✅ `4a4f1c8f`（接口沿用，验收由 M1R 取代） |
| M1R | 不可纠正错误只上报：删除 FT trap 注入路径 | M1 | ✅ `cc975023` |
| M1R-2 | 同拍耗尽修复 + 主机轮询验收 | M1R | ✅ `8299339d`、`c1f66512` |
| M2 | 综合与本地工艺适配 | M1R | ✅ 网表 `b2f62229`（base / ftprod），门级入口 `4a6afe5b` |
| M3 | 网表冻结：时序检查 + RS 奇偶功能验收 | M2 | ✅ 已签收（`4a6afe5b`，`b2f62229` 网表冻结） |
| M4 | 注错框架试点（VME INT8 matmul） | M3 | ✅ 已签收（`cc4a6790`） |
| M5 | 正式注错实验 | M4 | 第一轮完成（B 档 4 900，`b73ac776`），待签收；第二轮规模待定（§M5 第一轮正式实验记录 第 9 节） |

---

## M0 · 05 RTL 收尾

**要回答的问题：** 生产配置（VME_FT_ON + VME_FT_RSPAR_ON + RVV_FT_ON，注错宏全关）的 Verilator 和 VCS 回归是否全部通过？

**背景：** 两处 VCS 编译修复（`zvt_pe_array.sv` ftSlotCnt 声明前引用；`rvv_backend.sv` uop_valid_rs2zvt 多驱动组合环）和生产配置回归目标（`vme_core_mini_axi_ft_prod_model`、`vme_base_*`、`vme_ftprod_*`）均尚在工作树，未提交。05 结项提交（外仓 `3757e81d`，内仓 `58325904`）沿用。

**交付物：** 一个提交，包含两处 RTL 修复及生产回归目标定义；原始日志归档至 `test-data/06-prod-regress-<commit>/`。

**通过条件：**
- Verilator 73 个目标全部通过（含 05 原有的 61 个，加新增对照和生产配置目标）。
- VCS `vme_test_ft_prod_vcs` 和 `vme_test_vcs` 均通过，21/21 用例。
- 生产配置和无 FT 基线的 VCS 仿真时间打印在日志中，可供性能估算。

### M0 实施记录（2026-11-30）

**结论：M0 完成。沿用已有的 run3 结果，没有重跑。** 内仓提交 `8fee255a`（基于 `58325904`）。05 的签收结论不变。

**提交内容**：两处 VCS 修复，以及生产配置和基线的回归目标，都是已有工作树里的改动，原样提交。

| 文件 | 改动 |
|---|---|
| `hdl/verilog/rvv/design/Zvt/zvt_pe_array.sv` | `ftSlotCnt/ftSlotNext` 的声明移到 issue record 首次引用之前（VCS 报声明前引用） |
| `hdl/verilog/rvv/design/rvv_backend.sv` | 定义 `VME_FT_ON` 时不再 `assign uop_valid_rs2zvt`，由 `zvt_ft_rs` 单独驱动（VCS 报多驱动） |
| `tests/cocotb/BUILD` | `vme_core_mini_axi_ft_prod_model`（Verilator）、`vme_core_mini_axi_ft_prod_vcs_model`，以及 `vme_{base,ftprod}_{arith,ldst,asm,mlops}` 共 8 个目标 |
| `tests/cocotb/vme_test/BUILD` | `vme_test_ft_prod`（Verilator + VCS，4 shard） |

生产配置：`VME_FT_ON + VME_FT_RSPAR_ON + RVV_FT_ON`，注错宏全关。`TB_SUPPORT` 由 `VERILATOR_BUILD_ARGS` 和 `VCS_DEFINES` 统一给出（[build_defs.bzl:36](tests/cocotb/build_defs.bzl#L36)、[build_defs.bzl:70](tests/cocotb/build_defs.bzl#L70)）。

**为什么已有结果可以对应到提交树**：

| 核对项 | 结果 |
|---|---|
| HEAD | 自 2026-11-29 02:38 起一直是 `58325904`（reflog），run1～run3 都在它上面跑 |
| RTL | `git diff 58325904 8fee255a -- hdl/` 与归档的 `run3_rtl.diff` 字节相同 |
| BUILD | run3 时两份 BUILD 的最后修改时间是 16:07:42。提交前只把 3 行 `TEMP … not committed` 注释改成正式注释，其他内容未动。BUILD 注释不进入任何 Bazel action |
| 时间顺序 | 最后一次 RTL 修改（`rvv_backend.sv`）在 16:52:22。run3 Verilator 约 16:54 开始（17:16 结束，耗时 1348 s），run3 VCS 约 17:16～17:20（229 s），都在修改之后 |
| 是否实际执行 | `Executed 73 out of 73 tests: 73 tests pass.`、`Executed 2 out of 2 tests: 2 tests pass.`，没有 cached |
| 日志收集 | `testlogs_run3/` 共 201 个 `test.log`，回归结束后立即收集 |

尝试过用 `bazel test --check_tests_up_to_date` 直接证明结果缓存命中，但它在 `firtool.runfiles` 的 runfiles 树 action 上报 not up-to-date。这类 action 不进缓存，所以这个检查给不出结论，不作为证据。

**run1、run2 不采用**：run1 只跑了 14 个 Verilator 目标，VCS 的 `ft_prod` 编译失败（ftSlotCnt）；run2 的 73 个 Verilator 目标是在 `rvv_backend.sv` 修复之前跑的，VCS 的 `ft_prod` 又因多驱动编译失败。两次都被 run3 取代，只作为两个 VCS 错误的复现记录保留。

**结果**

- Verilator 73/73 通过：05 的 61 个目标，加上新增 12 个（`rvv_{assembly,load_store,ml_ops}_ft` 3 个、`vme_base_*` 4 个、`vme_ftprod_*` 4 个、`vme_test_ft_prod_verilator` 1 个）。清单见 `targets_run2_verilator.txt`，run3 沿用。
- VCS 2/2 通过，每个都是 21/21 个用例（4 个 shard 依次实际通过 6、5、5、5 个）。
- 官方 VME 用例的 VCS 仿真时间（ns，按 shard 1～4）：

| 目标 | shard 1 | shard 2 | shard 3 | shard 4 | 合计 |
|---|---|---|---|---|---|
| `vme_test_vcs`（无 FT） | 15262.50 | 13850.00 | 12835.00 | 22246.25 | 64193.75 |
| `vme_test_ft_prod_vcs`（生产 FT） | 15306.25 | 13890.00 | 12897.50 | 22327.50 | 64421.25 |

生产 FT 比无 FT 多 0.35%。这个数包括 ELF 加载等与核无关的开销，只用于粗估。生产 FT 在 VCS 上的 4 个 shard 时间与 05 §12.5 中 Verilator 的 RSPAR + RVV FT 配置完全相同。

**证据**：`/home/lizeyu/eng/npu_ft/test-data/06-prod-regress-58325904/`，目录名保留基底提交。`INDEX.txt` 说明各次运行、取舍和对应的提交；`bazel_run3_{verilator,vcs}.log` 是 Bazel 汇总；`testlogs_run3/` 是逐目标日志。该目录已加入外仓 `.gitignore`。

**遗留问题**

- 本机没有 verible/buildifier 等 linter，`utils/run_linters.sh` 未运行（与 05 相同）。
- `vme_*_mlops` 和 `rvv_ml_ops_ft` 都在 73 个目标里且已通过，但这些仿真时间不代表 M5 RVV 对照负载的耗时，后者到 M4/M5 用门级网表实测。

---

## M1 · `ft_cause` 软件接口

> 接口（状态字 `[3:2]`、原因码、首因保持、复位清零）沿用；本节「通过条件」的 1～7 项验收已由 M1R 取代：硬件语义改为只上报、不再向标量核注入 trap，相关用例已按新语义重写。

**要回答的问题：** 主机能否通过总线读到正确的 FT 失败原因码？

### 规格

主机状态寄存器偏移 `+0x8`（普通顶层默认地址 `0x30008`，Highmem 顶层 `0x200008`），新增 bit 3:2：

| `ft_cause[1:0]` | 含义 |
|---|---|
| `2'b00` | 无不可纠正 FT 错误；成功重放保持 00 |
| `2'b01` | RVV 重试耗尽 |
| `2'b10` | VME 重试耗尽 |
| `2'b11` | VME RS 负载奇偶错误 |

行为：
- 原因码与对应的仲裁事件一起传递、一起延后：RVV FT trap 与 VME trap 同拍时 VME 事件被仲裁器延后，延后的那一拍报出的原因码必须是 VME 自己的码，不能串到当拍的 RVV 事件上。
- 首次非零原因码保持，第二种错误不覆盖第一种；只有主机用于启动下一次任务的核复位（`+0x0` 写复位）能清零。
- 现有 `halted`（bit 0）、`fault`（bit 1）和内部 `rob_tag` 的语义不变；软件接口只增加这两位。
- LSU 边界沿用 05 的结论：FT trap 后 handler 可能卡在标量 LSU（03 §3.6、04 §5.7），06 不修 Lsu.scala。所以原因码必须在 handler 卡住时也能从主机侧读到，不能依赖 handler 执行到 ebreak。

### 实现路径

原因码直接从硬件事件来源产生，不在标量侧解码哨兵，以避免极小概率的哨兵编码冲突。
- **Verilog**（`zvt_ft.sv` / `RvvCore.sv`）：
  - `zvt_ft` 在现有 `ft_trap_tag_o` 旁边输出一位类型标志，区分重试耗尽（已有 `s_tag[h]` 分支）和 RS 奇偶错误（已有 `rs_par_tag_i` 分支），见 [zvt_ft.sv:487-512](hdl/verilog/rvv/design/Zvt/zvt_ft.sv#L487-L512)。
  - 仲裁器（[RvvCore.sv:488](hdl/verilog/rvv/design/RvvCore.sv#L488)）在 `vme_pend_tag` 旁边增加 `vme_pend_cause`，与 tag 同拍锁存、同拍释放，从 `src_o` 和类型标志生成 2 位原因码输出。
- **Scala**（连线为主）：
  - `RvvCore` 模板加 `ft_cause_o` 输出端口（2 位，`Option.when(p.enableRvv)`）；
  - `SCore` 或 `Core` 锁存首次非零原因码（实施时选离核复位最近、改动最小的一处）；
  - 主机 CSR 实例是 [CoreAxi.scala:139](hdl/chisel/src/coralnpu/CoreAxi.scala#L139)（`VmeCoreMiniAxi`、`RvvCoreMiniAxi` 经此读 `+0x8`），**必须接通真实原因码**；`CoreTlulCSR.scala` 内另一处实例（`CoreTlul` 包装）同样接通，无 RVV 的配置接 `0`。
  - `CoreTlulCSR` 把原因码拼入状态字 bit 3:2，见 [CoreTlulCSR.scala:202](hdl/chisel/src/coralnpu/CoreTlulCSR.scala#L202)。

实施时核对 `+0x8` 寄存器位宽；`CoreTlulCSR.scala:202` 目前是 `Cat(io.fault, io.halted)`（2 位），拼入 `ft_cause` 后变成 4 位，确认 `statusReg` 声明宽度和读路径兼容。

### 交付物

一个提交（独立于 M0），包含上述 Verilog 和 Scala 改动及验收用例。

### 通过条件

端到端项（1～6）均须通过主机总线（cocotb 的 AXI 主机 MMIO）实际读回 `0x30008`，不使用内部探针：

1. **成功重放（无错误）**：触发一次 RTL 注错但重放成功，`ft_cause=2'b00`。
2. **RVV 重试耗尽**：复用现有 `rvv_arithmetic_ft_trap_cocotb_test`（持续注错配置），`ft_cause=2'b01`。
3. **VME 重试耗尽**：复用现有 `vme_ft_inj_trap`，`ft_cause=2'b10`；handler 卡住（核未 halt）时也须读到。
4. **VME RS 奇偶错误**：复用现有 `vme_ft_rspar_inj_rs_par`，`ft_cause=2'b11`；同上。
5. **普通 trap 不误报**：非 FT 异常（如非法指令、前端 trap）后 `ft_cause=2'b00`。
6. **第二种错误不覆盖第一种、复位清零**：同一次任务内先后出现两种 FT 错误时保持第一种；主机复位后读回 `2'b00`，并能再跑一次正常程序。

模块级项：

7. **仲裁延后不串原因**：在 `rvv_core_ft_trap_arb_test` 中补充检查，延后上报时原因码与被延后的事件一致。

全量回归（Verilator + VCS）通过，不注错时 `ft_cause` 始终为 `2'b00`。

### M1 实施记录（2026-11-30）

**结论：M1 完成。** 内仓提交 `4a4f1c8f`（基于 M0 的 `8fee255a`）。7 项通过条件都有直接证据，另有两个负对照。仍有一个缺口（见下文）：VME 程序的 handler 都能执行到 ebreak，所以「VME 错误下 handler 卡住时可读」没有在 VME 上直接出现，只在 RVV 上出现。

**实现**

| 层 | 改动 |
|---|---|
| `zvt_ft.sv` | 新增 `ft_trap_rspar_o`，与 `ft_trap_o` 同拍：RS 奇偶分支置 1，重试耗尽分支置 0 |
| `zvt.sv`、`rvv_backend.sv` | 透传为 `vmeFtTrapRspar` / `vme_ft_trap_rspar_o` |
| `RvvCore.sv` 仲裁器 `rvv_core_ft_trap_arb` | `vme_pend_rspar` 与 `vme_pend_tag` 同拍锁存、同拍释放；`cause_o` 是本拍送出的 trap 的原因（RVV FT=1，VME=2/3，前端 trap 或无 trap=0）；`ft_cause_o` 是复位以来首个非零 `cause_o`，flush 不清，复位才清 |
| `RvvCore.sv` | 新端口 `ft_cause_o`（无 FT 合并时恒 0）；`[VME_FT_L1_TRAP]` 日志增加 `cause=` 字段 |
| Chisel | `RvvCoreWrapper`/`RvvCoreShim`/`RvvCoreIO` 增加 `ft_cause`；`Core` 输出 `ft_cause`（无 RVV 时为 0）；`CoreAxi` 把它接入 [CoreAxi.scala:139](../coralnpu/hdl/chisel/src/coralnpu/CoreAxi.scala#L139) 的主机 CSR；`CoreTlulCSR` 状态字改为 `Cat(io.ft_cause, io.fault, io.halted)`。只用于测试的 `CoreTlulAxiCSR` 接 0 |

实现上与计划稍有不同：首个非零原因的保持放在仲裁器里，而不是 `SCore`。这样 Chisel 侧只是连线，保持语义也能在模块级测试里直接检查。仲裁器挂在 RvvCore 的复位上，也就是核复位。主机每次启动任务都会做核复位（`execute_from` 对 `+0x0` 依次写 1、写 0），这一下就把原因码清零。`statusReg` 的宽度是 `fetchAddrBits`（32 位），4 位放得下，生成的 RTL 是 `{28'h0, io_ft_cause, io_fault, io_halted}`。

**验收**（全部通过主机 AXI 读 `0x30008`，`core_mini_axi.read_csr(0x8)`，不走内部探针）

`vme_ft_overlap_bench.py` 在每次运行后都读一次状态字，要求 `ft_cause` 等于 trace 里第一个 `cause≠0` 的 L1 trap 的原因；没有 FT trap 时要求为 0。05 的 overlap 和注错目标（开 FT、开 RSPAR、开 RVV FT 的变体）都自动经过这项检查。

| # | 通过条件 | 目标 | 主机读回 |
|---|---|---|---|
| 1 | 重放成功 | `vme_ft_inj_retry_ok`（失败两次，第 3 次通过） | `0x00000001`：halted=1，fault=0，ft_cause=0 |
| 2 | RVV 重试耗尽 | `rvv_ft_cause_host_test`（新，模型、ELF 和 plusarg 与 `rvv_arithmetic_ft_trap_cocotb_test` 相同） | `0x00000004`：halted=0，fault=0，**ft_cause=1**；2000 拍后不变 |
| 3 | VME 重试耗尽 | `vme_ft_inj_trap`、`_rvvft` | `0x0000000b`：halted=1，fault=1，ft_cause=2 |
| 4 | VME RS 奇偶 | `vme_ft_rspar_inj_rs_par`、`rs_young_par` 等 | `0x0000000f`：ft_cause=3 |
| 5 | 普通 trap 不误报 | `vme_ft_host_fe_trap`（新，生产配置，`ov_trap_fe` 不注错，非法 `vwaddu.vx` 在 RvvFrontEnd trap） | `0x00000003`：halted=1，fault=1，ft_cause=0；L1 日志 `source=frontend cause=0` |
| 6a | 第二种错误不覆盖第一种 | `vme_ft_inj_two_traps_rvvft`（新程序 `ov_trap_rvv`：matmul 后接一条年轻的 `vadd.vx`；VME 和 RVV 同时持续注错） | L1 先 `rvv_ft cause=1`（1026250 ps），后 `vme_ft cause=2`（1027500 ps），主机读到 `0x00000007`：ft_cause=1 |
| 6b | 复位清零、可再执行 | 3、4、6a、2 号目标都跑完整的「trap → 再等 2000 拍 → 核复位 → 下一任务」 | 复位期间读到 `0x00000000`；下一任务（VME：`ov_impl=0`；RVV：`vl=1`，不到第 5 次比较）`halted=1 fault=0 ft_cause=0`，RVV 那次结果正确 |
| 6c | 前端 trap 在先，VME trap 在后 | `vme_ft_inj_trap_fe` | L1 先 `frontend cause=0`，后 `vme_ft cause=2`；主机读到 ft_cause=2 |
| 7 | 仲裁延后不串原因（模块级） | `rvv_core_ft_trap_arb_test` 新增 `trap_arb_cause_test`；随机测试逐拍检查 `cause_o`/`ft_cause_o`，`vme_rspar` 每拍随机驱动 | 定向：RS 奇偶 VME trap 被 RVV FT 压 3 拍后以 cause=3 报出（这几拍的实时输入是 0）；前端 trap 不置位；先 3 后 2、1 时保持 3；复位清零；flush 拍的脉冲连同原因一起丢弃。随机：81 508 拍、10 次复位，cause 1/2/3 分别 6568/1301/1337 次 |

**handler 卡住时可读**：在 RVV 上直接观测到。`rvv_ft_cause_host_test` 的 trap 之后（`[RVV_FT] flush` 在 295000 ps），过了 2 万拍核仍未 halt，`io_fault` 也一直是 0，这正是 03 §3.6 记录的 LSU 卡死。主机此时读到 ft_cause=1，2000 拍后不变，核复位后清零，下一任务正常。没有 ft_cause 的话，主机在这种情况下只能等到超时。VME 的定向程序 trap 时没有 vse 在 LSU 槽里，handler 都能执行到 ebreak（halted=1，fault=1），所以 VME 上这种情况没有出现。原因码由 RvvCore 内的寄存器直接给出，不经过 handler 和 LSU，VME 与 RVV 走同一个寄存器和同一条读路径。

另外，`rvv_arithmetic_ft_trap_cocotb_test` 的 BUILD 注释写的是「trap → ebreak → io_fault」，实测是 trap 之后卡死，不会出现 io_fault。该目标是 manual，只用来看日志，注释留到以后统一修正。

**模块级 `zvt_ft` 原因位**：`zvt_ft_rspar_unit` 每次 trap 都检查 `ft_trap_rspar_o=1`（`_expect_trap`）。retry 分支的 0 由整核的 cause=2 覆盖。

**回归**（`4a4f1c8f`，干净工作树）
- Verilator：M0 的 73 个目标，加上 `vme_ft_host_fe_trap`、`vme_ft_inj_two_traps_rvvft`、`rvv_ft_cause_host_test`，共 76 个。`Executed 76 out of 76 tests: 76 tests pass.`（941 s）。同一次还构建了 Highmem 顶层的 Verilog。
- VCS：`vme_test_vcs`、`vme_test_ft_prod_vcs` 各 21/21，4 个 shard 的仿真时间与 M0 逐个相同（64193.75 / 64421.25 ns），说明原因寄存器不影响时序行为。
- 第一次尝试把 ChiselSim 的 `coralnpu_core_axi_csr_tests` 也放进了列表。本机没有 `lz4.h`（`lz4-devel` 未装），Verilator 运行库编译失败，导致整次构建中止。这是环境问题。重跑去掉了该目标，原日志保留在 `attempt1_build_error/`。装好 lz4-devel 后补跑该目标（它只有在 poke `halted`/`fault` 时检查状态字，`ft_cause` 接 0）。

**负对照**（正例日志归档之后才跑；每次用 `git checkout` 恢复）
- 延后的 VME 报告改用实时 `vme_rspar_i`：`rvv_core_ft_trap_arb_test` FAILED，`cause 3 != expected 2`。
- `ft_cause` 改成取最后一个非零原因：FAILED，`ft_cause 1 != expected 2`。

**证据**：`/home/lizeyu/eng/npu_ft/test-data/06-m1-4a4f1c8f/`（`INDEX.txt`、`host_status_summary.txt`、`bazel_{verilator,vcs}.log`、`testlogs_*`、`neg/`），不入库。

**遗留**
- 装 lz4-devel 后补跑 `coralnpu_core_axi_csr_tests`。
- Highmem 顶层（`0x200008`）只构建了 Verilog，没有用主机读验证（06 不做 Highmem 门级）。
- 本机没有 linter（同 M0）。

---

## M1R · 不可纠正错误只做主机上报

**要回答的问题：** 去掉 FT 专用的指令异常注入后，不可纠正错误还能不能被主机可靠读到，普通 trap 与容错机制是否照旧？

**背景：** M1 把 RVV/VME 的 FT 失败做成 LOAD/STORE 哨兵指令，经 `rvv_core_ft_trap_arb` 与前端 trap 合并后送进标量核，靠 trap 的 flush 结束 FT 工作。按 P4 的决定，本轮改为「上报即完成职责」：不要求核停机、handler 执行完、内存无副作用或下一任务正确；同时把这条注入路径及其消费者全部清掉。

### 硬件语义

1. 比较通过或重放成功沿用既有机制，程序继续；成功重放本身不置原因码。
2. RVV 重试耗尽 → `01`，VME 重试耗尽 → `10`，VME RS 负载奇偶错误 → `11`；主机读状态字 `+0x8` 的 `[3:2]`。`00` 表示本次核复位以来没有确认过不可纠正的 FT 错误。
3. `ft_cause` 记录首次有效失败，后来的错误不覆盖；两源同拍有效时 RVV 优先。
4. 正常 flush 取消尚未成立的工作；已经确认并锁存的原因跨普通 flush 保持，只有核复位清零。
5. FT 事件不再注入标量核：`trap_valid_o` / `trap_data_o` 恢复为 f385a31b 的前端直连，官方异常处理与 flush 对 FT 在途工作的清理不变。
6. 保留「比较失败不放行」和「RS 奇偶错阻止坏表项发射」。耗尽之后不再重试，也不再上报第二次。

### 实现

| 层 | 改动 |
|---|---|
| `RvvCore.sv` | 删除 `rvv_core_ft_trap_arb`（trap 合并、VME pending/sent、LOAD/STORE 哨兵）与 `RVVCORE_FT_TRAP_MERGE`；新增 `rvv_core_ft_cause`：两路单拍事件 → 原因码，锁存首个非零，只有复位清零。前端 trap 直连输出。`[VME_FT_L1_TRAP]` 行保留但只表示真正的前端 trap；新增 `[VME_FT_ERR]` 行，每个确认的错误一行 |
| `rvv_backend.sv` | `ft_trap_valid_o/ft_trap_data_o` → `ft_err_valid_o`；VME 侧 `vme_ft_trap_valid_o/rob_tag_o/rspar_o` → `vme_ft_err_valid_o/vme_ft_err_rspar_o`；RS 的 `datain_tag`/`par_tag` 连线删除 |
| `rvv_backend_ft.sv` | 删除 LOAD 哨兵、`trap_data` 的 tag/PC 打包和 `trap_sent`；耗尽时只发一拍 `err_valid_o` 并放弃该表项（不重放、不重报）；`tag` 数组下移到仿真侧 |
| `zvt_ft.sv` | `ft_trap_o/ft_trap_tag_o/ft_trap_rspar_o` → `ft_err_o/ft_err_rspar_o`；`FT_TRAP` 改名 `FT_FAILED`；删除无读者的 `pass_tag_o` 与 `rs_par_tag_i`；`s_tag` 只在仿真侧保留（`ifndef SYNTHESIS`） |
| `zvt_ft_rs.sv` | 删除 `tag_mem` / `datain_tag` / `par_tag` 与 `TW` 参数、`inj_tmask` 注错钩子；负载 `rob_tag` 保留，仍由负载奇偶覆盖 |
| `zvt.sv` | 相应端口与连线；RSPAR trace 的 `trap_req=` 改为 `err_req=`，`tag_copy=` 删除 |
| Chisel | 无改动：`ft_cause` 端口与状态字位段沿用 M1 |

### 为什么耗尽分支要改

`zvt_ft` 原来在 `FT_TRAP` 里等 flush 才退出；现在没有 trap，也就没有 flush，工作会永远停在那里（这正是「不保证核停机」的含义）。`rvv_backend_ft` 原来用 `trap_sent` 抑制后续 trap、靠 flush 清除。若照旧进入「重放」分支，`retry` 会在 `RW` 位宽内回绕并无限重放；现在耗尽即放弃表项（`vld` 保留、`pend=0`），不会再有结果或比较，也不会重报。

### 测试映射（旧 → 新）

| 旧 | 新 | 覆盖变化 |
|---|---|---|
| `rvv_core_ft_trap_arb_test`：3 个 testcase，每拍检查 trap 优先级、VME 延后上报、每 flush 一次、哨兵与 tag | `rvv_core_ft_cause_test`：2 个 testcase，每拍检查原因码 | trap 合并、pending/sent、哨兵、tag 的检查随机制删除；保留并加强原因码映射（1/2/3）、同拍 RVV 优先、首因保持、仅复位清零、单拍延迟 |
| full-core bench 从 `[VME_FT_L1_TRAP]` 的 `source/cause` 取 FT 原因 | 从 `[VME_FT_ERR]` 取 | L1 trap 行只表示真正的前端 trap（`source=frontend cause=0`） |
| `vme_ft_inj_trap`：trap → L1 → handler → flush | 同一注入：只上报 cause=2，无 trap、无 flush，insn0 不 pass、不 retire | 「耗尽后不再发第 4 次尝试」不变 |
| `vme_ft_inj_trap_fe`：前端 trap 先到 L1，VME trap 随后 | 前端 trap 照常出现在 trap 输出（cause=0），但核按序取不到它（更老的 VME 指令永不退休），因此没有 flush；VME 耗尽上报 cause=2 | 按新语义重写；这是「核不一定会停机」的直接证据 |
| `vme_ft_inj_two_traps`：两源都到 L1 | 两源各发一次 `[VME_FT_ERR]`，主机保持先到的原因 | |
| rspar 定向用例：trap 带原 tag、随后 flush | 上报 cause=3、无 flush；报告不再带 tag，归属由 trace 与「坏表项从未发射/提交/退休」检查 | `rspar_unit_tag_test` 删掉「只翻 tag 副本」一例（副本已不存在） |
| `zvt_ft_rspar_unit`、`zvt_ft_unit_*`、`zvt_precise_completion` | 保留，改用 `ft_err_o` | `flush_in_drain` 新增断言：flush 取消的工作不上报 |

### 结果

- **Verilator**：76 个目标全部通过（清单 `targets_verilator.txt`）。第一次全量是 75/76，失败的是 `zvt_ft_rspar_unit`——它的两个 testcase 仍在读已删除的 trace 字段 `trap_req` / `tag_copy`，属测试残留，不是 RTL 缺陷；改测试后该目标通过，随后重跑全量清单通过。
- **VCS**：`vme_test_vcs`、`vme_test_ft_prod_vcs` 均通过，各 4 个 shard（同一 21 用例集合，通过 6/5/5/5）。
- **负对照**（正例日志归档后跑，用 `git checkout` 恢复）：
  - `ft_cause_q <= cause`（后者覆盖前者）→ `rvv_core_ft_cause_test` FAILED，`ft_cause 0 != expected 3`；
  - 同拍让 VME 优先 → FAILED，`ft_cause 2 != expected 1`。
- **ELAB_ONLY=1 预检**（最终提交 `cc975023`，base 与 ftprod 各约 6 分钟）：两套都 exit 0、无 unresolved，各绑定 5 个 `TS1N12FFCLLULVTA512X128M2SWBSHO` 和 2 个 `CKLNQD10BWP6T16P96CPD`。完整综合没有运行。
- **证据**：`test-data/06-cc975023/`（`INDEX.txt`、两次 Verilator 日志、VCS 日志、76+2 个 testlog、`elab/`），不入库。

### 软件接口

`ft_cause` 非零表示本次任务出现了不可纠正的 FT 错误，软件**应将本次输出视为无效**。上报不保证核已经停机，也不撤销此前或在途的内存写入。是否复位、重跑以及如何处理输出缓冲区，由上层软件决定。

### 遗留

- 「已确认的原因跨 flush 保持」在实现上是结构性的：锁存器只有复位输入，没有 flush 项；核在原因置位后不会退休失败指令，也就不会再产生 flush，所以没有单独的端到端用例。模块级用例覆盖了「只有复位清零」和「单拍事件、首因保持」。
- 本机仍无 `lz4.h`（`lz4-devel` 未装），`coralnpu_core_axi_csr_tests` 继续不跑。
- `hdl/verilog/rvv/design/Zvt/zvt_ft_rs_tb.sv` 不在任何 Bazel 目标里，只随源码更新，本轮没有运行它。
- 本机没有 linter（同 M0/M1）。
- Highmem 顶层本轮重新构建通过，但仍未做主机读验证（06 不做 Highmem 门级）。

### M1R 第 2 轮：RVV 同拍耗尽与主机轮询（综合前收尾）

**要回答的问题：** 两个不同 RVV 表项同拍耗尽时是不是都被放弃？主机能不能只靠软件路径（轮询状态字）判断任务失败并读到正确的码？

**发现 1（RTL）**：`rvv_backend_ft` 用同一组 `err[]` 既做「耗尽判断」又做「单比特上报」。`err[j]` 先按端口算，再因较早端口已上报而清零；下面的状态更新又用 `!err[j]` 决定重放还是放弃。两个不同 ROB 表项同拍耗尽时，后一个表项被清零后走了重放分支：`pend` 重新置 2、`retry` 加 1 并在 `RW` 位宽内回绕到 0，于是它在最后一次重试之后又重放两次，之后还能再耗尽、再上报。主机在同一拍只看到一个事件，`ft_cause` 也仍是正确的首因，所以「结束之后读一次 CSR=01」的用例抓不到。

**修正 1**：`exhaust[j]` 逐表项判定，状态更新只按它决定放弃/重放；`err[j]` 退化为同拍归并后的上报位（`err_valid_o <= |err && !flush`），归并只发生在这一处。同一 ROB 表项的双份结果配对、不同表项的独立比较不变；仿真痕迹与 `st_err` 统计改用 `exhaust`。

**新用例（模块级）**：`rvv_backend_ft_dup_err_test`。新增 `rvv_backend_ft_dup_err_wrapper.sv`（端口 0/1 一组、2/3 一组，`dbg_vld`/`dbg_pend`/`dbg_retry` 直接引出实例状态）与 `.vlt`，复用现有 `verilator_cocotb_model` + `cocotb_test_suite` 入口，不新建整核 bench。

| testcase | 内容 |
|---|---|
| `ft_dup_exhaust_same_cycle_test` | 两个表项同拍达到 retry 上限并失配。检查：该拍不放行任何未验证结果、恰好一拍上报、之后 12 拍无 copy-2 发射、两个 retry 都保持上限不回绕、pend 归零、vld 保留；回放阶段先累计 12 次 copy-2 作为正对照 |
| `ft_exhaust_single_and_pair_test` | 同一表项双份结果 → 一次比较、只从端口 0 放行、表项释放；单个表项独自耗尽 → 一次上报、之后不重放、retry 保持上限 |

**负对照**：只把 `rvv_backend_ft.sv` 退回 `cc975023` 的版本 → `ft_dup_exhaust_same_cycle_test` FAIL（`2 copy-2 issues after the last retry: the later entry was replayed although it had none left`）；恢复后 PASS。日志 `neg/dup_err_old_rtl.log`。

**发现 2（测试）**：FT 失败用例的判据不是软件会走的路。`rvv_ft_cause_host_test` 先等 halted 最多两万拍再读状态字；VME 的失败用例先等 trace 里的 `[VME_FT_ERR]`，VME 侧还拿 trace 里第一个 FT 报错的原因码当预期值。核在标量 LSU 卡住时前者等不到，后者也无法发现「主机读到的码是错的」。

**修正 2**：两处都改成真实软件路径——启动任务后轮询 AXI 状态字 `+0x8`；首次读到非零 `ft_cause` 即与该用例预先声明的码比较，匹配判 DETECTED，不匹配立即失败，始终为零由 20000 拍上限报超时。不等 halted、fault、handler 或日志，trace 只在事后诊断。`io_fault`/`io_halted` 未改动；普通非 FT 用例继续 `wait_for_halted()`。

| 失败来源 | 目标 | 预先声明 | 实测首次读到 |
|---|---|---|---|
| RVV 重试耗尽 | `rvv_ft_cause_host_test` | `01` | `01`（130 拍） |
| VME 重试耗尽 | `vme_ft_inj_trap`、`vme_ft_inj_trap_fe` | `10` | `10`（360 / 280 拍） |
| VME RS 奇偶 | `vme_ft_rspar_inj_rs_par`、`_rs_mid_par`、`_rs_tag_par`、`_rs_young_par` | `11` | `11`（rs_par 320 拍） |
| 两源同时失败 | `vme_ft_inj_two_traps` | `01` 或 `10` | `01`（280 拍） |

`two_traps` 是唯一两个错误都可能先到的用例，程序本身不固定顺序，因此对首次非零值接受 1 或 2；它真正的判据仍是「第二种错误不覆盖第一种」（6000 拍 settle 后再读到同一个值，且 trace 里两条上报都在）。原来的「过很久仍然保持」检查（trap 后 2000 拍再读）和核复位清零点保留不变。

**验证**（干净提交 `c1f66512`）
- 定向 10 个目标全部通过：新模块用例 1 个、上表 8 个，加非 FT 对照 `vme_ft_host_fe_trap` 1 个。
- Verilator 全量 77/77：`Executed 66 out of 77 tests: 77 tests pass.`（1028.9 s）。11 个目标复用定向运行的缓存，正是那 10 个定向目标加 `check_commit_uniqueness_test`。
- VCS：`vme_test_vcs`、`vme_test_ft_prod_vcs` 各 4 个 shard 通过（`Executed 2 out of 2 tests: 2 tests pass.`）。
- `ELAB_ONLY=1`（两套并发）：base 6m50s、ftprod 7m36s，均 `dc exit 0`，DC 日志 0 条 `Error`、0 条 unresolved。两个 config 用同一个 RTL 文件（sha256 `39aab5c4…`），只有宏不同。完整综合没有运行。

**命令**（内仓根目录）
```bash
bazel test //tests/cocotb/vme_test:rvv_backend_ft_dup_err_test \
  //tests/cocotb:rvv_ft_cause_host_test_verilator \
  //tests/cocotb/vme_test:vme_ft_inj_trap_verilator \
  //tests/cocotb/vme_test:vme_ft_inj_trap_fe_verilator \
  //tests/cocotb/vme_test:vme_ft_inj_two_traps_rvvft_verilator \
  //tests/cocotb/vme_test:vme_ft_host_fe_trap_verilator \
  //tests/cocotb/vme_test:vme_ft_rspar_inj_rs_par_verilator \
  //tests/cocotb/vme_test:vme_ft_rspar_inj_rs_mid_par_verilator \
  //tests/cocotb/vme_test:vme_ft_rspar_inj_rs_tag_par_verilator \
  //tests/cocotb/vme_test:vme_ft_rspar_inj_rs_young_par_verilator
xargs bazel test --keep_going --test_output=errors < test-data/06-m1r2/targets_verilator.txt
bazel test --config=vcs //tests/cocotb/vme_test:vme_test_vcs //tests/cocotb/vme_test:vme_test_ft_prod_vcs
ELAB_ONLY=1 ./synthesis/vme_core_mini/tsmc12_ft/run_dc.sh base
ELAB_ONLY=1 ./synthesis/vme_core_mini/tsmc12_ft/run_dc.sh ftprod
```

**提交**：内仓 `8299339d`（逐表项耗尽判断 + 模块级回归）、`c1f66512`（FT 失败用例改为主机轮询）。软件接口边界不变：`ft_cause` 非零只表示本次任务有不可纠正错误，输出应视为无效；上报不保证核已停机，恢复与内存清理不在本项目范围。

**证据**：`test-data/06-m1r2/`（`targets_verilator.txt`、`bazel_{verilator,vcs}.log`、`testlogs_*`、`elab/`、`neg/`），不入库。

**遗留**
- 同拍耗尽只有模块级证据。整核没有构造出两个 ROB 表项同拍耗尽的程序：RVV 的 retry 计数没有对外开放的注错点，无法从程序侧凑出同拍。
- `two_traps` 两种原因码的先后顺序仍未固定为单一值。
- 本机仍无 `lz4.h`（`coralnpu_core_axi_csr_tests` 不跑）、无 linter（同 M0/M1/M1R）。

---

## M2 · 综合与本地 TSMC12 工艺适配

**要回答的问题：** 生产 FT RTL 能否在本地 TSMC12 库下综合，时序满足 1 GHz，网表可供后续仿真？

### 工程组织

综合、注错和抽样脚本（含 `fault_sampler`）都放内仓（`coralnpu/synthesis/`、`coralnpu/tests/cocotb/fi/`），用薄的本地 Bazel 目标复用已有的 Chisel 生成、ELF 编译和 VCS 设施；运行时不跨仓调用。外仓 `fault-tolerance-v3-plan/` 只放计划和证据索引。可参考 `/home/lizeyu/eng/coral/synthesis/VmeCoreMiniAxi_fi/syn/` 中适用的 Tcl 脚本和约束（该工程是 FT 之前的 RTL）。专有库、网表和大日志留本机，不入仓库，也不写进文档。

综合两套网表，工艺、顶层（普通 `VmeCoreMiniAxi`）和约束完全相同：
- **无 FT 基线**：`VmeCoreMiniAxi` 不定义任何 `VME_FT_*` / `RVV_FT_*` 宏；
- **生产 FT**：`VME_FT_ON + VME_FT_RSPAR_ON + RVV_FT_ON`，注错宏全关。

正式门级试点先用普通 `VmeCoreMiniAxi`；Highmem 的 SRAM 映射只核对、记录，不综合。

### 工艺宏（由 Bazel 显式传入，不修改生成的 VmeCoreMiniAxi.sv）

**必须定义：**
`VLEN_128`、`ZVE32F_ON`、`ZVT_ON`、`ZVTBF16FMM_ON`、`ZVTI16I32MM_ON`、`TB_SUPPORT`，以及FT 工艺宏 `USE_TSMC12_FT`。

> 新增一个独立的本地 TSMC12 工艺宏，在 `Sram.v` / `ClockGate.sv` 中选择本机 130b 系列单元；上游原有的 `USE_TSMC12FFC` 分支原样保留、不改动、不复用。
> `TB_SUPPORT` 是综合必要项：不定义时，`rvv_backend_ft.sv` 中 FT trap 报出的 `mepc` 会是 0（见 [rvv_backend_ft.sv:378-382](hdl/verilog/rvv/design/rvv_backend_ft.sv#L378-L382)）；上游 ASAP7 综合流程也开启此宏。

**必须关闭：** `VME_FT_INJECT_ON`、`RVV_FT_INJECT_ON`、`SIMULATION`、`FPGA_XILINX`、`ASSERT_ON`、`USE_TSMC12FFC`

### 本地 SRAM 映射（130b 系列，统一目录）

库路径：`/home/tools/tech_lib/tsmc12/mc/tsn12ffcllspsram_20131200_130b/`

下表是计划阶段的记录，M2 实施时从本机库重新核对单元名、库视图（Verilog 模型、Liberty/.db）和管脚，核对结果追加在 M2 实施记录中：

| 逻辑深度 | 宏型号 | RTSEL | WTSEL |
|---|---|---|---|
| 512×128 | `TS1N12FFCLLULVTA512X128M2SWBSHO` | `2'b01` | `2'b01` |
| 2048×128 | `TS1N12FFCLLULVTA2048X128M4SWBSHO` | `2'b01` | `2'b00` |
| 4096×128 | `TS1N12FFCLLULVTA4096X128M4SWBSHO` | `2'b01` | `2'b00` |

**逻辑 128×128（普通顶层 `SramNx128` 分块）：** 用 `512×128` 宏的低 128 行，地址高位接零；保留现有 Chisel 分块策略。

**普通版与 Highmem 的实际 SRAM 映射**：从生成的 RTL 统计每种逻辑深度的实例数，记录在 M2 实施记录中，不预设。

**时钟门控：** 对照旧工程实际使用的 `CKLNQD10BWP6T16P96CPD`，核对本地标准单元模型路径和引脚。

**后仿关键设置：** 包装模块按上表接 RTSEL/WTSEL。读写验收开启模型管脚检查（**不加** `TSMC_NO_TESTPINS_DEFAULT_VALUE_CHECK`）；整核仿真是否加该宏在 M2 实施时定，并记录。

### DC 综合配置要点

先按正常配置综合（`compile_ultra`，保留层次，不预先对 FT 层次加 `dont_touch`、不预先关边界优化或寄存器合并），再在 M3 检查 FT 冗余存储是否被合并；确有合并时才对相应寄存器做局部保护。

需要补充或确认：
- 时序角用实际可用的 tt 或 ss 角（旧工程只链接 ff，偏乐观），记录实际 PVT；
- clock uncertainty、IO 约束（输入驱动单元、输出负载）和 `write_sdf`；
- SVF、映射网表、面积/时序/功耗报告。

### 交付物

- 两套网表（无 FT 基线和生产 FT），记录源提交号、功能宏、库版本、约束、实际 PVT；
- DC 面积报告（VME 口径和全芯片口径，格式与 04 附录一致）；
- 时序报告：1 GHz 下的 WNS 和关键路径（重点是 `ft_pass` 组合路径和 RS 奇偶发射路径）；
- 大文件（网表、ddc、SVF、work 目录）加入 `.gitignore`，只入库脚本；报告摘要写入本文件。

### 通过条件

- 两套网表综合无 error，DC 报告无 unresolved reference；
- DC .db、Liberty cell 与 VCS 仿真模型匹配（所用 SRAM 宏均有对应 VCS 模型）；
- 实际 SRAM 实例数与 RTL 统计一致；
- 对每种 SRAM 映射做读写验收：首地址、末地址、部分字节写、高地址位，开启模型默认管脚检查；
- 在无 FT 基线和生产 FT 网表上各跑一次上游 `rvv_core_mini_axi_netlist_test_suite`（[build_defs.bzl:99](tests/cocotb/build_defs.bzl#L99)）中适用于 `VmeCoreMiniAxi` 的基本读写用例。


### M2 实施记录（2026-11-30）

**已完成**：内仓提交 `26f3e8dd`。

| 项 | 结果 |
|---|---|
| 工艺宏 | 新增 `USE_TSMC12_FT`（[Sram.v](../coralnpu/hdl/verilog/Sram.v)、[ClockGate.sv](../coralnpu/hdl/verilog/ClockGate.sv)）。上游 `USE_TSMC12FFC` 分支内容不变，只是 `ifdef` 改成了 `elsif` |
| SRAM 单元（从本机库核对） | 4096 → `TS1N12FFCLLULVTA4096X128M4SWBSHO`，2048 → `TS1N12FFCLLULVTA2048X128M4SWBSHO`，512 → `TS1N12FFCLLULVTA512X128M2SWBSHO`；128 用 512 宏的低 128 行，地址高 2 位接 0。三个宏的管脚相同（BIST/SLP/DSLP/SD/CLK/CEB/WEB/A/D/BWEB/CEBM/WEBM/AM/DM/BWEBM/Q/PUDELAY/RTSEL/WTSEL）。仿真模型检查的 RTSEL 均为 `01`；WTSEL 为 512：`01`，2048/4096：`00`。视图有 VERILOG、CCS/NLDM `.lib`；`.db` 只有 ffgnp0p88v0c |
| 时钟门控 | `CKLNQD10BWP6T16P96CPD`（TE/E/CP/Q），标准单元库 Verilog 和 ff `.lib` 中都有。上游 `USE_TSMC12FFC` 用的 `6T20…LVT` 本机没有 |
| 工艺角 | 用户决定（P3）：标准单元 `tcbn12ffcllbwp6t16p96cpdffgnp0p88v0c.db`，SRAM `*_ffgnp0p88v0c.db`；1 GHz 约束，时序只作参考 |
| 实际 SRAM 映射 | 普通 `VmeCoreMiniAxi`：5 × 512（ITCM、DTCM 的 bank，`RawTlulSram*`）；Highmem：32 × 4096。门级试点只需要 512 宏 |
| SRAM 读写验收 | `sram_check/run_sram_check.sh`（VCS，真实模型，**不加** `TSMC_NO_TESTPINS_DEFAULT_VALUE_CHECK`）：128/512/2048/4096 四种深度，每种都覆盖首地址、末地址、每个地址位单独置位、每个地址位单独清零、偶数字节写、最高字节写、邻址不受影响。共 102 次读，0 错，模型 Error 0 条。负对照：512 的 RTSEL 改成 `00` 后，模型报 490 行 `input RTSEL should be set to 2'b01`，脚本判 FAIL |
| 时钟门控检查 | 同一脚本：enable=te=0 时 0 个门控沿，enable=1 或 te=1 时每拍都有 |
| DC 流程 | [synthesis/vme_core_mini/tsmc12_ft/](../coralnpu/synthesis/vme_core_mini/tsmc12_ft/README.md)：`run_dc.sh base\|ftprod`。两套配置用同一个 `VmeCoreMiniAxi.sv`、同一工艺、同一约束，只有 define 不同。不预加 dont_touch，也不关寄存器合并；`compile_ultra -no_autoungroup`。输出 netlist、ddc、svf、sdc、sdf、面积/时序/功耗/QoR、层次表、FI 候选管脚表（沿用旧工程 `export_fi.tcl`）。`run_info.txt` 记录提交号、RTL 与网表的 SHA256 |
| 预检（`ELAB_ONLY=1`） | base、ftprod 都 analyze/elaborate/link 通过，各约 6 分钟，无 unresolved。各绑定 5 个 `TS1N12FFCLLULVTA512X128M2SWBSHO`、2 个 `CKLNQD10BWP6T16P96CPD`；ftprod 中 `u_zvt_rs`、`vme/u_zvt_ft`、`u_ft` 都是独立层次 |

**完整综合**：用户在物理机上从 `b2f62229` 的 `synthesis/vme_core_mini/tsmc12_ft/` 运行 `./run_dc.sh base` 与 `./run_dc.sh ftprod`（2026-11-30 20:18 起，base 约 9.0 h、ftprod 约 10.0 h，两套 DC 均 exit 0），结果见下面的“M2 实施记录（续）”。

### M2 实施记录（续，2026-12-01）：综合结果与门级入口

**网表身份**（2026-12-01 重算 SHA-256，与 `run_info.txt` 一致）

| 配置 | 网表 | SHA-256 | 宏 |
|---|---|---|---|
| base | `runs/base-b2f62229/out/VmeCoreMiniAxi_mapped.v` | `ea2fc8171102d8ada09dbc4cf97869685ef115d5dceeb1bf7b5de4454e6a7c62` | 无 FT 宏 |
| ftprod | `runs/ftprod-b2f62229/out/VmeCoreMiniAxi_mapped.v` | `e63c7942637bdf94bbdb598fc4e757cc20fa6d41809804edaf417609d23d938b` | `VME_FT_ON VME_FT_RSPAR_ON RVV_FT_ON` |

两套使用同一份 RTL（`VmeCoreMiniAxi.sv` sha256 `39aab5c4…`）、同一工艺角、同一约束。公共宏为 `VLEN_128 ZVE32F_ON ZVT_ON ZVTBF16FMM_ON ZVTI16I32MM_ON TB_SUPPORT USE_TSMC12_FT`，工艺角为标准单元和 SRAM 均 `ffgnp0p88v0c`（0.88 V），约束为 `io_aclk` 1.0 ns，DC 版本 W-2024.09-SP1。两套各有 5 个 `TS1N12FFCLLULVTA512X128M2SWBSHO`、2 个 `CKLNQD10BWP6T16P96CPD`。网表中没有 `assign`，也没有 x/z 常量；SRAM 的 RTSEL/WTSEL 由 TIEL/TIEH 接成 `2'b01`，正是模型检查要求的值。原始网表、ddc、报告、FI 候选点表和 `run_info.txt` 保留在 `runs/` 原处，未改动。

**全芯片面积**（`area.rpt`）

| 项 | base | ftprod | 变化 |
|---|---|---|---|
| Total cell area | 634208.336 | 667634.290 | +33425.954（+5.27%） |
| 组合 | 472891.876 | 492084.566 | +19192.690 |
| 时序（Noncombinational） | 113408.814 | 127642.078 | +14233.264 |
| 宏（5 × SRAM） | 47907.646 | 47907.646 | 0 |
| 单元数 / 时序单元数 | 2437900 / 147041 | 2699692 / 167892 | |

**层次面积**（`area_hierarchy.rpt`，µm²，路径相对 `core/rvvCore/rvvCoreWrapper/core/`；完整表 `synth/area_compare.txt`）

| 实例路径 | base | ftprod | 变化 | 说明 |
|---|---|---|---|---|
| `core`（VmeCoreMini） | 579769.3 | 613195.3 | +33425.9（+5.77%） | 顶层增量几乎全在此 |
| `core/score`（标量核） | 90705.2 | 91158.7 | +453.5（+0.50%） | Chisel 未改，属综合差异 |
| `…/core`（RvvCore） | 489049.7 | 522019.4 | +32969.7（+6.74%） | |
| `backend/vme`（zvt） | **347510.8** | **345485.1** | **−2025.7（−0.58%）** | 两套直接对应的 VME 实例 |
| ├ `vme/u_zvt_ft` | — | 5623.3 | +5623.3 | VME 比较提交（含 dupBuf） |
| ├ `vme/zvtMt` | 174371.5 | 165707.3 | −8664.2（−4.97%） | 本地组合 139687→130182，见下 |
| │ └ `zvtMt/mtReg` | 34684.3 | 35525.5 | +841.2 | |
| ├ `vme/zvtPeArray` | 171505.9 | 171542.6 | +36.8 | 交错发射控制 |
| └ `vme` 本层 | 5.0 | 987.9 | +982.9 | 写口复用、RS 奇偶对接等胶合逻辑 |
| `backend/u_zvt_rs` | 4688.7 | 9212.7 | +4524.0（+96.5%） | base 为 `multi_fifo`，ftprod 为 `zvt_ft_rs`（深 12 + 负载奇偶） |
| `backend/u_ft` | — | 28301.0 | +28301.0 | RVV FT（replay_mem 等） |
| `…/core/u_ft_cause` | — | 2.2 | +2.2 | 原因码锁存 |
| RVV 其余 | | | 约 +2.0k | `u_uop_queue` +1398.9、`u_command_queue` +500.3、`u_legal_command_queue` +398.4、`u_rob` +392.5 等 |

**VME 口径**
- **可直接对应的 VME 层次是 `core/rvvCore/rvvCoreWrapper/core/backend/vme`（模块 `zvt`）**：base 347510.8 µm²，ftprod 345485.1 µm²，−0.58%。它包含 `u_zvt_ft`（VME 时间冗余的比较/提交/回滚，含 dupBuf）、`zvt` 本层的 FT 胶合逻辑和 PE 阵列的交错发射控制。它**不包含** VME 的 RS：`u_zvt_rs` 与 `vme` 平级，挂在 `backend` 下。RVV FT（`backend/u_ft`）和原因码（`u_ft_cause`）也不在其中。
- 这个口径之所以是负数，是因为 `zvtMt` 少了 8664 µm²。`zvt_mt.sv` 本身没有 FT 宏，但 FT 开启时它的写端口改由 `zvt_ft` 的提交通路与写口复用驱动（[zvt.sv:688-698](../coralnpu/hdl/verilog/rvv/design/Zvt/zvt.sv#L688-L698)）。在 `compile_ultra` 的边界优化下，zvtMt 本层组合面积从 139687 降到 130182。这是 FT 改变驱动方式带来的综合结果，不能计为 FT 模块面积，也不能当作 FT 的“负开销”。
- 并列给出三个口径供引用：
  - `vme`：−2025.7（−0.58%）；
  - `vme` + `u_zvt_rs`（VME 与其 RS）：352199.4 → 354697.8，+2498.3（+0.71%）；
  - `vme` 去掉 `zvtMt`：173139.3 → 179777.8，+6638.5（+3.83%）。
- FT 专属实例的面积：`u_zvt_ft` 5623.3，`u_zvt_rs` 增量 4524.0，二者合计 10147.3，约占 base `vme` 的 2.9%、base 全芯片的 1.6%。RVV FT `u_ft` 为 28301.0，约占 base 全芯片的 4.5%。
- 不能把顶层 +5.27% 直接归到 VME：其中 RVV FT 约 +30.3k（`u_ft` 加 RVV 队列/ROB 加宽），VME 侧 +10.1k（FT 专属实例），标量核 +0.45k 是综合差异，`zvtMt` −8.7k 来自驱动差异。README 里 618,024 / 343,000 µm² 这两个旧基数来自 FT 之前的旧工程，本次的 base 实测值是 634,208 / 347,511 µm²。

**时序**（只作本次综合的参考，不作全芯片 1 GHz 签核依据）

| 项 | base | ftprod |
|---|---|---|
| 约束 | 只有 `create_clock -period 1.0 [get_ports io_aclk]`；没有 IO 延迟、时钟不确定度和输入驱动/输出负载，理想时钟，ZeroWireload | 同左 |
| 已约束路径 WNS / TNS / 违例路径 | 0.00 / 0.00 / 0 | 0.00 / 0.00 / 0 |
| hold | 0.00 / 0.00 / 0 | 0.00 / 0.00 / 0 |
| 关键路径（QoR） | 1.00 ns，61 级 | 0.99 ns，65 级 |
| 最差路径（timing.rpt 第 1 条） | `backend/u_lsu_rs/u_rptr_reg/q_reg_1_` → `score/lsu/slot/state_cells_62_rowAddr_reg_27_`，到达 0.99 ns，setup 0.01，slack 0.00 | `vme/zvtPeArray/peBlkID_1__peBlock/adderRow_1__adderCol_5__…/u_handshake/…valid_reg` → 同一 adder 的 `u_float_lane/…mid_reg/q_reg_sticky_msb_`，到达 0.99 ns，slack 0.00 |
| 前 10 条路径的分布 | 2 条 RVV LSU RS → 标量 LSU，8 条 VME PE 浮点乘/加 | 3 条 RVV LSU RS → 标量 LSU，7 条 VME PE 浮点加；**没有一条经过 `u_zvt_ft`、`u_zvt_rs` 或 `u_ft`** |
| 未约束端点（`check_timing`） | 427（输出端口 418；内部 9 个：`cg/u_cg/TE`、`rst_sync/icg/u_cg/TE`、4 个 `rst_delay_reg` 的 CDN、3 个 irq 寄存器 D） | 同左（两套清单完全相同） |
| 最大电容违例 | 22 条网络 | 17 条网络 |
| 最大转换时间违例 | 0 | 0 |

**ft_pass 与 RS 奇偶发射路径的证据边界**：`timing.rpt` 用 `report_timing -nworst 10 -max_paths 10` 生成，只保留全设计最差的 10 条路径，因此不能单独给出这两条路径的 slack 和级数。现有报告能支持的结论是：
- 两者都是 `clk` 组内的寄存器到寄存器路径。起点是 `u_zvt_ft` / `u_zvt_rs` 的寄存器，经发射视图读取、奇偶校验和 `issue_go`/`par_trap`，终点在 PE 阵列、`u_zvt_ft`、RS 指针等内部寄存器。
- 两者都不在 `check_timing` 列出的 9 个内部未约束端点中，所以都受约束。
- QoR 显示该组 0 条违例路径，所以它们在本次 ff 角、理想时钟、零线载的条件下 slack ≥ 0。
- 它们没有出现在最差 10 条中，但这只说明它们不比 slack 0.00 的路径更差，并不给出具体裕量。

如需具体数值，可在 DC 中 `read_ddc` 已有的 `VmeCoreMiniAxi_mapped.ddc`，再对 `u_zvt_rs/issue_go*`、`par_trap`、`u_zvt_ft/ft_pass_o` 做 `report_timing -through`。这只是读取 ddc 出报告，不需要重新综合，但本轮没有执行。

**功耗**（`power.rpt`，DC 默认翻转率的零延迟估计，只作参考）：base 动态 1.2801 W、漏电 414.9 µW；ftprod 动态 1.3119 W（+2.5%）、漏电 431.1 µW（+3.9%）。

**门级仿真入口**（内仓 `4a6afe5b`，见 M3 实施记录）：两份网表都在零延迟 VCS 上通过主机读写和官方 `vme_matmul_int8_test`。M2 的通过条件因此全部满足：
- 无 error、无 unresolved；
- 宏与 VCS 模型匹配（`.db` 与 Verilog 同为 130b 系列，并开启管脚检查跑通）；
- SRAM 实例数为 5 × 512，与 RTL 统计一致；
- SRAM 读写验收（11-30 `sram_check`，以及本轮在网表上写满并读回全部行）；
- 上游基本读写用例：上游 `core_mini_axi_basic_write_read_memory` 的前三项（字读写、48 B burst 加非对齐读、非对齐写）逐条照做。它后半段按 13 种 AXI 尺寸遍历全部 TCM 的部分，改为一次写满 ITCM/DTCM 全部行再读回，另加 10 处带 strobe 的部分写。这是对上游用例的取舍，没有原样整段运行。

---

## M3 · 网表冻结：时序检查 + RS 奇偶功能验收

**要回答的问题：** 生产 FT 网表的关键路径时序满足约束吗？05 §12.8 关心的 RS 奇偶发射路径在网表上成立吗？

**要核查的项：**
1. `ft_pass` 组合路径（比较 → 完整性 → 换头/提交使能/RS 释放）时序；
2. RS 奇偶检查的发射路径时序；
3. RS 负载里的 `rob_tag` 属于负载本身，仍由负载奇偶覆盖（供旧 trap 报原 tag 的 `tag_mem` 副本已随 M1R 删除，不再有独立存储可查）；
4. 网表上的定向注错（VCS force/deposit）：翻转 RS 负载的 tag 位后，奇偶检查阻断坏表项发射，主机读到 `11`。

**若时序不满足：** 记录 WNS 和关键路径。如需改变架构或吞吐（如 04 §6.5 的出口比较、插气泡，或 RS 内逐组预计算）才能过时序，带报告回来讨论，不自行改 RTL。

**交付物：** 冻结网表标识（文件名 + SHA256），时序 / 面积 / 功耗报告摘要，RS 奇偶功能注错的原始日志。

**通过条件：**
- 1 GHz、实际 PVT 下 WNS ≥ 0，或已按上条带报告讨论并有结论；
- 网表仿真（同 M2 轻量套件）在生产 FT 网表上通过；
- 负载 tag 位翻转的定向用例：坏表项不发射、不提交、不退休，主机读到 `ft_cause=3`。

第 4 项（负载 tag 位翻转 → 主机读到 11）在 P4 时只是定义；2026-12-01 已在冻结的生产 FT 网表上执行，见下面的实施记录。

冻结后，RTL 不再为注错数据修改；只有签收阶段发现的结构性问题才重开。

### M3 实施记录（2026-12-01）

内仓 `4a6afe5b`（单个提交），网表 `b2f62229`（SHA-256 见 M2 实施记录续），证据 `test-data/06-m2m3-gls-b2f62229/`（不入库，见 `INDEX.txt`）。

**门级仿真设施**（全部复用现有 Bazel/VCS/cocotb/coralflow，只新增文件）

| 项 | 内容 |
|---|---|
| 网表入口 | [synthesis/vme_core_mini/tsmc12_ft/BUILD](../coralnpu/synthesis/vme_core_mini/tsmc12_ft/BUILD)：genrule 先校验 SHA-256 等于冻结值，再把网表复制进 bazel-bin；校验不符则构建失败 |
| 模型 | [tests/cocotb/fi/BUILD](../coralnpu/tests/cocotb/fi/BUILD)：`vme_gls_{base,ftprod}_model`（`vcs_cocotb_model`，顶层普通 `VmeCoreMiniAxi`）。链接本机 `tcbn12ffcllbwp6t16p96cpd.v`（120a 标准单元 Verilog）和 `ts1n12ffcllulvta512x128m2swbsho_130b.v`（唯一用到的 SRAM 宏，`-v` 方式）。零延迟（`+nospecify +notimingcheck`），`TSMC_CM_UNIT_DELAY`（SRAM 功能模式，Q 延迟 1 ps，避免与采样触发器竞争）。**未定义** `TSMC_NO_TESTPINS_DEFAULT_VALUE_CHECK`，即 SRAM 管脚检查开启。`+vcs+initreg+random` 编译、`+vcs+initreg+0` 运行，无复位触发器从 0 起步（同上游 netlist 流程）。`-debug_region=cell+lib` 让 VPI 能读写库单元内部节点。去掉 `-kdb`。两个模型各编译约 7.7 min |
| 测试 | `coralflow_test(targets=["vcs"], vcs_model=…)`，测试模块 [tests/cocotb/fi/vme_gls_bench.py](../coralnpu/tests/cocotb/fi/vme_gls_bench.py)。程序经 AXI 前门加载（`COCOTB_USE_FRONTDOOR=1`）：DPI 后门只能写 RTL 的 SRAM，写不到网表里的 SRAM 宏。日志中 “Backdoor loading” 出现 0 次 |
| 复用的已有入口 | `vme_test:vme_matmul_test`、`vme_test:vme_ft_overlap_test` 两个 ELF，`vme_test_bench.py`、`vme_ft_overlap_bench.py`（经 importlib 载入，不注册它们自己的测试）。[vme_test/BUILD](../coralnpu/tests/cocotb/vme_test/BUILD) 只加了这 5 个对象对 `//tests/cocotb/fi` 的可见性 |

**命令**（内仓根目录）
```bash
bazel test --config=vcs --test_timeout=36000 --nocache_test_results \
  //tests/cocotb/fi:vme_gls_base_vcs //tests/cocotb/fi:vme_gls_ftprod_vcs \
  //tests/cocotb/fi:vme_gls_ftprod_rspar_vcs
```
`4a6afe5b` 上的结果：`Executed 3 out of 3 tests: 3 tests pass.`，墙钟 base 41.0 s、ftprod 51.4 s、rspar 35.3 s。三份日志中 SRAM 模型和单元模型都没有 Error 行，只有一条与网表无关的 cocotb DeprecationWarning（`task.kill()`）。

#### 1. 两份网表的无故障运行

| 项 | base | ftprod |
|---|---|---|
| 复位后状态字 `+0x8` | `0x0`，ft_cause=00 | `0x0`，ft_cause=00 |
| 上游 `core_mini_axi_basic_write_read_memory` 前三项 | 通过 | 通过 |
| ITCM 8 KB / DTCM 32 KB 写满随机数据后读回（覆盖 5 个宏的每一行） | 0 / 0 字节不符 | 0 / 0 字节不符 |
| 10 处 3 字节 strobe 写（每个 8 KB 段的首行和末行，偏移 +5） | 邻近字节不变 | 邻近字节不变 |
| `vme_matmul_int8_test`（官方用例原样调用，6 个用例），每个用例都把 `mm_out` 经 AXI 读回，与同一个 numpy 参考 `_int_matmul_ref` 比较 | 6/6 全等 | 6/6 全等 |
| 每个用例停机后、下一次核复位前读 `+0x8` | 6 次都是 `0x1`：halted=1、fault=0、ft_cause=00 | 同左 |
| 停机周期（6 个用例） | 415/515/514/513/529/529 | 421/521/520/516/534/535 |

没有出现 X、超时或结果不符。ftprod 每个用例比 base 多 3～6 个周期，来自 VME 时间冗余带来的退休延迟。

#### 2. 生产 FT 网表上的 RS `rob_tag` 定向注错（`gls_rspar_rob_tag_flip_test`）

**负载**：`vme_ft_overlap_test` 的 `ov_pair_diff`（`vtmmu mt0`；`vtmmu mt4`），16×16、tk=4、seed 98，与 RTL 用例 `vme_ft_inj_rs_tag_par` 相同。

**做法**：同一个测试里先做一次无故障运行，再做一次注错运行。两次都按“推入序号”（程序进入 RS 的顺序）跟踪表项，每拍在下降沿后的 ReadOnly 阶段采样 RS 端口和读写指针、`off`、`entry_count` 触发器，以及 `zvt_ft` 和 `u_ft_cause` 的端口。

**目标**：第 2 条 matmul（insn1）的 lane 0 表项，由无故障运行中第 2 个 PE 发射事件确定：推入序号 132，RS 表项 0，`rob_tag`=5。

**实例与位**：`core/rvvCore/rvvCoreWrapper/core/backend/u_zvt_rs/mem_reg_0__rob_tag__0_`，单元为 `DFCNQD1BWP6T16P96CPD`。它就是负载 `ZVT_RS_t.rob_tag[0]`（负载 bit 336，奇偶组 10），在 ftprod FI 候选表中列为 `sequential`，48 个 rob_tag 触发器（12 表项 × 4 位）都在表中。

**注入方式**：在该单元 UDP `tsmc_dff` 的输出 `Q_buf` 上做一次 VPI 立即写（`Immediate`），把 1 改成 0。`Q_buf` 就是触发器的存储状态，`Q = buf(Q_buf)`。注入不用 force/release，也不碰 Q 端口。翻转后的状态由该触发器自身的保持通路（D = 经多路器回送的 Q）在之后每个时钟沿重新锁存，下面第 ② 项的逐拍记录可以证明这一点。

**时间**：

| 事件 | 无故障运行 | 注错运行 |
|---|---|---|
| 目标表项被推入（采样 415，在其后的上升沿写入） | 采样 415（本次运行的 1748.125 ns） | 采样 415（4176.875 ns），推入序列前 133 项与无故障运行逐项一致 |
| 注入 | — | **4178.125 ns**（采样 416 的下降沿）。这是写入沿（4177.5 ns）之后的第一个下降沿；注入前 Q_buf=Q=D=1、CDN=1，表项尚未发射 |
| 目标表项进入发射视图（off=4，lane 0） | 采样 424 | 采样 424 |
| 目标表项发射（iss） | 采样 431 → 其后的上升沿；换算到注错运行的时间轴为 4197.5 ns，比注入点晚约 19 ns；推入到发射共 16 拍 | 不发生 |

**验收证据**

① **无故障运行可以正常发射并完成**：
- 两条 matmul 依次发射（iss：序号 128 在采样 423，序号 132 在采样 431）；
- `zvt_ft` 各有 2 次 g0p0、2 次 `ft_pass`，RS 分两次释放 [128..131] 和 [132..135]；
- 核在 749 拍停机，`+0x8`=`0x1`（ft_cause=00）；
- `ov_out[0]`（mt0）和 `ov_out[1]`（mt4）与 numpy 参考比较均为 0 个元素不符；
- 目标表项在视图中的 8 个采样里，读出的 `rob_tag[0]`=1，`issue_go`=1，没有一次被拦。

② **存储位确实被改变，奇偶检查读到的是改变后的值**：
- 注入后，从采样 416 到 741 的全部 326 个采样中，`Q_buf`=`Q`=`D`=0、CDN=1。也就是说，触发器在 325 个时钟沿上都由自己的 D 端重新锁存了翻转值，其间没有任何 force；表项也没有再被写入。
- 目标表项在视图中的 318 个采样里，RS 输出 `issue_data` lane 0 的 `rob_tag[0]` 读出值都是 0。这个视图读数正是 RS 内奇偶校验的输入（`par_syn = gen_par(issue_data) ^ par_mem`）。
- 网表中 `par_err`、`par_blk` 端口在模块外无负载，DC 没有保留它们的驱动（仿真读到 Z）。奇偶结果离开 RS 只有 `issue_go`（= `issue_vld & ~par_blk`）和 `par_trap` 两条路，因此用这两个信号作判据：这 318 个采样中 `issue_vld[0]`=1，`issue_go[0]`=0。

③ **受影响的表项被阻止发射，其他合法操作照常进行**：
- 注错运行中，序号 132 及其后任何序号都没有出现 iss 或 misc_pop。`zvt_ft` 全程只有 1 次 g0p0 和 1 次 `ft_pass`（无故障运行为各 2 次）。
- 较老的 insn0（序号 128，mt0）在注入之后照常运行：采样 423 发射，采样 432 `ft_pass`，RS 释放 [128..131]。
- 所有被拦的采样中，lane 0 都是序号 132，没有任何其他表项被拦。

④ **主机经 AXI 读到 `ft_cause=11`，记为 DETECTED**：
- insn1 较新时（off=4）只被拦、不上报，共 9 拍（采样 424～432）。
- insn0 释放后，off=0、lane 0 为序号 132，`par_trap`=1（采样 433 起）。
- 采样 434：`zvt_ft.ft_err_o`=1、`ft_err_rspar_o`=1，`u_ft_cause` 的 `vme_err_i`=`vme_rspar_i`=1。
- 采样 435 起 `ft_cause_o`=`11`。
- 主机在 `execute_from` 之后每 10 拍经 AXI 读一次 `+0x8`，首次读到非零值为 `0x0000000c`（halted=0、fault=0、ft_cause=11），时间 4208.750 ns，判 DETECTED；300 拍后再读仍是 `0xc`。
- 没有等待 halted、handler 或任何 trace。内部信号只用于解释机制。

原始数据：`testlogs/vme_gls_ftprod_rspar_vcs/test.log`，`test.outputs/rs_events_{ref,inj}.log`（逐拍活动）和 `rs_target_track.log`（目标触发器及视图的逐拍记录）。

**调试过程**（日志在 `debug/`，问题都在 bench 侧，网表和 RTL 均未改动）
- 第 1 次运行：监视器读了 `zvt_ft.iss_tag_i/iss_tile_i`，得到 X。这两个端口和 `pass_tile_o` 在 RTL 中只供仿真 trace 使用，网表里它们接的是 DC 生成的悬空网。改为只统计 `iss_g0_i`/`ft_pass_o` 的次数，指令身份由 RS 视图的推入序号和读出的 rob_tag 确定。
- 第 2 次运行：注入、阻断和 `ft_cause=11` 都已成立，但判据用了 `par_err`，而它在网表中是 Z（无负载、未驱动）。改用 `issue_vld/issue_go/par_trap`。`issue_vld[3:1]` 同样无负载、未被驱动，只有 lane 0 被使用。

**对 M4 的提示**：上述 `par_err`、`par_blk`、`issue_vld[3:1]`、`iss_tag_i` 等端口在网表中没有驱动单元或负载。按单元抽样的故障列表不会选到它们，但分类器和监视器不能依赖这些端口。

#### 3. M3 各项结论

| 要核查的项 / 通过条件 | 结论 |
|---|---|
| 1 GHz 下 WNS ≥ 0 | 满足：两套 WNS/TNS 均为 0/0。条件是 ffgnp0p88v0c、理想时钟、零线载、无 IO 约束，并存在 22/17 条最大电容违例。只作参考，不代表全芯片签核（P3） |
| `ft_pass` 路径、RS 奇偶发射路径时序 | 受约束，且在 0 违例的组内，没有进入全设计最差 10 条路径。具体 slack 未报告，证据边界见 M2 实施记录（续） |
| `rob_tag` 属于负载、由负载奇偶覆盖 | 成立：网表中只有 `mem_reg_<j>__rob_tag__<b>_` 这一份存储，没有独立的 tag 副本；翻转它被负载奇偶检出 |
| 网表仿真轻量套件在生产 FT 网表上通过 | 通过（第 1 节） |
| 负载 tag 位翻转：不发射、不提交，主机读到 11 | 通过（第 2 节）：没有 iss，没有 `ft_pass`（不提交），RS 不释放，主机读到 `11`。“不退休”没有单独监视 ROB 退休口；核未停机、目标指令也没有提交，与不退休一致 |

**M3 是否冻结**：建议冻结 `b2f62229` 的两份网表，作为 M4/M5 的注错对象。门级 RS 奇偶检测在网表上成立，未发现需要修改生产 RTL、替换网表或重新综合的问题。时序项按 P3 只作参考；如需 `ft_pass` 和 RS 奇偶路径的具体裕量，可以在不重综合的前提下读取 ddc 补报告。待用户签收。

---

## M4 · 注错框架试点（VME INT8 matmul）

**要回答的问题：** VCS force/release 门级注错流程能否跑通？每个故障的仿真吞吐量是多少？

### 框架方案

放进内仓 Bazel，全部新文件（建议 `coralnpu/tests/cocotb/fi/`）。实施前先核对实际存在的 Bazel 入口（`vcs_netlist` 模拟器、`rvv_core_mini_axi_netlist_static_test_suite`、`coralnpu_v2_binary`、`coralflow_test` 等），把 `VmeCoreMiniAxi` 顶层和 VME 算子接到现有 VCS 门级后端。仿真器沿用 VCS 主线。

**新增文件（实施时确认名称）：**
| 文件 | 作用 |
|---|---|
| `fi_inject.py` | cocotb 协程：SEU = 翻转触发器存储状态；SET = 在指定相位 force 组合单元输出、保持脉宽后 release |
| `fi_monitor.py` | 监视主机状态字（`halted`、`fault`、`ft_cause`）和超时，按 M5 的结果类别分类 |
| `fi_golden.py` | 无故障 golden 运行；按元素比对输出内存 |
| `fi_campaign.py` | 读故障列表 CSV → 顺序运行 → 写结果 CSV |
| `fault_sampler.py` | 解析网表和 Liberty 面积 → 按单元面积加权、按域分层抽样 → 输出故障列表 CSV |
| `BUILD` 条目 | 网表模型目标和 `fi_trial` 测试目标 |

**故障模型：**
- **SEU**：改变触发器的存储状态（之后由电路自然演化），不是 force 一拍输出。
- **SET**：在指定相位和脉宽 force 组合单元输出值，到时 release。**不能用"force 一整拍"**：整拍必然覆盖采样沿，无法体现脉冲被屏蔽的情况。故障列表分别指定起始相位（相对时钟沿的偏移）和脉宽；零延迟网表下测的是逻辑传播与采样的关系。
- Z01X 已实测确认 SET 释放语义不符合该模型（脉冲结束后值不恢复），06 不再投入第二套流程。

**入口验证（试点前必须完成，均为定向对照）：**
1. 无故障 golden：现成 VME INT8 matmul（`vme_matmul_test`）在两套网表上与 RTL golden 一致；
2. SEU 确实改变了存储状态：注入后下一拍读该触发器 Q 为反值，之后不再被 force 保持；
3. SET 的释放生效：release 后该节点值回到电路驱动值；
4. 相位/脉宽生效：同一节点的脉冲覆盖采样沿 → 下游寄存器采到坏值；落在两采样沿之间 → 下游寄存器不变；
5. 测每故障耗时（编译一次，按故障运行的墙钟时间）。

**试点负载：** 官方 `vme_matmul_test`（INT8）；ELF 已在 `tests/cocotb/vme_test/` 中。

**交付物：**
- 可运行的 `fi_trial` Bazel 目标（单次故障 + 结果分类）；
- 分类器定向用例：每个结果类别各构造一个确定会落入该类别的故障（或模拟条件），验证分类器；
- 小规模随机试点结果 CSV（含 SEU 和 SET）；随机试点不要求凑齐各结果类别；
- 每故障平均仿真时间，用于 M5 样本量决策。

**通过条件：**
- 入口验证 1～5 全部完成；
- 分类器定向用例全部分到预期类别；
- 结果 CSV 含故障 ID、域、单元、故障类型、时间、相位/脉宽、分类及原始依据（ft_cause、fault、超时、输出比对）；
- 框架只新增文件和目标，全量 RTL 回归（Verilator + VCS）在同一代码下通过。

### M4 实施记录（2026-12-01）

**结论：M4 的框架和试点已完成，待签收。** 入口验证 1～5、8 个分类器定向用例、分类器单元测试都通过。base 和 ftprod 两套网表上的固定种子随机试点（共 90 个故障，SEU 和 SET 都有）已跑完，串行与 8 路并行两次运行逐故障结果一致。全量 RTL 回归通过（第 6 节）。生产 RTL、冻结网表和综合都没有改动，也没有另起 Z01X 流程。

| 项 | 值 |
|---|---|
| 内仓提交 | `cc4a6790`（基于 `4a6afe5b`，只在 `tests/cocotb/fi/` 下新增文件、扩充 BUILD） |
| 网表 | `b2f62229` 冻结网表，SHA-256 由 genrule 校验（base `ea2fc817…`、ftprod `e63c7942…`） |
| 证据 | `test-data/06-m4-fi-cc4a6790/`（不入库，见 `INDEX.txt`） |

#### 1. 框架

| 文件 | 作用 |
|---|---|
| `fault_sampler.py` | 解析网表和标准单元 Liberty（`tcbn12ffcllbwp6t16p96cpdffgnp0p88v0c.lib`，与综合用的 .db 同角），把每个标准单元按实例路径划入一个 06 域，在“域 × 类别”分层内按 Liberty 面积加权抽样（有放回）：触发器 → SEU，组合单元 → SET（在该单元的输出管脚里均匀选一个）。故障时间在无故障窗口内均匀抽取；SET 另抽起始偏移和脉宽，起点和终点都不落在时钟沿上 |
| `fi_lib.py` | 单个故障 trial：注入器、主机状态轮询、FT 纠正事件监视、输出比对 |
| `fi_classify.py` | 7 类结果的纯函数分类器（输入原始记录，不依赖仿真器） |
| `fi_trial.py` | cocotb 测试：`fi_golden_test`、`fi_trial_test`（故障来自 `$FI_FAULT`，或定向用例 `+FI_CASE`）、`fi_seu_entry_test`、`fi_set_pair_test` |
| `fi_campaign.py` | 读故障列表，每个故障起一个独立仿真进程，写结果 CSV |
| `fi_classify_test.py` | 分类器单元测试（构造的原始记录，9 组） |
| BUILD | `fi_golden_<cfg>_vcs`、`fi_trial_<cfg>_vcs`、`fi_entry_<cfg>_vcs`、8 个 `fi_case_<name>_vcs`、`fi_classify_test`、`fault_sampler`、`fi_pilot_faults_<cfg>`（genrule） |

**复用的已有设施**：M3 的两个 VCS 门级模型（`vme_gls_{base,ftprod}_model`，同一编译命令）、网表 SHA-256 校验 genrule、coralflow fixture 和 AXI 前门加载、主机状态字 `+0x8`。M3 的三个目标（`vme_gls_*`）保留未改，本轮在 `cc4a6790` 上重跑通过。

**模型编译一次，故障之间不共享仿真状态**：每份网表的 simv 由 Bazel 编译一次并缓存。`fi_campaign.py` 为每个故障启动一个新的 simv 进程（使用 Bazel 生成的 runner，在私有的 runfiles 镜像目录中运行，并行进程互不共享 `sim_build`），所以每个样本都从同一个时间 0 初态开始（`+vcs+initreg+0`、复位、AXI 加载 ELF 和操作数）。为防止误用旧产物，driver 启动时检查 runner 的 runfiles 中三个 trial 模块与源码一致，再跑一次无故障 preflight；只有停机周期数、输出、状态字都与故障列表的窗口一致才继续。

**试点负载**：官方 `vme_matmul_int8_test` 的第一个用例（`vtmmu_mt0`，16×16，tk=3，vtzero 初始化，操作数取自官方用例的 rng 种子 42）。做法是原样调用官方测试函数，只替换 `run_to_halt`，在第一个用例比对完成后停止。窗口为从 `execute_from` 返回后的第一个上升沿（第 0 拍）到 `io_halted` 出现：base 414 拍，ftprod 420 拍（由 `fi_golden_test` 实测）。超时预算取 3 × 无故障周期（base 1242 拍，ftprod 1260 拍）。

**原始判据**（每个故障都写入 `raw/<id>.json` 和 `results.csv`）

| 判据 | 来源 |
|---|---|
| 检测 | 主机每 20 拍经 AXI 读一次 `+0x8`，运行结束后再读一次。任何一次读到 `fault=1` 或 `ft_cause≠0` 即满足检测，与是否 halted 无关。保留首次读到的周期和原值 |
| 超时 | 预算内未出现 `io_halted` |
| 输出 | 运行结束后经 AXI 读回 `mm_out`，与官方 numpy 参考逐元素比较。核卡死、读不回时记为不可读 |
| 纠正事件（仅 ftprod） | VME：`zvt_ft.rollback_o` 脉冲，且前一拍 `state==FT_DRAIN`，即检查失败、还有重试次数、发生了回滚。RVV：`rvv_backend_ft` 中某表项 `retry` 加 1，同时 `pend` 变为 2，即失配后重放两份。`zvt_ft.ft_mismatch_o` 在网表中没有负载（DC 未保留驱动），所以不使用 |
| 注入生效 | SEU：注入后 `Q_buf` 和输出管脚都变成翻转值。SET：force 期间节点为反值（起点读一次，release 前再读一次） |

**分类顺序**（`fi_classify.py`）：仿真未完成 → `sim_fail`；注入未生效 → `inject_fail`（不算屏蔽）；主机检测 → `detected`，若同时超时，另置 `detected_and_timeout`；否则超时 → `timeout`；停机但输出读不回 → `timeout`；输出不符 → `sdc`；输出相符且观测到纠正事件 → `corrected`；否则 → `masked`。纠正事件不能掩盖错误输出（有纠正事件但输出不符仍记 `sdc`）。

#### 2. 入口验证

**仿真时钟实测**（`fi_golden_test` 测量相邻上升沿）：周期 **1250 ps**（800 MHz），所有沿间隔偏差 0 ps。仿真精度 **1 ps**（`timescale 1ns/1ps`，cocotb `get_precision()` = −12）。时钟来自 coralflow fixture 的 `clock_ns=1.25`，不是综合约束的 1 GHz。下面的相位和脉宽都以 1250 ps 为准，时钟沿位于 t₀ + k·625 ps。

| # | 内容 | base | ftprod |
|---|---|---|---|
| 1 | 无故障 golden：输出与 numpy 参考相等，状态字 `0x1`，无检测、无纠正事件 | 414 拍，0 个元素不符 | 420 拍，0 个元素不符 |
| 2 | SEU（`fi_seu_entry_test`） | 通过 | 通过 |
| 3、4 | SET release 及相位/脉宽成对对照（`fi_set_pair_test`） | 通过 | 通过 |
| 5 | 每故障耗时 | 见第 5 节 | 同左 |

**SEU 的实现与证据**

- **实现**：触发器存储状态是单元内顺序 UDP `tsmc_dff` 的状态，输出为 `Q_buf`，`Q = buf/not(Q_buf)`。注入时，在单元**私有**的异步清零或置位网络上 force 0 并保持 1 ps，然后 release：清零用 `CDN_i`（带 CDN 管脚的单元）或内部上拉 `CDN`，置位用 `SDN_i` 或内部上拉 `SDN`。release 时出现的上升沿被 UDP 忽略，所以 UDP 状态保持翻转值，事后也没有任何信号处于 force 状态。不使用单元的 CDN 端口，因为它与其他触发器共用复位网络。注入时刻为第 c 拍上升沿后的下降沿（偏移 625 ps）。
- **每个 SEU 都检查自然演化**：之后 4 拍，若该触发器自己的 CP 出现上升沿（CP 可能是门控时钟），`Q_buf` 必须等于沿前的 D；若没有上升沿，`Q_buf` 必须保持。
- **发现并修正 `Q_buf` 网络写入的问题**：最初按 M3 的做法，用 VPI 立即写 `Q_buf`。该写入只改网络，不改 UDP 内部状态。之后如果 UDP 算出的下一状态等于它旧的内部状态，就不会产生输出变化事件，写入值会一直留在网络上，甚至跨过加载沿。在早期试点（`explore/pilot_qbuf_deposit_aeafb4b1/`）中，`base-s604-0002`（PE 握手 `valid_reg`，DFCNQD4）就出现了这种情况：CP 连续 4 次上升，D=0，`Q_buf` 一直停在 1。注入方法据此改为上面的 UDP 状态翻转，并在入口用例里加了负对照。M3 rob_tag 用例的结论不受影响：该 RS 表项处于保持通路（D=Q），注入后的第一个沿 UDP 就锁存了翻转后的值，此后的存储状态确实是翻转值（M3 记录了 325 拍 `Q_buf=Q=D=0`）。

| 部分 | 内容（base / ftprod） | 结果 |
|---|---|---|
| ① 保持中翻转 | PE 加法器输出寄存器 `…/adderRow_0__adderCol_0__…/output_reg/q_reg_result__0_`。第 103 / 105 拍下降沿翻转（经 `SDN`）。翻转前 40 个探针与无故障运行逐拍相同 | `Q_buf` 和 `Q` 0→1。之后 102 / 100 个沿上 e=0、D=Q=1，由保持通路重新锁存。第 205 拍 e=1 加载新 d=0，第 206 拍 Q=0，与无故障运行相同。运行结果 masked |
| ② 下一个沿必须撤销 | 同一寄存器，第 205 拍（e=1，d 等于当前值 0）下降沿翻转 | UDP 状态方法：第 206 个沿 CP 上升、D=0，`Q_buf` 1→0，回到无故障轨迹，结果 masked。**负对照**（只写 `Q_buf` 网络）：同一个沿后 `Q_buf` 仍为 1，被判为 SDC |

**SET 的实现与证据**

- **实现**：在第 c 拍上升沿后 offset ps 处，对单元输出管脚施加 `Force(反值)`；width ps 后 `Release`。每次都记录：force 起点的节点值，以及按 Liberty `function` 用当时输入算出的驱动值（两者应相等）；force 期间的值（起点和 release 前各读一次）；release 后的节点值，以及按当时输入重新计算的驱动值（两者应相等）；脉冲区间内实际经过的时钟沿数。
- **节点**：PE 加法器输出寄存器第 1 位的 D 输入，即 AO22D1 的 Z（base `U38`，ftprod `U33`），`Z = (A1 A2) + (B1 B2)`，其中 A1 = e、A2 = d、B1 = ~e、B2 = q。下游寄存器 `q_reg_result__1_` 的 D 就是这个 Z。
- **周期**：第 205 拍。无故障运行中该位在第 206 个沿由 0 变为 1。两套网表都选到同一拍。
- **成对对照**：同一节点、同一拍、同一脉宽 500 ps，只改偏移。每次注入运行前，40 个探针都与无故障运行逐拍比对到注入拍。

| 变体 | 脉冲（相对第 205 拍上升沿） | 跨过的沿 | 下游寄存器第 206 拍 | 其他 | 结果 base / ftprod |
|---|---|---|---|---|---|
| 两沿之间 | [+700, +1200] ps：下降沿（+625）之后开始，下一上升沿（+1250）之前结束 | 0 | Q=1，与无故障运行相同 | 全部 40 个探针在全部 414 / 420 拍与无故障运行相同 | masked / masked |
| 覆盖采样沿 | [+1000, +1500] ps，覆盖 +1250 的上升沿 | 1 | Q=0（采到被 force 的值），沿后 D=0 | — | **sdc** / **corrected**（ftprod 在第 217 拍出现 VME 回滚，第 439 拍停机，比无故障多 19 拍，输出正确） |
| 两种变体的 release | — | — | — | release 前节点仍是被 force 的 0，release 后回到 1，等于 AO22(当时输入)=1 | — |

结论：在现有 VCS 流程中，force/release 是立即生效的；release 后节点回到电路驱动值；脉冲是否覆盖采样沿决定下游是否采到错误值。对于只经 D 端被触发器采样的节点，零延迟下 SET 的效果只取决于 [起点, 终点] 是否包含采样沿。驱动异步复位/置位端、门控时钟使能或 SRAM 管脚的节点不受这条规则约束，由仿真按电路行为决定。这也是随机抽样对相位均匀取值、而不是只取覆盖沿的原因。

#### 3. 分类器定向用例

每个用例是一个独立的 Bazel 目标、一个独立的仿真进程，只有分到预期类别才通过。

| 目标 `fi_case_…` | 网表 | 故障 | 真实/模拟 | 预期 | 实测 |
|---|---|---|---|---|---|
| `inject_fail_noop` | base | SEU，不做任何写入 | 模拟 | inject_fail | inject_fail |
| `masked_seu_hold` | base | 入口 SEU ①（保持中翻转，之后被加载覆盖） | 真实 | masked | masked |
| `masked_set_between` | base | 入口 SET（两沿之间） | 真实 | masked | masked |
| `sdc_set_cover` | base | 入口 SET（覆盖采样沿） | 真实 | sdc | sdc |
| `corrected_set_cover` | ftprod | 同一 SET（`U33`），VME 回滚后重试通过 | 真实 | corrected | corrected（VME 事件在第 217 拍） |
| `detected_rs_tag` | ftprod | `u_zvt_rs/mem_reg_0__rob_tag__0_` 在第 310 拍翻转（RS 表项等待发射，M3 机制） | 真实 | detected，且 detected_and_timeout=1 | 主机在第 323 拍首次读到 `0xc`（ft_cause=11）；核在 1260 拍预算内未停机 |
| `timeout_budget` | base | `masked_seu_hold`，预算改为 200 拍（小于 414） | 模拟 | timeout | timeout |
| `sim_fail_no_instance` | base | SEU 指向不存在的实例 | 模拟 | sim_fail | sim_fail（注入器报 AttributeError） |

此外，`fi_classify_test` 用构造的原始记录覆盖全部分支和组合：纠正必须有事件；纠正事件不掩盖错误输出；检测优先于错误输出且不依赖 halted；检测与超时分别保留；注入未生效优先于一切结果；停机但输出读不回记为 timeout；既未停机也未超时记为 sim_fail。

“detected”用例的选取：在 ftprod 上对 RS 表项 0～3 的 `rob_tag[0]` 做了 52 个时刻扫描（`explore/rs_rob_tag_scan_ftprod/`，提交前的代码，当时注入方法还是写 `Q_buf`），只有第 310 拍翻转表项 0 被检出，其余 51 个都是 masked（没有逐个分析原因）。在 `cc4a6790` 上用 UDP 状态方法复跑该用例，仍然 detected。

#### 4. 抽样规则、分域与随机试点

**故障全集**（`fault_sampler`，每份网表约 13 s）

- 标准单元按 Liberty 分类：含 `ff` 组的为时序单元，其余为组合单元。每类的单元数和面积与 DC 自己导出的 FI 候选表**完全相同**：base 时序 147 039 / 113 406.677 µm²，组合 2 280 662 / 472 891.871 µm²；ftprod 时序 167 890 / 127 639.941 µm²，组合 2 521 607 / 492 084.560 µm²（`lists/dc_crosscheck/`）。
- 排除：5 个 SRAM 宏（不是标准单元），2 个集成门控单元 `CKLNQD10`（合计 2.14 µm²，在 Liberty 中是 `clock_gating_integrated_cell`）。

**分域规则**：按实例路径前缀，两套网表使用同一张表，第一个匹配的规则生效。路径相对于 `core/rvvCore/rvvCoreWrapper/core/backend`（记作 `B`）。

| 域 | 路径规则 | base 面积 µm²（占比） | ftprod 面积 µm²（占比） |
|---|---|---|---|
| FT 自身 | `B/vme/u_zvt_ft`、`B/u_ft`、`…/core/u_ft_cause`、`B/u_zvt_rs/par_mem_reg*` | — | 34 038.0（5.49%） |
| VME PE | `B/vme/zvtPeArray` | 171 505.8（29.25%） | 171 542.6（27.68%） |
| VME 读网络 | `zvtMt` 本层组合逻辑中 `readData` 的扇入锥（反向追到 `mtReg` 输出和模块输入为止） | 60 290.6（10.28%） | 43 682.8（7.05%） |
| VME RS | `B/u_zvt_rs` 的其余部分 | 4 688.7（0.80%） | 9 101.2（1.47%） |
| VME MT 存储 | `B/vme/zvtMt/mtReg` | 34 684.3（5.92%） | 35 525.5（5.73%） |
| VME 写网络 | `zvtMt` 本层的其余单元 | 79 396.5（13.54%） | 86 498.9（13.96%） |
| RVV VEU | `B/u_alu`、`u_mulmac`、`u_div`、`u_pmtrdt`、`u_falu` | 61 830.7（10.55%） | 61 753.6（9.96%） |
| RVV VRF | `B/u_vrf` | 10 335.4（1.76%） | 10 303.5（1.66%） |
| 其他 | 其余全部：标量核、总线、TCM 控制、RVV 译码/分派/ROB/各 RS/LSU、VME 控制（`zvtCtrl`、VME LSU RS、`rtCmdRs`、`mtInfoRs`、`vme` 本层） | 163 566.4（27.90%） | 167 278.3（26.99%） |

`zvtMt` 读写网络的面积之和在 base 上是 139 687 µm²，与 M2 记录的“本地组合 139687”一致。ftprod 中 FT 自身域的 34 038 µm² 等于 `u_zvt_ft` + `u_ft` + `u_ft_cause` 的 33 926 µm²，再加 144 个 `par_mem` 触发器。

**抽样规则**：每个“域 × 模型”分层（SEU 取时序单元，SET 取组合单元）内，按单元面积加权、有放回地抽样。时间 u ~ U[0,1)，周期 = ⌊u × 窗口⌋。SET 的偏移从 [1, 1249] ps 均匀取整，脉宽从 [100, 500] ps 均匀取整，起点和终点若恰好是 625 ps 的整数倍则重抽。

**试点参数**：种子 604，每个分层 3 个。base 有 14 个分层，共 42 个故障；ftprod 有 16 个分层，共 48 个故障。故障列表由 Bazel genrule 生成（`//tests/cocotb/fi:fi_pilot_faults_{base,ftprod}`），可以复现。

**结果**（`pilot/summary.txt`，`pilot/{serial,par8}_{base,ftprod}/results.csv`）

| | base（42） | ftprod（48） |
|---|---|---|
| inject_fail / masked / corrected / detected / sdc / timeout / sim_fail | 0 / 42 / 0 / 0 / 0 / 0 / 0 | 0 / 47 / 0 / 0 / **1** / 0 / 0 |
| detected_and_timeout | 0 | 0 |
| 注入生效 | SEU 18/18，SET 24/24 | SEU 21/21，SET 27/27 |
| SEU 自然演化检查（D/CP 行为） | 18/18 | 21/21 |
| SET：起点节点 = Liberty 函数值 / release 后 = 函数值 | 24/24 / 24/24 | 27/27 / 27/27 |
| SET 脉冲跨过的上升沿数（0 / 1） | 17 / 7 | 14 / 13 |
| 停机周期 | 42 个全部为 413（= 无故障） | 48 个全部为 419（= 无故障） |
| 串行与 8 路并行是否逐故障相同（比较 12 个字段：类别、两个检测量、注入值、停机周期、输出不符数、纠正事件等） | 0 处不同 | 0 处不同 |

每个“域 × 模型”分层抽 3 个，覆盖 base 的 14 个分层和 ftprod 的 16 个分层（含 FT 自身）。唯一的 SDC 是 `ftprod-s604-0021`：SEU 位于 VME MT 存储 `zvtMt/mtReg/mt_addr_1__subtile_addr_0__byte_addr_12__mtRetByte/q_reg_6_`，第 157 拍经 `SDN` 由 0 翻成 1。之后运行正常停机，状态字 `0x1`，没有检测，也没有纠正事件；`mm_out[1][3]` 由 33594 变为 33658，差 64 = 2⁶，与翻转的 bit 6 一致。MT 存储是 06 中列为“未保护（延后）”的域，因此这是预期行为，不是框架问题。其余 89 个都是 masked。样本太少，不能据此估计各域的比例：试点的目的是打通流程和测吞吐，不要求凑齐各类别（P2）。7 类结果全部由第 3 节的定向用例覆盖。

每行都保留：网表标识（含 SHA-256）、种子、域/子域、实例和引脚、Liberty 函数、u 和注入周期、注入时刻（ns）、SET 偏移/脉宽/实际脉冲区间/跨过的沿数、注入方法、注入前后的值、自然演化或 release 检查的结果、分类及全部原始判据（首次检测周期和原值、最终状态字、halted/超时、停机周期、输出不符个数及前 4 个不符元素、纠正事件周期）、仿真时钟和精度、进程墙钟、日志路径。

#### 5. 吞吐：首次编译与每故障耗时

**首次编译（每份网表一次）**：用 Bazel `VcsCompile` 的同一条 vcs 命令，在临时目录中两份并行重测（`compile/`）。模型的输入只有冻结网表和单元库，与 fi 代码无关，所以试点和回归直接命中 M3 时 Bazel 缓存的模型，没有重新编译。重测结果：base **7 min 00 s**（峰值 RSS 3.8 GB），ftprod **7 min 30 s**（4.1 GB），都无 Error。M3 时 Bazel 首次构建两模型用时 7 min 41 s。模型产物 simv.daidir 每份 1.7～1.8 GB。之后所有故障都直接复用 Bazel 缓存的这两个模型。

**复用模型后的每故障墙钟**（cc4a6790，preflight 不计入）

| | base 串行（jobs=1） | ftprod 串行 | base 8 路 | ftprod 8 路 |
|---|---|---|---|---|
| 样本数 | 42 | 48 | 42 | 48 |
| 每故障进程墙钟 均值（中位 / 最小 / 最大） | **13.12 s**（12.92 / 12.68 / 15.95） | **14.30 s**（14.23 / 13.53 / 16.68） | 52.11 s（单个进程，含排队等待） | 60.52 s |
| 其中仿真内 trial（加载 ELF、操作数、运行、读回） | 3.01 s | 3.59 s | 3.86 s | 4.45 s |
| 批次墙钟 | 555.9 s | 692.6 s | 305.6 s | 395.8 s |
| **吞吐** | **272 个/h** | **249 个/h** | **495 个/h** | **437 个/h** |
| 平均每故障占用（批次墙钟 / 样本数） | 13.2 s | 14.4 s | 7.3 s | 8.2 s |

- 串行时，每故障约 13～14 s，其中约 10 s 是 trial 之外的固定开销：复制 1.7 GB 的 simv.daidir（cocotb wrapper 每次都复制，放在 tmpfs `/dev/shm` 上；放磁盘时 8 路下单个进程 50～78 s，见 `explore/scal_*`）、simv 启动、cocotb 初始化和复位。trial 本身（AXI 加载 ELF 和操作数、运行、读回）只有 3～3.6 s。
- **8 路并行只有约 1.8 倍，不是 8 倍**。实测原因在 simv 启动阶段：多个 simv 同时启动时会依次排队，每个约 5 s。处于这一阶段的进程 RSS 约 190 MB，wchan 为 `poll_schedule_timeout`/`hrtimer_nanosleep`，每个都连着许可证服务器（本机 :33841），也连着外部地址 198.182.50.26:80。用一个只有 `$finish` 的最小 simv 复现：单独运行约 3 s（第一次运行用了 32 s）；20 个同时启动，完成时刻在 3～62 s 之间，大致每 5 s 放行一个（`explore/vcs_startup/`）。去掉 `+vcs+lic+wait` 后现象相同。同时段 lmstat 显示 VCSRuntime 99 个、在用 0，所以不是席位数不够。**根因未确认**（许可证检出速率，或 VCS 启动时的外联），本轮没有改动任何许可证或环境设置。
- **超时运行的成本**：试点中没有超时样本。定向用例 `detected_rs_tag` 跑满 1260 拍预算，trial 用时 3.29 s，与 414 拍正常运行的 3.08 s 接近，因为 RS 被阻塞后电路几乎没有翻转。若出现活跃的活锁，最坏约为 3 倍仿真时间，即每故障约 +6～7 s。

**据此可选的 M5 规模**：按试点的分层方式（base 14 层、ftprod 16 层，每层样本数相同）和实测 8 路吞吐（base 495 个/h、ftprod 437 个/h）估算。不计超时运行的额外开销，不计并行启动问题修复后可能的提速。

| 每层样本 | 总故障数 | 8 路墙钟 | 串行墙钟 | 某层 0 例时的 95% 上界 | p=0.5 时 95% 半宽 |
|---|---|---|---|---|---|
| 50 | 1 500 | 3.2 h | 5.8 h | 7.1% | ±13.9% |
| 100 | 3 000 | 6.5 h | 11.6 h | 3.6% | ±9.8% |
| 200 | 6 000 | 13.0 h | 23.1 h | 1.8% | ±6.9% |
| 385 | 11 550 | 25.0 h | 44.6 h | 1.0% | ±5.0% |
| 1 000 | 30 000 | 64.9 h | 115.7 h | 0.4% | ±3.1% |

上界用 Clopper-Pearson 双侧 95%。如果 M5 改用更长的 GEMM 负载，每故障的仿真部分（目前 3～3.6 s）会按窗口长度增加，固定开销约 10 s 不变。

#### 6. 回归

在 `cc4a6790`（工作树干净，`logs/regress_head.txt`）上，按 06 的通过条件运行，Verilator 和 VCS 分开跑（`--config=vcs` 只运行带 vcs 标签的目标），全部使用 `--nocache_test_results`：

| 回归 | 内容 | 结果 |
|---|---|---|
| Verilator 全量 | M1R-2 的 77 个目标（`test-data/06-m1r2/targets_verilator.txt`），加新增的 `fi_classify_test`，共 78 个（`logs/targets_verilator.txt`） | `Executed 78 out of 78 tests: 78 tests pass.`，无缓存，墙钟 13 min 06 s |
| VCS | `vme_test_vcs`、`vme_test_ft_prod_vcs` | `Executed 2 out of 2 tests: 2 tests pass.`，每个 4 个 shard 依次通过 6/5/5/5 个用例，共 21/21；墙钟 3 min 55 s |
| VCS 门级（本轮新增和 M3 保留） | 2 个 `fi_golden`、2 个 `fi_entry`、8 个 `fi_case`、3 个 `vme_gls`（`logs/targets_fi_vcs.txt`） | `Executed 15 out of 15 tests: 15 tests pass.` |

自 M1R-2 的全量回归（`c1f66512`）以来，`git diff c1f66512 cc4a6790 -- hdl/` 为空。变化只有：`tests/cocotb/fi/` 下的新文件，M3 时在 `vme_test/BUILD` 加的可见性，以及综合目录改名。日志在 `testlogs_verilator/`（78 个目标，含各 shard，共 198 个 test.log，回归结束后立即收集）、`testlogs_vcs/` 和 `testlogs/`。

#### 7. 复现命令（内仓根目录）

```bash
# 入口验证、定向用例、M3 目标（VCS）
bazel test --config=vcs --test_timeout=36000 --nocache_test_results \
  //tests/cocotb/fi:fi_golden_base_vcs //tests/cocotb/fi:fi_golden_ftprod_vcs \
  //tests/cocotb/fi:fi_entry_base_vcs //tests/cocotb/fi:fi_entry_ftprod_vcs \
  //tests/cocotb/fi:fi_case_{inject_fail_noop,masked_seu_hold,masked_set_between,sdc_set_cover}_vcs \
  //tests/cocotb/fi:fi_case_{corrected_set_cover,detected_rs_tag,timeout_budget,sim_fail_no_instance}_vcs \
  //tests/cocotb/fi:vme_gls_base_vcs //tests/cocotb/fi:vme_gls_ftprod_vcs //tests/cocotb/fi:vme_gls_ftprod_rspar_vcs
bazel test //tests/cocotb/fi:fi_classify_test
# 试点
bazel build //tests/cocotb/fi:fi_pilot_faults_base //tests/cocotb/fi:fi_pilot_faults_ftprod
bazel build --config=vcs //tests/cocotb/fi:fi_trial_base_vcs //tests/cocotb/fi:fi_trial_ftprod_vcs
for c in base ftprod; do
  python3 tests/cocotb/fi/fi_campaign.py \
    --runner bazel-bin/tests/cocotb/fi/fi_trial_${c}_vcs_cocotb_runner.sh \
    --faults bazel-bin/tests/cocotb/fi/fi_pilot_faults_${c}.csv \
    --out OUT/serial_${c} --jobs 1 --tmp /dev/shm/fi_work
done   # 8 路并行：--jobs 8，输出目录 par8_${c}
# 单个故障：--ids <fault_id>；或
# bazel test --config=vcs //tests/cocotb/fi:fi_trial_base_vcs --test_env=FI_FAULT='<故障列表中的一行，转成 JSON>'
```

#### 8. 通过项、未验证项和待决定事项

**通过项**（对照 M4 通过条件）

| 通过条件 | 结论 |
|---|---|
| 入口验证 1～5 全部完成 | 通过：第 2 节（`fi_golden_*`、`fi_entry_*`）和第 5 节 |
| 分类器定向用例全部分到预期类别 | 通过：8 个 `fi_case_*` 和 `fi_classify_test` |
| 结果 CSV 含故障 ID、域、单元、故障类型、时间、相位/脉宽、分类及原始依据 | 通过：`results.csv` 共 54 列，另有逐故障的原始 JSON 和仿真日志 |
| 框架只新增文件和目标；同一代码下全量 RTL 回归（Verilator + VCS）通过 | 通过：只改了 `tests/cocotb/fi/`；Verilator 78/78，VCS 2/2（各 21/21），见第 6 节 |
| 首次编译耗时与复用模型后的每故障耗时分开给出 | 第 5 节 |
| M3 验收目标保留 | `vme_gls_{base,ftprod,ftprod_rspar}_vcs` 未改，在 `cc4a6790` 上重跑通过 |

**对 M3 记录的一处补充（结论不变）**：M3 写的“`Q_buf` 就是触发器的存储状态”不够准确。`Q_buf` 是 UDP 的输出网络，VPI 写入它并不改变 UDP 的内部状态（见第 2 节负对照）。M3 用例的结论依然成立：那个 RS 表项处于保持通路（D=Q），写入后第一个时钟沿 UDP 就锁存了翻转值，此后 325 拍的存储状态确实是翻转值。M4 及以后都改用 UDP 状态翻转。

**未验证项**

1. RVV 纠正事件（`retry` 加 1 且 `pend`=2）的监视没有被真实故障触发过：试点负载是 VME 矩阵乘，RVV 执行单元基本空闲。VME 纠正事件已由 `corrected_set_cover` 实际触发：第 217 拍在 `state==FT_DRAIN` 之后出现 `rollback_o`，同时也说明 DC 没有改动 zvt_ft 的状态编码。
2. 主机读到 `fault=1` 的检测路径只在分类器单元测试中覆盖，没有真实故障触发；真实的检测都来自 `ft_cause`。
3. `inject_fail`、`timeout`、`sim_fail` 三类使用模拟条件（P2 允许）；真实的超时只以 `detected_and_timeout` 的形式出现过。
4. 并行启动排队的根因（第 5 节）；8 路以上的并发没有在真实模型上测试。
5. 本机没有 linter（yapf3、buildifier），`utils/run_linters.sh` 没有运行（与 M0～M3 相同）。

**需要在 M5 启动前由用户决定的事项**

1. 分域口径：VME 控制（`zvtCtrl`、VME LSU RS 等）和 RVV 控制（译码、分派、ROB、各 RS、LSU）都归入“其他”。`zvt_ft`（含 dupBuf 和比较逻辑）按“FT 专有逻辑单列”归入 FT 自身，而不是 VME PE。`u_zvt_rs` 中只有 `par_mem` 触发器归入 FT 自身，奇偶生成/校验的组合逻辑仍留在 VME RS（按路径无法分开，可改用锥分析）。
2. SET 参数：脉宽 [100, 500] ps 均匀、偏移在周期内均匀，是试点取值，物理依据待定。
3. M5 负载：试点只用官方 INT8 用例的第一个 case（414/420 拍窗口）。06 M5 的 GEMM 形状和 RVV 对照负载，需按吞吐另定。
4. 是否先排查并行启动的排队问题（直接决定 M5 的墙钟）。

---

## M5 · 正式注错实验

**要回答的问题：** FT 机制把哪些域的 SDC 率降低了多少？覆盖率是多少？

### 故障域划分（与 02 §5 一致）

| 域 | 包含内容 | 是否有 FT 保护 |
|---|---|---|
| VME PE | 乘加阵列、dupBuf、比较逻辑 | ✅ 时间冗余 |
| VME 读网络 | 时间冗余路径上的读网络 | ✅ 时间冗余 |
| VME RS | zvt_ft_rs 存储 | ✅ RS 奇偶 |
| VME MT 存储 | MT 寄存器（34k µm²，待综合实测） | ❌ 未保护（延后） |
| VME 写网络 | zvt_mt 写分发（70k µm² 估算，待综合实测） | ❌ 未保护（延后） |
| FT 自身 | zvt_ft、zvt_ft_rs 控制、rvv_backend_ft 控制（仅生产 FT 网表有） | ❌，单列 |
| RVV VEU | 向量执行单元 | ✅ DMR + 重放 |
| RVV VRF | 向量寄存器堆 | ❌（约 5% 覆盖） |
| 其他 | 标量核、LSU、取指 | ❌ |

两套网表按可比的功能域划分；每个单元只归一个域，各域不重复计数。FT 专有逻辑（基线网表中没有的单元）单列为「FT 自身」，不混入任何可比域。

**抽样方式：** 按单元面积加权，从组合单元（SET）和时序单元（SEU）中各域分层抽样；故障时间在负载窗口内均匀抽样。两套网表用相同的域定义、时间窗口和权重规则。样本量按 M4 实测吞吐确定，报告每域的分母（单元数、面积）、样本量和置信区间（不确定性）。

**故障窗口：** 负载执行阶段（ELF 加载完成后 → 核停止前）；时钟 1 GHz。

### 负载

RVV 和 VME 都是本课题用指令复制、失配检测与回滚/重放重点保护的对象，在论文中并列；实验对照是**同一负载在无 FT 的 base 网表和生产 FT 的 ftprod 网表上的表现**，不是 VME 与 RVV 之间的对照。两种负载分别称「VME GEMM 负载」「RVV matmul 负载」（2026-12-01 更正：此前写作「主负载（VME）」「对照负载（RVV）」，易被误读为研究优先级不同；M5 准备记录中的同义说法一并改名，M0、M4 记录保留原文）。B 档里两种负载外围抽样广度不同，只是第一轮的算力分配。

**VME GEMM 负载：** VME INT8 GEMM，以 `vme_matmul_test.cc` 为基础；形状按内存映射（DTCM）和 M4 实测吞吐确定。先在普通 `VmeCoreMiniAxi` 顶层开发。

**RVV matmul 负载：** 官方 `rvv_ml_ops_cocotb_test` 中的 INT8 matmul，在 VmeCoreMiniAxi 上运行。

**新算子接入前置检查：**
- 核对 ELF 内存映射（ITCM、DTCM 大小以生成的顶层为准）；
- 确认静态缓冲区 + 栈不超出 DTCM；
- 无故障运行与 numpy golden 完全一致。

### 结果分类

| 类别 | 判据 |
|---|---|
| 注入失败 | force/deposit 未生效（节点值没变） |
| 有效但屏蔽 | 注入生效，无 FT 事件，输出与 golden 一致，正常结束 |
| 已证实的纠正 | 有 FT 纠正事件（重放成功），输出一致，正常结束 |
| 主机检测 | 主机读到 `fault` 或非零 `ft_cause` |
| 静默数据损坏（SDC） | 正常结束、无检测，输出与 golden 不一致 |
| 超时 | 超出 golden 运行时间的固定倍数仍未结束 |
| 仿真失败 | 工具错误、X 传播导致 cocotb 异常等 |

主机检测与超时可同时发生；本轮出现的这类样本满足主机检错上报要求，本实验未评价上报后的系统恢复能力。原始记录保留两个标志，报表单列「检测且超时」，不并入 SDC。「已证实的纠正」须有可观测的纠正事件；基线网表没有这类事件，屏蔽和纠正不混报。

### 实验设计

- 对两套网表按相同规则独立抽样（FT 自身域只在生产 FT 网表抽），分别运行；
- 分域报告上述类别；全芯片和 VME 两个口径报告，与 04 附录一致；
- 如实报告无收益或负收益的域（例如 FT 自身逻辑引入的新 SDC 或检测误报）；
- 注明：零延迟 SET 模型下，脉冲宽度和相位会影响屏蔽率，统计结果对应该模型而非物理 SER。
- 若 M4 试点显示所需算力明显超出预期，先报告实测耗时和可选规模，再启动大批量运行。

### 交付物

- 完整故障列表 CSV（含域、单元名、故障类型、时间、相位/脉宽）；
- 无 FT 和生产 FT 两套结果 CSV；
- 分域对照表（各类别比例、分母、样本量、置信区间）；
- 实验脚本和种子存档，保证可复现。

**通过条件：**
- 两套实验各完成按吞吐确定的样本量；
- 每域报告分母、样本量和不确定性；
- 所有 SDC、检测和超时样本均有原始日志支撑，可单独复现。

### M5 实施准备记录（2026-12-01）

**结论：M5 的两个负载、RVV 纠正路径阳性对照、统计口径和批跑入口都已就绪，停在正式大批量注错之前，等用户按第 6 节确定规模。** 两个负载在 base 和 ftprod 两套冻结网表上都与 numpy 逐元素一致，并用执行单元的端口活动确认走到了预期单元（VME PE 阵列 / RVV ALU、MUL）。在 ftprod 上用一次真实 SEU 触发了 RVV DMR 失配与重放，结果为 corrected。固定种子试跑 144 个故障（两种负载 × 两套网表），全部注入生效，批跑、分类和吞吐都已实测。生产 RTL、冻结网表和 VCS 模型都没有改动或重编（模型仍是 M4 时 10:52 编译的 Bazel 缓存）。

| 项 | 值 |
|---|---|
| 内仓提交 | `a2c70151`（基于 `cc4a6790`；只改 `tests/cocotb/fi/`，另在 `tests/cocotb/vme_test/BUILD` 的 `exports_files` 里加了 `vme_test_utils.h`）；试跑和回归都在这个提交上。`abec2dc5`：抽样器支持按层指定样本数（只影响列表生成，见第 8 节） |
| 网表 | `b2f62229` 冻结网表，未改；SHA-256 仍由 genrule 校验 |
| 证据 | `test-data/06-m5-prep/`（不入库，见 `INDEX.txt`） |

#### 1. 负载

**接入方式**：新增 `fi_workloads.py`，每个负载 = ELF + 固定种子（`0x06D5`）的操作数 + numpy golden。trial 经 AXI 加载 ELF 和操作数、清零输出缓冲区，然后进入与 M4 相同的运行循环（注入、主机轮询、FT 事件监视），停机后经 AXI 读回输出逐元素比较。BUILD 中用 `+FI_WORKLOAD=<名字>` 选择负载，目标为 `fi_golden_<wl>_<cfg>_vcs`、`fi_trial_<wl>_<cfg>_vcs`；M4 的 `vme_m4` 路径保持原样，M4 的定向用例和试点列表在本提交下逐字节复现（第 7 节）。无故障运行额外统计执行单元端口活动（`ActivityMonitor`，只在 golden 运行中开启）。

**1.1 VME GEMM 负载：INT8 GEMM 32×32×32（`vme_gemm_int8.cc`）**

官方 `vme_matmul_test.cc` 每次运行只执行一条矩阵乘指令（`vtmmu`/`vtmms`，输出最多 16×16，tk ≤ 4），本身不是 GEMM。新程序完全沿用它的指令和数据搬运方式（`vtzero`、按 8/KMAX 间隔的 `vle8` 行加载、`vtmms`、`vtmv.v.t` + `vse32` 回读，头文件同为 `vme_test_utils.h`），只是放进 GEMM 在这个引擎上的输出驻留循环里：

- C[32×32] (int32) = int8(A[K×32])ᵀ · uint8(B[K×32])，K = 32；
- 4 个 int32 累加 tile（mt0/4/8/12）对应输出的 2×2 分块；每个 K 步（4 行）加载两块 A、两块 B 各一次，发 4 条 `vtmms`，每个操作数块供两条使用；共 8 个 K 步、32 条 `vtmms`，最后回读 64 行；
- 寄存器分配与 `vme_ft_overlap_test.cc` 相同（A0 v8、A1 v24、B0 v16、B1 v0），回读经 v4..v7 暂存，在最后一条 `vtmms` 之后。

**形状选择**（RTL 扫描 `fi_workload_scan_{base,ftprod}_verilator`，每个形状都与 numpy 一致）：

| K | base 周期 | ftprod 周期 | K 循环占窗口比例（base） |
|---|---|---|---|
| 4 | 764 | 778 | 10% |
| 16 | 989 | 1 045 | 30% |
| **32** | **1 289** | **1 401** | **47%** |
| 64 | 1 889 | 2 113 | 64% |

每多一个 K 步，base 多 75 拍、ftprod 多 89 拍；与 K 无关的部分约 690 拍（配置、`vtzero` 和 64 行回读）。门级仿真的耗时主要在运行阶段，且随活动量增加（GEMM base 每拍约 15 ms，M4 约 7 ms），所以窗口长度直接决定吞吐。K = 32 时 K 循环约占一半窗口，每故障耗时约为 M4 的 2.5～3.5 倍（第 5 节）；K = 64 再增加约 45% 的运行时间。选 K = 32 作为折中。

**与 M4 短 case 相比多覆盖的实际计算**（门级 golden 的端口活动，base）：

| 项 | M4（`vtmmu_mt0`，16×16，tk=3） | GEMM 32×32×32 |
|---|---|---|
| 矩阵乘指令 | 1 条 `vtmmu` | 32 条 `vtmms`（有符号 A） |
| 累加 | 从 0 开始，只有一次外积 | 每个 tile 跨 8 个 K 步累加，后一条依赖前一条的累加结果（同 tile RAW） |
| tile | mt0 | mt0/4/8/12 四个 int32 累加 tile |
| 连续发射 | 无 | 每个 K 步 4 条互不相关的 `vtmms` 背靠背进入 PE（含 FT 的重叠检查） |
| K 深度 | tk = 3 | tk = 4（KMAX） |
| PE 忙周期 / 窗口 | 12 / 414（2.9%） | 248 / 1 288（19.3%） |
| PE 退休（`peRtVld`） | 1 | 32 |
| MT 写周期 | 6 | 160 |
| 向量加载/存储结果（LSU） | 72 | 384 |

M4 短 case 的 PE 只在窗口的 3% 里工作，注入到 PE 的故障绝大多数落在空闲期，不适合作为评估 PE 保护的负载。

**内存**：ITCM 8 KB、DTCM 32 KB（`coralnpu_v2_binary` 默认值，即 `VmeCoreMiniAxi` 的 ITCM 1 个、DTCM 4 个 512×128 宏）。`.text`+`.crt` 1 136 B；`.data` 8 224 B（A、B 按 K_MAX=64 各 2 KB，C 4 KB），`.bss` 68 B，结束于 0x12064；栈 128 B 在 0x17F80～0x18000，最大调用深度 2 层（crt、main 各 16 B 栈帧，`KStep`/`ReadbackTile` 为叶函数）。

**1.2 RVV matmul 负载：官方 INT8 matmul 4×4×48**

直接使用官方 `//tests/cocotb/rvv/ml_ops:rvv_matmul`（`matmul_runner.cc` + `rvv_matmul.cc`，即 `rvv_ml_ops_cocotb_test` 的 `core_mini_rvv_matmul_c_test` 所用程序），不改代码；形状由运行时变量 `lhs_rows/rhs_cols/inner` 决定。官方测试用 16×16×48，在 RTL 上 11 081 / 12 670 拍，是 M4 窗口的 27 倍，不适合批量注错。选 **4×4×48**（RTL 941 / 1 054 拍）：保留官方的 inner = 48，即每个输出元素有一次完整迭代（vl = 32）和一次尾迭代（vl = 16），16 个输出元素，窗口与 GEMM 同一量级。每个输出元素执行 `vmv`、`vwadd`（ALU）、`vwmacc`（MUL）、`vredsum`（PMTRDT）和 `vle8`/`vse32`。操作数改为固定种子（官方测试用未设种子的 `np.random`）。内存：`.text`+`.crt` 1 088 B，`.data` 12 320 B（按 32×128 的最大形状静态分配），`.bss` 76 B，栈同上。

**1.3 门级 golden 与执行单元证据**（`fi_golden_*_vcs`，第 7 节回归中的运行）

| | GEMM base | GEMM ftprod | RVV base | RVV ftprod |
|---|---|---|---|---|
| 窗口（周期，= `GOLDEN_CYCLES`） | 1 288 | 1 400 | 940 | 1 053 |
| RTL 扫描（同一形状） | 1 289 | 1 401 | 941 | 1 054 |
| 输出不符元素 | 0 / 1 024 | 0 / 1 024 | 0 / 16 | 0 / 16 |
| 状态字 | `0x1` | `0x1` | `0x1` | `0x1` |
| VME PE 忙周期 | 248 | 344 | 0 | 0 |
| VME MT 写周期 | 160 | 288 | 0 | 0 |
| RVV ALU 结果 | 0 | 0 | 329 | **658** |
| RVV MUL 结果 | 0 | 0 | 192 | **384** |
| RVV PMTRDT 结果 | 0 | 0 | 16 | 16 |
| RVV LSU 结果 | 384 | 384 | 112 | 112 |
| VRF 写 | 384 | 384 | 633 | 633 |

（门级与 RTL 差 1 拍是计数起点不同：门级从 `execute_from` 返回后的第一个上升沿计。）RVV 负载在 ftprod 上 ALU、MUL 结果恰好是 base 的 2 倍，而 PMTRDT、LSU、VRF 写不变，正是 `rvv_backend_ft` 的白名单（ALU 除 CMP、MUL/MAC、DIV、FMA；归约和访存不做 DMR）：每个白名单 uop 执行两次、提交一次。VME 负载期间 RVV ALU/MUL 为 0，RVV 负载期间 PE 为 0。FT 带来的窗口增长：GEMM +8.7%，RVV +12.0%。

端口说明：MUL、PMTRDT、LSU 的 ready 端口和 `peCmdRdy` 在网表中有未驱动位（DC 去掉了恒为 1 的 ready），表中一律用 valid 位计数；ftprod 的 `peRtVld` 全部未驱动（FT 下退休经 `zvt_ft`），所以 ftprod 用 PE 忙周期和 MT 写作证据。

#### 2. RVV 纠正路径的定向阳性对照（ftprod，真实 SEU）

**设计**：沿用 RTL 定向用例的思路（`RVV_FT_INJECT_ON` 在 `u_ft` 输入处把一次比较的结果取反），改为用真实 SEU 只污染一个副本：在 MUL/MAC 单元的流水寄存器 `u_mul8_delay`（tile 0 字节 0 × 字节 0 的 8×8 部分积，bit 0）保存有效 uop（`u_valid_delay=1`）时翻转其 UDP 状态（M4 的注入器，不改）。同一时刻寄存器里只有一个副本，两副本必然不一致。测试 `fi_rvv_corrected_test`（目标 `fi_rvvcorr_ftprod_vcs`）先做无故障参考运行，从窗口中段按顺序取候选（单元、周期、ROB 表项），逐个注入，直到得到 corrected；对每个未成功的候选，记录卡在哪一步：故障没有到达 `u_ft` 比较（被单元内屏蔽，如尾元素）、没有重放（`retry` 未加 1）、或监视器漏看。

**首个候选即成功**：`INST_MAC_0__u_mac/…u_mul8_delay/q_reg_0_`，第 281 拍下降沿经 `CDN_i` 由 1 翻成 0，ROB 表项 13。`u_ft` 的输入/输出端口按 `PU2ROB_t` 布局（每端口 261 位，含 TB_SUPPORT 的 `uop_pc`）解码。

| 周期 | 表项 13 的事件 |
|---|---|
| 281 | 注入（MAC 0 部分积寄存器里是表项 13 的第一个副本） |
| 282 | 该副本到达 `u_ft`（端口 1），`w_data[0]=0`（无故障运行为 1），被保存（283 拍 `have=1`） |
| 284 | 第二个副本到达，`w_data[0]=1`，失配 |
| 285 | `retry` 0→1、`pend`=2、`have` 清零；监视器记录 (285, 13) |
| 286～287 | `pend` 2→1→0，两个副本重新发射 |
| 288、289 | 重放的两个副本到达（端口 2、3）并一致，289 拍转发给 ROB |
| 290 | 表项释放（`vld`=0） |

运行正常停机（第 1052 拍，与无故障相同，重放未拉长窗口），输出 16 个元素全对，状态字 `0x1`，无检测，分类 **corrected**；SEU 自然演化检查通过。该故障固化为定向用例 `fi_case_corrected_rvv_mac_vcs`（与 M4 的 8 个定向用例同一机制），纳入回归。完整轨迹在 `testlogs_vcs/fi_rvvcorr_ftprod_vcs/`。

**过程中排除的一个位置**：最初选 ALU 的第一级结果寄存器（`uop_p1/q_reg_w_data`），参考运行显示它在整个窗口里从未装载（`uop_valid_p1` 恒为 0）：这个程序的 `vwadd`/`vmv` 结果在第 0 级直接离开 ALU，不经过 p1。这属于“故障没有击中活动窗口”，因此改到确实在流水线里保存结果的 MAC 寄存器。

M4 未验证项 1（RVV 纠正事件未被真实故障触发）由此关闭。M4 未验证项 2（主机读到 `fault=1`）也在试跑中出现了真实门级触发（第 5 节）。

#### 3. 统计口径

**3.1 FT 相关单元的归属**（域定义与 M4 相同，未重划）

| 单元 | 域 | 说明 |
|---|---|---|
| `zvt_ft`（含 dupBuf、比较、提交/回滚、done 掩码） | FT 自身 | 基线没有的单元单列，不计入 VME PE |
| RS 奇偶存储 `u_zvt_rs/par_mem_reg*`（144 个触发器） | FT 自身 | 按路径可分 |
| RS 奇偶生成/校验组合逻辑 | VME RS | 与 RS 其余逻辑在同一模块内，按路径分不开。ftprod 的 VME RS 比 base 多 3 053 µm² 组合、1 359 µm² 时序（`zvt_ft_rs` 的奇偶逻辑和 FT 记账），这部分 FT 逻辑留在 VME RS 域 |
| `rvv_backend_ft`（replay_mem、hold、比较） | FT 自身 | |
| `u_ft_cause` | FT 自身 | 7 个单元，2.2 µm² |

另一点不可比：`zvtMt` 本层的读/写网络按读数据扇入锥划分，两套网表综合结构不同，读网络 base 60 291 → ftprod 43 683 µm²、写网络 79 397 → 86 499 µm²（合计 139 687 → 130 182）。比较 base 与 ftprod 时，读、写网络各自的 SDC 率可以分别报告，但涉及面积的结论应在“读+写合计”或“VME 总体”层面给出。

**3.2 “VME 总体”包含的单元**：`B/vme/` 下全部单元（`zvtPeArray`；`zvtMt` 的 `mtReg` 和读/写网络；VME 控制 `zvtCtrl`、VME LSU RS、`rtCmdRs`、`mtInfoRs` 和 `vme` 本层），加 `B/u_zvt_rs`（ftprod 含奇偶存储），ftprod 再加 `B/vme/u_zvt_ft`。面积（Liberty）：

| | base SEU（时序） | base SET（组合） | ftprod SEU | ftprod SET |
|---|---|---|---|---|
| 全核标准单元 | 113 406.7 | 472 891.9 | 127 639.9 | 492 084.6 |
| VME 总体 | 57 615.5（50.8%） | 294 583.9（62.3%） | 62 541.8（49.0%） | 292 155.9（59.4%） |

其中 VME 控制只有 base 1 633 µm²、ftprod 2 612 µm²（约占其他域的 1%）。为了让 VME 总体和 FT 自身的两部分都有自己的样本数，M5 抽样器增加了 `--strata m5`：**域不变**，只把两个域拆成抽样子层，`其他` → `other/vme_ctrl` + `other/rest`，`FT 自身` → `ft_self/vme`（`zvt_ft`、奇偶存储）+ `ft_self/rvv`（`rvv_backend_ft`、`ft_cause`）。base 共 16 个（子层 × 模型）分层，ftprod 20 个。M4 的 `--strata domain` 输出逐字节不变。

**3.3 从分层结果合成**（`fi_report.py`）

- 分层内：单元按面积加权抽取，所以分层内的比例 p̂ₕ = kₕ/nₕ 已经是面积加权的每故障概率，不再加权。分母不计 inject_fail、sim_fail。
- 合成到域、VME 总体或全核：按同一故障模型所在类别的面积加权，SEU 用时序面积，SET 用组合面积：R = Σ Wₕ p̂ₕ，Wₕ = Aₕ / Σ Aₕ；标准误 √(Σ Wₕ² p̂ₕ(1−p̂ₕ)/nₕ)；每层取 Clopper-Pearson 上限再加权求和，作为保守上限。这一步需要“单元的原始故障率与 Liberty 面积成正比”的假设，在 SEU 和 SET 内部分别成立即可。
- base 与 ftprod 的比较：ftprod 面积更大，同一比例代表更多 SDC。所以另报“SDC 敏感面积” S = Σ Aₕ p̂ₕ（µm²）。在同一故障模型内，S_ftprod / S_base 就是每单位时间 SDC 次数之比，不需要知道每 µm² 的原始翻转率。如果按“每次负载运行”比较，还要乘以窗口长度（GEMM 1400/1288，RVV 1053/940），因为 FT 拉长了暴露时间。
- SEU 与 SET 合并：需要两种模型每 µm² 的相对发生率 r（SET 还取决于脉宽分布）。现在没有依据，所以**分别报告**，不相加；如需单一数字，只给出 S_SEU + r·S_SET 关于 r 的曲线，并注明是假设。
- 时间：故障时刻在负载窗口内均匀抽取，结果是“窗口内发生一次故障”的条件概率；窗口外（加载、停机后）不在统计范围内。SRAM 宏（ITCM/DTCM）和 2 个集成门控单元不在“全核标准单元”内。
- 检测类别要拆开报告：`det_ft_cause≠0` 是 FT 上报，`det_fault=1` 是核自身的异常（例如第 5 节的标量寄存器翻转）。原始记录两者都保留。

#### 4. SET 模型假设与脉宽敏感性

**模型假设（零延迟门级实验）**：SET 是在一个组合单元输出管脚上的矩形脉冲，脉宽 w ~ U[100, 500] ps，起点在周期内均匀分布（起点、终点不落在时钟沿上），周期按实测 1 250 ps（两种新负载的 golden 都测得 1 250 ps、偏差 0、精度 1 ps）。没有门延迟、没有电气屏蔽，只有逻辑屏蔽和锁存窗口屏蔽；脉冲是否被触发器采到只取决于它是否覆盖上升沿。结论只针对这个模型，不代表物理 SER。每条样本都保留 `set_offset_ps`、`set_width_ps`、实际脉冲区间 `set_window_ps` 和覆盖的上升沿数 `set_edges_covered`。

**敏感性检查办法**（`fi_report.py` 已实现前三项）：

1. 覆盖指示 c = 1[脉冲覆盖上升沿] 是 (起点, 脉宽) 的确定函数（M4 的 51 条和本次 80 条 SET 全部与几何计算一致），在均匀相位下 P(c=1 | w) = w/T。先检查实测覆盖比例与 mean(w)/T 是否一致。
2. 按 c 分两组估计 p₁ = P(非屏蔽 | 覆盖)、p₀ = P(非屏蔽 | 未覆盖)。p₀ 只来自异步端、门控时钟、SRAM 管脚这类节点，预期接近 0。
3. 在覆盖组内检查 p₁ 是否随 w 变化：按脉宽三分位做 Cochran-Armitage 趋势检验（正式样本量下可改用以 w 为协变量的 logistic 回归）。
4. 若 p₁ 与 w 无关、p₀ ≈ 0，则任何脉宽分布 F 下的 SET 结果可以不重跑直接换算：p(F) = E_F[w/T]·p₁ + (1 − E_F[w/T])·p₀，即 SET 结果与平均脉宽近似成正比。以本模型的均值 300 ps 为基准，换到 100 ps 约为 1/3。若趋势检验显著，则按脉宽分层报告，不做这种换算。

试跑数据（4 批合计 80 条 SET）：覆盖 18 条（23%，模型预测约 22%），其中 2 条非屏蔽（都在 MT 存储，见第 5 节）；未覆盖 62 条，非屏蔽 0 条。样本太少，不能下结论，只说明流程可用。

#### 5. 固定种子试跑

**样本量与理由**：种子 605，`--strata m5`，每个（子层 × 模型）分层 2 个，base 32 个、ftprod 40 个，两种负载共 144 个（列表 `//tests/cocotb/fi:fi_m5trial_faults_<wl>_<cfg>`）。每层 2 个保证每类单元的注入器都在新负载上走一遍；每个（负载 × 网表）组合 32～40 个，用来测平均墙钟：进程墙钟的变异系数为 19～29%（主要来自启动排队），均值的标准误约 4～5%。不用于估计比例。8 路并行（与 M4 相同），四批依次运行，彼此不重叠。注入方法、分类器、单元全集与面积、M4 的入口验证结论沿用 M4（框架、网表、模型都相同，M4 的列表在本提交下逐字节复现）。同一网表的两个负载用了同一种子，所以第 i 个故障选中的是同一个单元，只是时刻不同。

**结果**（`trial/summary.txt`）

| | GEMM base | GEMM ftprod | RVV base | RVV ftprod |
|---|---|---|---|---|
| 故障数 | 32 | 40 | 32 | 40 |
| masked / corrected / detected / sdc / timeout | 29 / 0 / 0 / 3 / 0 | 36 / 0 / 1 / 3 / 0 | 32 / 0 / 0 / 0 / 0 | 38 / 0 / 1 / 1 / 0 |
| inject_fail / sim_fail / detected_and_timeout | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| 注入生效；SEU 自然演化；SET release / 起点函数值 | 32；14/14；18/18 / 18/18 | 40；18/18；22/22 / 22/22 | 32；14/14；18/18 / 18/18 | 40；18/18；22/22 / 22/22 |
| preflight | 1288 拍、输出一致、`0x1` | 1400 | 940 | 1053 |

非屏蔽样本：

| 故障 | 层 | 位置 | 结果 |
|---|---|---|---|
| `vme_gemm-base-s605-0010/0011` | VME MT 存储 SEU | `mtReg/…mtRetByte/q_reg_*` | SDC，1 个元素错 |
| `vme_gemm-base-s605-0013` | VME MT 存储 SET | `mtRetByte/U8`，脉冲覆盖沿 | SDC |
| `vme_gemm-ftprod-s605-0019`、`-0021` | VME MT 存储 SEU、SET | 同上 | SDC（未保护域，预期） |
| `vme_gemm-ftprod-s605-0004` | FT 自身 / VME | `u_zvt_ft/done_reg_0__2__2__0_`（done 掩码），第 425 拍 | **SDC**：FT 自身逻辑引入的 SDC，对应“已延后：done 掩码保护”。正式实验中需如实报告 |
| `vme_gemm-ftprod-s605-0033`、`rvv_mm-ftprod-s605-0033` | 其他 / 标量核 | `core/score/regfile/regfile_2_reg_1_`（x2 = sp 的 bit 1） | **detected**：状态字 `0x3`（`fault=1`），提前停机（1349 / 993 拍）。这是主机 `fault=1` 路径的第一个真实门级触发 |
| `rvv_mm-ftprod-s605-0029` | RVV VRF SEU | `u_vrf/…vrf_unit1_reg/q_reg_6_` | SDC（VRF 未保护） |

小样本中没有出现 corrected（随机）、timeout、inject_fail、sim_fail，如实记录；这几类已分别由定向用例覆盖（M4 第 3 节和本节第 2 节）。

**实测墙钟与吞吐**（8 路，`campaign.json`；模型直接复用 Bazel 缓存，preflight 不计）

| | GEMM base | GEMM ftprod | RVV base | RVV ftprod | M4 base / ftprod（参考） |
|---|---|---|---|---|---|
| 批次墙钟 | 340.7 s | 524.5 s | 269.0 s | 384.0 s | 305.6 / 395.8 s |
| **吞吐** | **338 个/h** | **275 个/h** | **428 个/h** | **375 个/h** | 495 / 437 |
| 平均每故障占用（批次墙钟 / 样本数） | 10.6 s | 13.1 s | 8.4 s | 9.6 s | 7.3 / 8.2 |
| 每故障进程墙钟 均值（中位） | 77.2 s（75.9） | 97.4 s（95.9） | 59.6 s（61.9） | 72.5 s（72.5） | 52.1 / 60.5 |
| 其中 trial / 运行阶段 | 33.1 / 31.3 s | 51.7 / 50.7 s | 13.0 / 11.4 s | 17.1 / 16.3 s | 3.9 / 4.5 |

单独运行时 GEMM base 的运行阶段约 20 s、ftprod 约 30 s；8 路并发时变为 31 s、51 s，说明并发下单进程也变慢（M4 时这部分很小）。进程墙钟中 trial 之外的约 40～45 s 是启动排队、daidir 复制和 cocotb 初始化（与 M4 第 5 节同一现象，本轮未排查）。批次只有 32～40 个，首尾不满载，正式批量的吞吐应略高于上表；第 6 节按上表估算，作为偏保守的数字。超时样本会多跑到 3 倍窗口：GEMM ftprod 每个超时约多 100 s，若 2% 的样本超时，总时间约 +4%。

#### 6. 正式抽样方案（待用户选择）

估算用第 5 节实测的每故障占用（GEMM 10.6 / 13.1 s，RVV 8.4 / 9.6 s，8 路），不含超时附加量（建议留 10% 余量）。分层定义见 3.2：每个负载 base 16 层、ftprod 20 层。“RVV 相关层”指 `rvv_veu`、`rvv_vrf`、`other/rest`（RVV 控制在其中）、`ft_self/rvv`，base 6 层、ftprod 8 层。RVV 负载期间 VME 单元空闲，在 VME 各层上跑 RVV 负载只会得到几乎全部 masked，A、B 两档因此不跑。

某层观察到 0 个 SDC 时，真实 SDC 比例的上限（Clopper-Pearson；双侧 95% 即单侧 97.5%；括号内为单侧 95%）：

| 每层样本 n | 50 | 100 | 200 | 400 |
|---|---|---|---|---|
| 0 个 SDC 时的上限 | 7.1%（5.8%） | 3.6%（3.0%） | 1.8%（1.5%） | 0.92%（0.75%） |
| 若真实比例 5%，95% 区间 | [0.5, 13.7]% | [1.6, 11.3]% | [2.4, 9.0]% | [3.1, 7.6]% |

合成到 VME 总体或全核时，面积加权后的上限不超过各层上限的加权平均。例如各受保护层都是 n = 200 且 0 个 SDC，则它们合起来的上限不超过 1.8%。

| 档 | 想回答的论文问题 | 各层样本数 | 总运行量（GEMM + RVV） | 预计墙钟（8 路） |
|---|---|---|---|---|
| A 夜间档 | 受保护的 VME 层和 RVV VEU 在 FT 后是否没有 SDC（上限约 7%）；粗粒度的 VME 总体和全核数字 | GEMM：全部层 50；RVV：相关层 50 | 800 + 1 000 + 300 + 400 = **2 500** | **7.8 h** |
| B 重点档 | 各受保护层的 SDC 降低多少：base 估出比例，ftprod 上 0 个 SDC 时上限 1.8%；FT 自身引入多少 SDC（上限 3.6%）；VME 总体、全核用面积合成（非重点层精度较低） | 受保护层 200（GEMM：`vme_pe` SEU/SET、`vme_read_net` SET、`vme_rs` SEU/SET；RVV：`rvv_veu` SEU/SET）；`ft_self/*` 100；其余 50。RVV 只跑相关层 | 1 550 + 1 950 + 600 + 800 = **4 900** | **15.2 h** |
| C 全核档 | 在两种负载下都给出全核、VME 总体和每个域的结果，每层上限 1.8% | 两种负载、全部层 200 | 3 200 + 4 000 + 3 200 + 4 000 = **14 400** | **42.2 h** |

（全部层 n = 100、两种负载都跑：7 200 个，21.1 h，介于 B、C 之间。）

**用户 2026-12-01 选定 B 档**（第一轮 4 900 个，见 §M5 第一轮正式实验记录）。

**推荐 B 档**。理由：论文的主结论是“受保护域的 SDC 降低多少”，B 把样本集中在承担这一结论的 7 个受保护层，每层达到 n = 200（0 个 SDC 时上限 1.8%；若 base 真实比例 5%，区间 [2.4, 9.0]%，能与 ftprod 区分）；FT 自身层给 n = 100，足以报告试跑中已出现的 done 掩码 SDC 这类负收益；其余层 n = 50 只用于合成 VME 总体和全核，它们大多是未保护域（MT 存储、写网络、VRF、其他），base 与 ftprod 本来就不应有差别。一天内可跑完，比 C 档少约 2/3。如果 B 的结果显示某个受保护层的 base SDC 比例很低（比如低于 2%），再对该层追加样本（按同一规则换种子补抽），比一开始就全面跑 C 档更省。

正式运行建议：每个（负载 × 网表）用不同种子（如 701～704），使两种负载各自独立抽样；分层规则、SET 参数、超时倍数与本次试跑相同；先跑 GEMM 两套网表，再跑 RVV。

#### 7. 回归

与本轮改动对应的回归，代码与 `a2c70151` 相同（回归在提交前的工作树上运行，之后只新增了未被任何测试使用的 `fi_report.py`；`logs/regress_tree.txt`）：

| 回归 | 内容 | 结果 |
|---|---|---|
| VCS 门级（`logs/targets_vcs.txt`） | M4：`fi_golden_{base,ftprod}`、`fi_entry_{base,ftprod}`、8 个 `fi_case_*`（`fi_lib` 有重构，M4 路径应不变）；新增：`fi_case_corrected_rvv_mac`、4 个 `fi_golden_<wl>_<cfg>`、`fi_rvvcorr_ftprod`；M3：3 个 `vme_gls_*` | `Executed 21 out of 21 tests: 21 tests pass.`（`--nocache_test_results`） |
| Verilator | `fi_workload_scan_{base,ftprod}`（RTL 上 9 个形状与 numpy 一致）、`fi_classify_test`、`vme_test`（其 BUILD 有改动） | `Executed 4 out of 4 tests: 4 tests pass.` |
| M4 列表复现 | `fi_pilot_faults_{base,ftprod}` 和 universe 在新抽样器下重新生成，与 M4 证据逐字节相同 | 一致 |

`hdl/` 和网表未改动，没有重跑全量 RTL 回归。M4 的定向用例在新代码下全部分到原类别；M4 golden 仍为 414 / 420 拍。本机仍没有 linter（yapf3、buildifier），`utils/run_linters.sh` 未运行。

#### 8. 复现命令（内仓根目录）

```bash
# 负载 RTL 尺寸扫描、门级 golden、RVV 阳性对照、新定向用例
bazel test --nocache_test_results //tests/cocotb/fi:fi_workload_scan_{base,ftprod}_verilator
bazel test --config=vcs --test_timeout=36000 --nocache_test_results \
  //tests/cocotb/fi:fi_golden_{vme_gemm,rvv_mm}_{base,ftprod}_vcs \
  //tests/cocotb/fi:fi_rvvcorr_ftprod_vcs //tests/cocotb/fi:fi_case_corrected_rvv_mac_vcs
# 试跑
bazel build //tests/cocotb/fi:fi_m5trial_faults_{vme_gemm,rvv_mm}_{base,ftprod}
bazel build --config=vcs //tests/cocotb/fi:fi_trial_{vme_gemm,rvv_mm}_{base,ftprod}_vcs
python3 tests/cocotb/fi/fi_campaign.py \
  --runner bazel-bin/tests/cocotb/fi/fi_trial_<wl>_<cfg>_vcs_cocotb_runner.sh \
  --faults bazel-bin/tests/cocotb/fi/fi_m5trial_faults_<wl>_<cfg>.csv \
  --out OUT/par8_<wl>_<cfg> --jobs 8 --tmp /dev/shm/fi_work
python3 tests/cocotb/fi/fi_report.py OUT/par8_* --json summary.json
# 单个故障：在上面的 fi_campaign 命令中加 --ids <fault_id>
```

正式批量：在 `fi/BUILD` 中按所选档仿照 `FI_M5_TRIAL` 增加列表 genrule，其余命令相同。按层样本数用 `abec2dc5` 的 `--n-per-stratum`，例如 B 档 GEMM/ftprod：`--per-stratum 50 --n-per-stratum '{"vme_pe:SEU":200,"vme_pe:SET":200,"vme_read_net:SET":200,"vme_rs:SEU":200,"vme_rs:SET":200,"ft_self/vme:SEU":100,"ft_self/vme:SET":100,"ft_self/rvv:SEU":100,"ft_self/rvv:SET":100}'`，已试生成，得到 1 950 个（与第 6 节一致）；RVV 列表对不跑的层给 0。未使用该参数的列表（M4 试点、M5 试跑）重新生成后逐字节不变。

#### 9. 未验证项与待决定事项

**未验证项**

1. 随机样本中还没有出现 corrected、timeout：RVV 和 VME 的 corrected 都只有定向用例；真实的超时只以 M4 的 `detected_and_timeout` 定向用例出现过。
2. 吞吐来自 32～40 个故障的小批次，正式批量的稳态吞吐、超时比例待实测；8 路以上并发未测。
3. SET 脉宽敏感性只有方法和小样本，结论要等正式样本。
4. 本机没有 linter。

**需要用户决定**

1. 正式规模：A / B / C 档（推荐 B）。
2. 是否采用 3.2 的抽样子层（`--strata m5`，域定义不变）。
3. FT 自身的 done 掩码 SDC（试跑已出现）：按 06 计划只报告不修复（“已延后：done 掩码保护”）。

### M5 第一轮正式实验记录（2026-12-02）

**结论：B 档 4,900 个故障按冻结清单全部完成，0 缺失、0 重复、0 重试、0 驱动错误；1 个注入失败（节点为 X）和 7 个超时如实计入。总墙钟 14 h 35 min（18:37:28 → 09:12:45），8 路并发，整体 336 个/h，与准备期的 15.2 h 估算相符。** 在 VME GEMM 负载上，VME PE 与 VME RS 的 SEU SDC 显著下降（6.5% → 0，7.0% → 0.5%；Fisher 精确检验 p = 2.0×10⁻⁴、8.0×10⁻⁴），出现 21 + 26 个纠正/检测事件（30 个 RS 检测事件主机都读到 `ft_cause=3`，但都不在观测预算内停机：满足主机检错上报要求，本实验未评价上报后的系统恢复能力，见 4.5）；VME 总体的 SEU SDC 基本不变（28.3% → 27.0%），因为未保护的 MT 存储占 VME SEU 灵敏面积的 87% → 99%。在 RVV matmul 负载上，6 个真实故障被 DMR 检测并重放（corrected）；RVV VEU 的 SDC 在两种网表上都很低（1/200 与 2/200），本样本量无分辨力；rvv_dp 的 SDC 由未保护的 VRF 主导（5.74% → 3.31%，灵敏面积比 0.58，区间含 1）。FT 自身逻辑产生 4 + 1（VME 侧）与 3（RVV 侧）个 SDC，单列报告。

| 项 | 值 |
|---|---|
| 内仓提交 | `b73ac776`（基于 `abec2dc5`；新增 `fi_m5r1_faults_*` 列表、可恢复的 `fi_campaign.py`、按新口径的 `fi_report.py`、`fi_report_test.py`、`fi_progress.py`）。负载、注入器、分类器、VCS 模型均未改动 |
| 网表 | `b2f62229` 冻结网表，未改；清单里三处 SHA-256 一致 |
| 证据 | `test-data/06-m5-r1/`（不入库，见 `INDEX.txt`；目录名不带提交号，由 `manifest.json` 记录） |
| 用户决定 | 2026-12-01：B 档 4,900；采用 `--strata m5` 子层；done 掩码 SDC 按 06 计划只报告不修复 |

#### 1. 清单、冻结与启动前检查

按批准的 B 档生成四批清单，每批一个独立种子（与准备期 605 区别）：

| 批 | 负载 / 网表 | 种子 | 清单 SHA-256（前 16 位） | 故障数 | 窗口 | 墙钟 | 吞吐 |
|---|---|---|---|---|---|---|---|
| b1 | VME GEMM / base | 701 | `2840cec9063bf19e` | 1 550 | 1 288 | 4:24:53 | 351.7 个/h |
| b2 | VME GEMM / ftprod | 702 | `a10add4da34aaa77` | 1 950 | 1 400 | 6:51:34 | 285.0 个/h |
| b3 | RVV matmul / base | 703 | `7ad3b9361401a189` | 600 | 940 | 1:21:06 | 445.5 个/h |
| b4 | RVV matmul / ftprod | 704 | `7dd9a9b1ce822fcc` | 800 | 1 053 | 1:57:44 | 410.3 个/h |
| 合计 | | | | **4 900** | | **14:35:17** | **336 个/h** |

配额与第 6 节 B 档逐层一致：VME GEMM 的 `vme_pe` SEU/SET、`vme_read_net` SET、`vme_rs` SEU/SET 各 200；`ft_self/vme`、`ft_self/rvv` 各 100；其余已选层各 50（base 1 550、ftprod 1 950）。RVV matmul 的 `rvv_veu` SEU/SET 各 200，`ft_self/rvv` 100，`rvv_vrf`、`other/rest` 各 50，VME 各层不抽（该负载下 VME 单元空闲，只会得到 masked；base 600、ftprod 800）。

**启动前的冻结与核对**（`manifest.json`，脚本 `make_manifest.py`，启动前执行并通过）：

- 网表 SHA-256 三处一致：清单每一行、抽样器 summary、冻结文件本体，且等于 `tsmc12_ft/BUILD` 里 `FROZEN_NETLISTS` 的常量（base `ea2fc8171102d8ad…`，ftprod `e63c7942637bdf94…`）。
- 四批 ID 互不重叠（`b1` 0000～1549、`b2` 0000～1949、`b3` 0000～0599、`b4` 0000～0799），与准备期 144 个样本 **0 重叠**；合计严格 4 900。
- ELF 标识：VME GEMM `vme_gemm_int8.elf` `54e8167d345ff1b5…`（b1/b2 相同），RVV `rvv_matmul.elf` `442dc1a0ff038f98…`（b3/b4 相同）。
- 模型标识：`vme_gls_base_model_vcs_build/simv` `7a91b8a83bbb4e71…`，`vme_gls_ftprod_model_vcs_build/simv` `61f4bf3808c04e28…`，即 M4 时 10:52 编译的 Bazel 缓存，未重编。
- **模型快照**：启动前把 4 个 runner 及其 runfiles 以硬链接方式快照到 `test-data/06-m5-r1/models/`（同一 inode，不占额外空间）。批跑只使用快照，因此运行期间工作区里任何 `bazel build` 都不可能让 `bazel-bin` 指向另一个模型。
- **快照路径与恢复能力的验证**（`repro_check/`，不属于正式样本）：启动前用快照 runner 重跑准备期 20 个已知样本（含 3 个 SDC、1 个 detected、2 个 MT 存储 SDC），其中一批在第 3 个结果落盘后被 `SIGTERM` 杀组、再重入恢复；结果与准备期原始记录**逐字段相同 20/20**（类别、注入时刻、脉冲区间、覆盖沿数、停机拍、状态字、`ft_det`、纠正计数、输出差异）。被杀时没有最终记录的 2 个样本被归档到 `attempts/` 后重跑，未产生重复记录；同一目录上的并发驱动被锁拒绝。

#### 2. 报表口径的修正（对应第二节的四项要求）

报表一律从**候选表（抽样器 universe/summary：每层的单元数、Liberty 面积、计划数） + 正式清单**确定范围，不再从结果反推。

**2.1 统计范围。** VME GEMM 抽全层，因此可以给出「全核标准单元」与「VME 总体」两个合成口径；RVV matmul 只抽 RVV 相关层，报表给出 `rvv_dp`（RVV VEU + VRF）、`rvv_dp_ft`（另加 FT 自身/RVV）和 `planned`（本批实际抽到的层），而对 `core`、`vme` **拒绝给出数字**，并列出缺层（如「vme_pe (planned 0, valid 0)」），绝不把剩余层重新归一化后标为全核。`other/rest` 的名称与真实归属一并列出：标量核组合 380 885 / 时序 17 475 个单元（77 359 / 13 346 µm²）、RVV 控制（`rvv_ctrl`，含 ROB/派发）233 199 / 28 039 个单元（41 886 / 21 708 µm²）、`rvv_core` 6 250 / 296 个单元、顶层与总线 24 990 / 3 777 个单元——即这一层是「标量核 + RVV 控制/派发/ROB + 顶层」，不是纯 RVV。RVV 的保护范围本身不含 RVV 控制，这一点在结果里必须写明。

**2.2 分层列与分母。** 每层列出计划数、尝试数、有效数、注入失败、仿真失败、各结果类别，以及检测的三分（仅 `ft_cause`、仅 `fault=1`、两者都有）与「检测且超时」标志。**单层比例和 Clopper-Pearson 精确区间一律用有效样本分母**（有效 = 尝试 − 注入失败 − 仿真失败）。本轮 4 900 个里只有 1 个注入失败，因此各层分母为 49、50、99、100、200 等。

**2.3 总体估计与区间。** 点估计按面积加权 R = Σ Wₕp̂ₕ（SEU 按时序面积、SET 按组合面积，两者分别报告、绝不相加）。总体区间改用**有覆盖依据的方法**：Šidák 调整的同时 Clopper-Pearson 盒——H 层各取水平 1−(1−0.05)^{1/H} 的精确区间，各层独立抽样，故 H 个区间同时成立的概率 ≥ 95%，而 R 对每个 p̂ₕ 单调，于是 R 落在 [ΣWₕLₕ, ΣWₕUₕ] 内至少 95%。它**取代**了此前「把各层 95% 上界直接加权求和」的做法（那个数会被标成总体 95% 上界，但并没有这一覆盖含义）；单层时盒退化为普通 95% 精确区间。代价是保守：GEMM 的 16～20 层同时调整后，合成区间明显比逐层的宽。

**2.4 SET 脉宽分析。** 原文档说「在覆盖采样沿的样本中检查脉宽趋势」，代码实际用了全部 SET。现在**两组分别给出**：全部 SET 的总体趋势，和仅覆盖采样沿的条件趋势；脉宽分箱固定为模型的三个区间（100–233 / 234–366 / 367–500 ps），每箱给样本数与事件数，事件数不足 10 的组合明确标注「证据不足」并只打印检验、不下结论。每条样本的相位、脉宽、实际脉冲区间、覆盖沿数保存在 `set_samples.csv`。论文主结果按 100～500 ps 零延迟模型报告；本轮趋势不显著，因此**不外推**其他脉宽分布。

**2.5 检测与纠正分开。** `det_ft_cause≠0`（FT 上报）与 `fault=1`（核自身异常）分开列；两者都有时单列；「检测且超时」保留为独立标志，不并入 SDC；「已证实的纠正」必须有可观测的纠正事件（VME 回滚后重放、RVV 重放）。基线网表没有这类事件，屏蔽与纠正不混报。

**2.6 验证。** 新增 `fi_report_test.py`（Bazel 目标 `//tests/cocotb/fi:fi_report_test`，9 个用例）用构造数据覆盖：缺层时不重归一化、零有效样本时整层拒绝合成、分母排除注入/仿真失败、检测三分与「检测且超时」、SET 分组（全部 / 覆盖 / 未覆盖、分箱边界 233/234、367、注入失败不计）、缺失与重复 ID、精确区间的已知数值。另有一个 300 次的蒙特卡洛用例：在不等样本量、混合比例、含 0 事件的五层设定下，合成区间的覆盖率 ≥ 95%。用准备期数据重跑新报表也通过：缺层、零有效样本、SET 分组行为与预期一致。

#### 3. 批跑执行

四批依次执行，8 路并发，每批只启动一次，全部退出码 0，**没有触发任何重试**。

| 批 | masked | corrected | detected | SDC | 超时 | 注入失败 | 「检测且超时」 |
|---|---|---|---|---|---|---|---|
| b1 VME GEMM / base | 1 472 | 0 | 0 | 73 | 4 | 1 | 0 |
| b2 VME GEMM / ftprod | 1 834 | 26 | 30 | 58 | 2 | 0 | 30 |
| b3 RVV matmul / base | 579 | 0 | 0 | 20 | 1 | 0 | 0 |
| b4 RVV matmul / ftprod | 780 | 6 | 0 | 14 | 0 | 0 | 0 |
| 合计 | 4 665 | 32 | 30 | 165 | 7 | 1 | 30 |

**注入质量检查。** SEU 自然演化检查 2 196/2 200 通过；SET 释放与起点函数检查 2 698/2 700。四个未通过的全部可追溯到具体记录，且都不改变结论：

- 4 个 SEU 落在窗口最后一拍（`cycle` 1 397/1 400、936/940、1 052/1 053 ×2），提交后已无时钟沿，自然演化检查记录为未执行，效果按 masked 计入分母（占 0.08%）。
- 1 个 SET 释放检查未通过（`vme_gemm-base-s701-1424`）：脉冲期间该节点被自身逻辑驱到 1，释放后无法确认回到 0；记录保留，按 masked 计入。
- 1 个注入失败（`vme_gemm-base-s701-1406`，`writeRouter/router/U58`，注入时节点为 X，无法取反），按注入失败剔除，不再重抽。

**两类「超时」分开统计。** 观测预算是 3 倍窗口：b1 3 × 1 288 = 3 864 拍，b2 3 × 1 400 = 4 200 拍，b3 3 × 940 = 2 820 拍。

A. 主分类 `timeout` 的 **7 个**：注入有效、**没有任何上报**（`ft_cause=0`、`fault=0`）、在预算内未停机。位置：VME RS 读写指针 `u_rptr`/`u_wptr`（b1，2 个，3 864 拍）、LSU 状态位（b1，3 864 拍）、`rtCmdRs` 写指针（b1，3 864 拍）、`rtCmdRs` 的 `rob_tag`（b2，2 个，4 200 拍）、RVV `uop_queue` 的 `entry_count`（b3，2 820 拍）。其中 b2 的两个 `rtCmdRs` 值得注意：`rtCmdRs` 不在 RS 奇偶覆盖范围内（奇偶只覆盖 `zvt_ft_rs`），同样位置的故障在 ftprod 上既没有被上报、也没有在预算内停机。

B. 主分类 `detected` 且 `detected_and_timeout=True` 的 **30 个**：主机读到了 `ft_cause=3`（RS 奇偶），但同样没有在预算内停机。它们是「已上报」，与 A 类（无任何上报）不是同一类，见 4.5。

#### 4. VME GEMM 负载：受保护路径与结果

**4.1 保护了哪些路径。** VME 侧的 FT 是时间冗余：PE 阵列的乘加流水被复制到 `zvt_ft` 的 dupBuf 并逐条比较，失配则回滚、重放，最终结果由 `zvt_ft` 提交；读网络（`zvtMt` 的读数据扇入锥）位于这条被复制的读路径上；RS（`zvt_rs`）另加载荷偶校验：失配时阻止坏表项发射并置原因码 `11`，不注入 trap、也不重放。MT 存储本体（`mtReg`）、写网络、VME 控制、`rtCmdRs`、`mtInfoRs`、LSU 均未保护。保护本身只增加 `zvt_ft` 与 RS 奇偶存储，面积代价见 6。

**4.2 分层结果**（比例与区间以有效样本为分母；区间为该层两侧 95% 的精确区间）：

| 层 | 模型 | base 计划/有效 | base SDC | base SDC% [95%] | ftprod 计划/有效 | ftprod SDC | 纠正 | 检测 | ftprod SDC% [95%] | Fisher p |
|---|---|---|---|---|---|---|---|---|---|---|
| `vme_pe` | SEU | 200/200 | 13 | 6.50 [3.51, 10.86] | 200/200 | 0 | 21 | 0 | 0.00 [0.00, 1.83] | 2.0×10⁻⁴ |
| `vme_pe` | SET | 200/200 | 1 | 0.50 [0.01, 2.75] | 200/200 | 0 | 1 | 0 | 0.00 [0.00, 1.83] | 1.0 |
| `vme_read_net` | SET | 200/200 | 0 | 0.00 [0.00, 1.83] | 200/200 | 0 | 0 | 0 | 0.00 [0.00, 1.83] | 1.0 |
| `vme_rs` | SEU | 200/200 | 14 | 7.00 [3.88, 11.47] | 200/200 | 1 | 0 | 26 | 0.50 [0.01, 2.75] | 8.0×10⁻⁴ |
| `vme_rs` | SET | 200/200 | 3 | 1.50 [0.31, 4.32] | 200/200 | 1 | 0 | 4 | 0.50 [0.01, 2.75] | 0.62 |
| `vme_mt_store` | SEU | 50/50 | 28 | 56.00 [41.25, 70.01] | 50/50 | 33 | 0 | 0 | 66.00 [51.23, 78.79] | 0.41 |
| `vme_mt_store` | SET | 50/50 | 6 | 12.00 [4.53, 24.31] | 50/50 | 6 | 0 | 0 | 12.00 [4.53, 24.31] | 1.0 |
| `vme_write_net` | SET | 50/50 | 1 | 2.00 [0.05, 10.65] | 50/50 | 1 | 0 | 0 | 2.00 [0.05, 10.65] | 1.0 |
| `other/vme_ctrl` | SEU | 50/50 | 0 | 0.00 [0.00, 7.11] | 50/50 | 0 | 0 | 0 | 0.00 [0.00, 7.11] | 1.0 |
| `other/vme_ctrl` | SET | 50/50 | 2 | 4.00 [0.49, 13.71] | 50/50 | 2 | 0 | 0 | 4.00 [0.49, 13.71] | 1.0 |
| `rvv_vrf` | SEU | 50/50 | 3 | 6.00 [1.25, 16.55] | 50/50 | 8 | 0 | 0 | 16.00 [7.17, 29.11] | 0.20 |
| `other/rest` | SEU | 50/50 | 2 | 4.00 [0.49, 13.71] | 50/50 | 1 | 0 | 0 | 2.00 [0.05, 10.65] | 1.0 |
| `ft_self/vme` | SEU | — | — | — | 100/100 | 4 | 3 | 0 | 4.00 [1.10, 9.93] | — |
| `ft_self/vme` | SET | — | — | — | 100/100 | 1 | 1 | 0 | 1.00 [0.03, 5.45] | — |
| `ft_self/rvv` | SEU/SET | — | — | — | 100/100 各 | 0 | 0 | 0 | 0.00 [0.00, 3.62] | — |

（`vme_pe` 的纠正 21 个与 `vme_rs` 的检测 26 个都集中在 b2；`vme_rs` SEU 的「非屏蔽」为 27/200，与 base 的 14/200 相比 Fisher p = 0.047，即奇偶把一部分本来无害的翻转也变成了可见事件。）

**4.3 合成**（面积加权，SEU 与 SET 分开）：

| 口径 | 模型 | base | ftprod | 灵敏面积 S（µm²） | 备注 |
|---|---|---|---|---|---|
| 全核标准单元 | SEU | 15.86% [8.98, 28.18] | 14.25% [9.19, 24.74] | 17 989 → 18 182 | 区间为 Šidák 盒 |
| VME 总体 | SEU | 28.26% [18.20, 39.04] | 27.02% [19.07, 35.43] | 16 281 → 16 899 | 比值 1.04 |
| 全核标准单元 | SET | 0.74% [0.06, 8.97] | 0.63% [0.06, 9.04] | 3 501 → 3 086 | |
| VME 总体 | SET | 1.19% [0.10, 7.22] | 1.06% [0.11, 7.34] | 3 501 → 3 086 | |

**4.4 关键读法。** 受保护层本身的 SDC 被压到接近 0：PE 的 S 从 1 934.7 µm² 降到 0，RS 从 141.0 降到 16.9。但这两层只占 VME SEU 面积的 55%（31 779 / 57 616 µm²），而 MT 存储 SEU 的 56%～66% 故障率贡献了 VME SEU 灵敏面积的 87%（base）和 99%（ftprod）——**VME 总体之所以不动，是因为剩下的 SDC 几乎全在未保护的 MT 存储里**，不是 FT 无效。SET 侧同理：主贡献是写网络（79 397 → 86 499 µm²，2%）与 MT 存储，两者都未保护，所以 VME SET 从 1.19% 到 1.06% 的变化落在噪声内。

**4.5 检测与停机是两件事。** 30 个检测事件全部是 `vme_rs`（26 SEU + 4 SET）：主机读到 `ft_cause=3`、`fault=0`，状态字 `0x0c`，主分类为 detected 并带 `detected_and_timeout` 标志；30 个都在 3 × 1 400 = **4 200 拍**的观测预算内未停机（`cycles_run` 均为 4 200，无停机拍）。

按 M1R 的决定，FT 不向标量核注入 trap，交付要求是「不可纠正时让主机感知错误」。**上述样本满足主机检错上报要求；本实验未评价上报后的系统恢复能力。** 主机从状态字 `+0x8` 的 `[3:2]` 读到 `11`；原因码的锁存、跨普通 flush 保持与仅复位清零属于 M1R 的接口设计与前期验证，不是本轮 30 个随机样本所验证的内容。本轮没有证据表明触发了标量 trap 或 LSU 死锁；上报之后核是否继续执行，也不在本轮观测范围内。

所以这 30 个与 3 节 A 类的 7 个分开统计、分开报告：前者是「已上报、未在窗口内停机」，后者是「未上报、未在窗口内停机」。两者都不计入 corrected——纠正要求有可观测的纠正事件且输出一致。

论文表述建议：RS 奇偶在 200 个 SEU 样本中上报了 26 个不可纠正错误（`ft_cause=3`），在 200 个 SET 样本中上报 4 个；这些样本均满足「主机可感知」的交付要求，其后的系统行为不在本轮观测范围内。

#### 5. RVV matmul 负载：受保护路径与结果

**5.1 保护了哪些路径。** RVV 侧是 DMR：ALU（CMP 除外）、MUL/MAC、DIV、FMA 这些 uop 发射两次，结果在 `rvv_backend_ft` 比较，失配则从 replay_mem 重放；归约（PMTRDT）、访存（LSU）、VRF、uop queue 与 RVV 控制**不在** DMR 白名单内。

**5.2 分层结果：**

| 层 | 模型 | base 计划/有效 | base SDC | base SDC% [95%] | ftprod 计划/有效 | ftprod SDC | 纠正 | ftprod SDC% [95%] | Fisher p |
|---|---|---|---|---|---|---|---|---|---|
| `rvv_veu` | SEU | 200/200 | 1 | 0.50 [0.01, 2.75] | 200/200 | 2 | 1 | 1.00 [0.12, 3.57] | 1.0 |
| `rvv_veu` | SET | 200/200 | 1 | 0.50 [0.01, 2.75] | 200/200 | 0 | 0 | 0.00 [0.00, 1.83] | 1.0 |
| `rvv_vrf` | SEU | 50/50 | 15 | 30.00 [17.86, 44.61] | 50/50 | 7 | 0 | 14.00 [5.82, 26.74] | 0.089 |
| `rvv_vrf` | SET | 50/50 | 1 | 2.00 [0.05, 10.65] | 50/50 | 2 | 0 | 4.00 [0.49, 13.71] | 1.0 |
| `other/rest` | SEU | 50/50 | 2 | 4.00 [0.49, 13.71] | 50/50 | 0 | 2 | 0.00 [0.00, 7.11] | 0.50 |
| `other/rest` | SET | 50/50 | 0 | 0.00 [0.00, 7.11] | 50/50 | 0 | 0 | 0.00 [0.00, 7.11] | 1.0 |
| `ft_self/rvv` | SEU | — | — | — | 100/100 | 3 | 3 | 3.00 [0.62, 8.52] | — |
| `ft_self/rvv` | SET | — | — | — | 100/100 | 0 | 0 | 0.00 [0.00, 3.62] | — |

**5.3 合成：** `rvv_dp` SEU 5.74% → 3.31%（S 1 024.7 → 590.8 µm²，比值 0.577，联合区间 [0.073, 3.313]）；`rvv_dp` SET 0.70% → 0.53%（S 379.0 → 285.3）；`rvv_dp_ft` SEU 5.74% → 3.21%（S 1 024.7 → 844.5，含 FT 自身）。`core` 与 `vme` 按 2.1 拒绝给出。

**5.4 关键读法。** 按子域拆开看，`rvv_veu` 的 SDC 构成完全符合白名单设计：base 的 1 个 SDC 在 `u_mulmac`（受保护），ftprod 的 2 个 SDC 都在 `u_pmtrdt`（归约，未保护），而 ftprod 在 `u_mulmac` 上得到 1 个 corrected、0 个 SDC。也就是说**受保护的子单元在本样本量下已被压到 0**，整体 VEU 的 0.5% → 1.0% 是未保护的归约通路贡献的。但归约通路只占 VEU 时序面积的 9%（1 309/14 685 µm²），它之所以能左右合计，是因为 VEU 的 SDC 本来就极低（各层都在 1% 量级），单个事件即可改变点估计。

`rvv_dp` 合计由 VRF 主导：VRF 的时序面积 3 171 µm² 只占 datapath 的 18%，却贡献了 base 灵敏面积的 93%（951/1 025）。VRF 未受保护，30% 与 14% 的差别（Fisher p = 0.089）在两批抽到的不同触发器之间不构成可解释的机制，只应读作「VRF 的 SDC 率很高、且 FT 没有覆盖它」。

6 个 corrected 事件（4.2 与 5.2 之外的机制证据）：RVV 侧 3 个在 `ft_self/rvv` 的 `hold_reg`、1 个在 `u_mulmac` 的 MAC 流水寄存器、2 个在 `u_mul_rs`/`u_alu_rs` 的 RS 数据位。后两个值得说明：RS 数据位的翻转使同一 uop 的两个副本在**不同时刻**采到不同的操作数，因而失配、重放，且重放结果与 golden 一致（该值所在的结果未进入最终输出）。这证明「检测 + 重放」链路在 RS 数据上也成立，但不能据此说 RS 存储被修复了。

#### 6. FT 自身产生的错误（单列）

| 负载 / 网表 | 层 | 模型 | 有效 | 纠正 | SDC | 位置 |
|---|---|---|---|---|---|---|
| VME GEMM / ftprod | `ft_self/vme` | SEU | 100 | 3 | 4 | `done_reg_0__2__1__3_`、`done_reg_0__2__3__1_`（done 掩码，已延后项）、`ft_data_o_reg_0__1__114_`、`ft_data_o_reg_2__0__33_` |
| VME GEMM / ftprod | `ft_self/vme` | SET | 100 | 1 | 1 | `u_zvt_ft/U6935` |
| VME GEMM / ftprod | `ft_self/rvv` | SEU/SET | 100/100 | 0 | 0 | — |
| RVV matmul / ftprod | `ft_self/rvv` | SEU | 100 | 3 | 3 | `rpm_reg_0__19_`、`rpm_reg_14__350_`、`rpm_reg_0__38_`（replay_mem） |
| RVV matmul / ftprod | `ft_self/rvv` | SET | 100 | 0 | 0 | — |

准备期试点里出现的 done 掩码 SDC 在本轮被如实重现（2 个），另有 2 个落在 `ft_data_o`、3 个落在 replay_mem，都是 05/06 已延后「不修复、只报告」的存储类路径。

**净账（VME GEMM，按故障模型分开算）。** 面积口径统一为 **Liberty 面积**：SEU 用时序单元（`ff`）面积，SET 用组合单元面积；两者都不含 SRAM 宏、锁存器与 ICG，也**不是模块面积或网表面积**。灵敏面积 S = Σ Aₕp̂ₕ。

| 模型 | PE+RS 的 S（base） | 其中未消除（ftprod） | 净减少 | 新增保护逻辑的 S（VME） | 局部比值 | 局部净差 |
|---|---|---|---|---|---|---|
| SEU（时序面积） | 1 934.7 + 141.0 = 2 075.7 | 16.9 | 2 058.9 | 140.1（3 501.8 × 4/100） | 14.7 : 1 | −1 918.8 µm² |
| SET（组合面积） | 708.7 + 40.1 = 748.8 | 28.6 | 720.2 | 22.3（2 233.0 × 1/100） | 32.3 : 1 | −697.9 µm² |

- 分子：VME PE + VME RS 在 400 个样本（各 200）下估计的 SDC 敏感面积减少量。
- 分母：VME 侧**新增保护逻辑**的估计 SDC 敏感面积——SEU 用 `zvt_ft` 时序 + RS 奇偶存储（合计 3 501.8 µm²，100 个样本中 4 个 SDC），SET 用 `zvt_ft` 组合（2 233.0 µm²，100 个样本中 1 个 SDC）。
- 范围：**只用 VME GEMM 负载、只在对应故障模型内**；这是一个**局部点估计**，分子分母都是点估计，本轮样本量不足以给出该比值的区间。
- SEU 与 SET 两类故障的相对发生率未知，因此**两者不相加**，本文也不给跨模型的敏感面积合计。

**与总体对照**（同一报表、同一面积口径；比值是 ftprod/base 的联合 Šidák 区间）：

| 口径 | 模型 | base S（µm²） | ftprod S（µm²） | 比值 [95%] |
|---|---|---|---|---|
| VME 总体 | SEU | 16 281.3 | 16 899.3 | 1.038 [0.500, 2.267] |
| 全核标准单元 | SEU | 17 989.1 | 18 182.3 | 1.011 [0.340, 3.379] |
| VME 总体 | SET | 3 501.4 | 3 085.9 | 0.881 [0.012, 91.207] |
| 全核标准单元 | SET | 3 501.4 | 3 085.9 | 0.881 [0.005, 207.403] |

SET 侧两个口径的 S 相同，是因为本轮所有 SET 的 SDC 都落在 VME 域内。局部 14.7 : 1 与总体约 1.0 同时成立并不矛盾：总体被未保护的 MT 存储（SEU）与写网络（SET）主导，两者回答的是不同问题，引用时不要混用。

**本节勘误：** 初版写的「净减 1 896 µm²（约 12.7 : 1）」把「SEU 的减少量」除以「SEU + SET 的 FT 自身增量」，两个口径不一致；按模型分开后的数值见上表，原数不再使用。

**RVV 侧不能这样算**：FT 自身 28 304.8 µm² 带来 253.7 µm² 灵敏面积（SEU：8 456.9 × 3/100），而 VEU 本层 base 的 SDC 灵敏面积只有 73.4 µm²，本负载下 FT 自身的新增 SDC 大于被测路径的减少量——这句话只对 4×4×48 这个低活动量负载成立，不能外推。

#### 7. SET 脉宽的敏感性

| 组 | n | 非屏蔽 | 分箱（100–233 / 234–366 / 367–500，事件/样本） | 趋势 z（p） | 证据 |
|---|---|---|---|---|---|
| 全部 SET（4 批合计） | 2 699 | 34 | 8/878、12/896、14/925 | 1.14（0.253） | 充分 |
| 仅覆盖采样沿 | 659 | 34 | 8/109、12/223、14/327 | −1.24（0.214） | 充分 |
| 未覆盖采样沿 | 2 040 | 0 | — | — | — |

**未覆盖上升沿的 2 040 条有效 SET 中没有观察到任何可见后果；覆盖上升沿的 659 条中有 34 条（5.2%）产生了可见后果。** 实测覆盖比例 24.4% 与模型几何给出的 mean(w)/T = 24.2% 相符。在覆盖组内按三个脉宽区间做 Cochran–Armitage 趋势检验，未检出显著趋势（z = −1.24，p ≈ 0.21；三箱 8/109、12/223、14/327），全部 SET 上同样不显著（z = 1.14，p ≈ 0.25）。该检验在本样本量下只能排除较强的趋势，**不能据此断言非屏蔽比例与脉宽无关**，本轮也不做脉宽换算。

结论限定于：本次负载（VME GEMM 32×32×32 与 RVV matmul 4×4×48）、本次样本量、以及 100～500 ps 零延迟模型下的观测结果，不推广到其他脉宽分布或物理 SER。

#### 8. 未验证项与局限

1. **单层分辨力**：`vme_rs` SET（base 3/200）和 `rvv_veu` 两套（各 1～2 个事件）都太小，无法区分 1% 与 0.5%。要分辨 VEU 的 0.5% 与 0.1% 约需每层 2 930 个样本。
2. **合成区间偏保守**：Šidák 盒对 16～20 层同时调整，GEMM 的 VME SEU 区间 [18.2, 39.0] 比逐层区间宽得多；若只为按域的总体结论，逐层比较（Fisher）比合计区间更有分辨力。
3. **未保护域占主导**：VME SEU 的 SDC 质量 87%～99% 在 MT 存储，RVV datapath 的 93% 在 VRF，SET 侧在写网络。这些都在本轮延后清单里，FT 覆盖与否不改变它们。
4. **检测与停机分离**：30 个 RS 检测样本满足主机检错上报要求，但都不在观测预算内停机；本实验未评价上报后的系统恢复能力，也没有证据表明触发了标量 trap 或 LSU 死锁。
5. **单一负载、单一形状**：GEMM 的 PE 忙周期占窗口 19%，RVV 的 VEU 活动集中在几个 uop；SDC 率与活动量强相关，换形状需重测。
6. **模型层面的限制**：零延迟 SET 模型、面积正比于故障率的假设、故障时间在窗口内均匀、窗口外（加载与停机后）不计入、SRAM 宏与 ICG 不在「全核标准单元」内。
7. 1 个注入失败、7 个超时、4 个末拍样本、1 个释放未确认样本，均已逐条定位，对结论无影响。
8. 本机仍无 linter（yapf3、buildifier、mdl），新 Python 只做了 `py_compile` 与 Bazel 单测。

#### 9. 第二轮建议（按本轮结果）

**值得加样的层**（只为收紧区间，不改变方向）。三类数字分开陈述，不要混用：

- **已观测**：本轮实际的 k/n 及其双侧 95% Clopper–Pearson 区间。
- **情景**：已有样本 + 假设的追加样本得到**最终 k/n**，区间一律按这个最终 k/n 计算；写法为「已有 a/n + 追加 b/m → 最终 k/n → 区间」。
- **功效**：给定两个比例、双侧 5% 显著性、80% 把握所需的每侧样本量。

两个比例是否有差异要看相应检验，**不能用区间是否重叠代替**；同理，有限样本里观察不到事件，也**不能证明真实概率严格为零**。

1. `vme_pe` SEU 的 ftprod：已观测 **0/200 → [0, 1.83]%**。情景：0/200 + 200 且仍无 SDC → 0/400 → [0, 0.92]%；0/200 + 400 → 0/600 → [0, 0.61]%；若追加的 400 个里出现 1 个 → **1/600 → [0.004, 0.925]%**。
2. `vme_pe` SEU 的 base：已观测 **13/200 = 6.5% → [3.51, 10.86]%**。情景（按 6.5% 估计）：13/200 + 13/200 → 26/400 → **[4.29, 9.38]%**；26/400 + 26/400 → 52/800 → [4.89, 8.44]%。base 侧当前区间已足以支撑 6.5% 这个量级，加样只用于收紧。
3. `vme_rs` SEU 的 ftprod：已观测 **1/200 → [0.01, 2.75]%**。情景（按 0.5% 估计）：2/400 → [0.06, 1.79]%；3/600 → [0.10, 1.45]%；4/800 → [0.14, 1.28]%；6/1200 → [0.18, 1.09]%；8/1600 → [0.22, 0.98]%；10/2000 → [0.24, 0.92]%。**800 个（4/800，上界 1.28%）不足以把上限压到 1% 以内**，要到最终 1 600 个（8/1600，0.98%）才接近。
4. `vme_rs` SET 与 `vme_pe` SET：已观测 base **3/200 = 1.5%**、**1/200 = 0.5%**，ftprod **1/200 = 0.5%**、**0/200**。情景（两侧各 600 个）：base 9/600 → [0.69, 2.83]%、ftprod 3/600 → [0.10, 1.45]%，两组区间**仍然重叠**。功效：1.5% 对 0.5% 在 80% 把握、双侧 5% 下约需每侧 1 550 个，本轮 200 对 200 不足以分辨这种差别；`vme_pe` SET 的已观测 1/200 对 0/200 差别更小，**本轮样本不足以分辨这种低发生率差异，有限样本也不能证明真实概率严格为零**。
5. `ft_self/vme` SEU（100 → 300）：已观测 **4/100 → [1.10, 9.93]%**；情景 12/300 → [2.08, 6.88]%、20/500 → [2.46, 6.11]%，足以支撑「FT 自身引入多少 SDC」这一条。
6. `rvv_vrf` SEU：已观测 base **15/50 = 30% → [17.86, 44.61]%**、ftprod **7/50 = 14% → [5.82, 26.74]%**。功效：两者在 80% 把握、双侧 5% 下每侧约需 105 个（现各 50）。若 VRF 保护（ECC/奇偶）不进入论文范围，不必加样，仅作「未保护域」报告。
7. `rvv_veu` SEU：已观测 **1/200** 与 **2/200**。功效：分辨 0.5% 与 0.1% 约需每侧 2 930 个，单靠加样不划算；更有效的做法是提高 VEU 活动量（更大的形状或多次迭代），让每故障更容易命中活动窗口。

**值得进一步分析（不是加样）**：

1. **上报之后的系统恢复能力**（30/30）：上述样本满足主机检错上报要求；本实验未评价上报后的系统恢复能力。若论文要讨论「检测之后系统如何继续」，需要单独设计实验（复位、看门狗、上层重跑），并先定位窗口结束后核的状态；本轮没有做，也不把观测到的未停机归因于任何具体机制。
2. **奇偶漏检的 2 个 RS SDC**：`u_zvt_rs/entry_count_reg_1_`（err 280）与一个 SET 单元 `U19162`（err 16）。前者有明确原因：`zvt_ft_rs.sv` 的偶校验只覆盖载荷 `issue_data`（`par_syn = gen_par(issue_data) ^ par_mem`），`entry_count` 与 `off` 是独立计数器、不在其中，翻转后既不报奇偶错、也不产生任何上报，直接改变发射条数。后者是 RS 模块自身的组合逻辑（与 3.1 所说「奇偶生成/校验逻辑留在 VME RS 域」同一类）。这两条应并入「RS 奇偶覆盖清单」一起给。
3. **FT 自身的三处 SDC**：done 掩码（已知）、`ft_data_o`（提交数据寄存器）、replay_mem（`rpm_reg`）。后两者不在已延后的「done 掩码保护 + 写校验」条目里，值得单独看是否属于同一类「FT 数据通路未受检」。
4. **MT 存储与 VRF 的保护代价**：本轮给出了它们各自的 SDC 质量（VME SEU 的 87%～99%、RVV 的 93%），第二轮若做保护设计，应先按这两个数估收益。
5. **`rtCmdRs` 的 `rob_tag`**：b2 上两个既未上报、也未在预算内停机，说明 VME 命令队列不在奇偶覆盖内；与第 2 条一起看，可以给出「RS 奇偶覆盖清单」。

#### 10. 证据、复现与推送

- 证据：`test-data/06-m5-r1/`——`manifest.json`（冻结清单）、`models/`（模型快照）、`b1…b4`（`plan/`、`raw/`、`logs/`、`attempts*`、`progress.jsonl`、`segments.jsonl`、`results.csv`、`campaign.json`）、`report/`（`summary.txt/.json`、`strata.csv`、`nonmasked.csv`、`set_samples.csv`）、`repro_check/`（启动前的 20 个复现样本，与正式样本分开）。
- 逐样本可追溯：`report/nonmasked.csv` 的 235 行（165 SDC + 32 corrected + 30 detected + 7 timeout + 1 inject_fail）每行都带 `raw`（该故障的最终记录）与 `log`（该次仿真的完整日志）路径，已核对全部存在。
- 复现命令（内仓根目录）：

```bash
# 清单（种子 701–704，B 档配额）
bazel build //tests/cocotb/fi:fi_m5r1_faults_{vme_gemm,rvv_mm}_{base,ftprod}
# 单个故障 / 整批补跑（可恢复；已完成的 ID 不会重跑）
python3 tests/cocotb/fi/fi_campaign.py \
  --runner <模型>/fi_trial_<wl>_<cfg>_vcs_cocotb_runner.sh \
  --faults <批>/plan/fi_m5r1_faults_<wl>_<cfg>.csv --out <批> --jobs 8 --tmp /dev/shm/fi_work_r1
python3 tests/cocotb/fi/fi_campaign.py ... --collect     # 只从 raw/ 重建 results.csv
# 报表
python3 tests/cocotb/fi/fi_report.py test-data/06-m5-r1/b[1-4]_* --out-dir test-data/06-m5-r1/report
# 进度（只读）
python3 tests/cocotb/fi/fi_progress.py test-data/06-m5-r1
```

- 提交与推送状态：内仓 `b73ac776`（本轮代码），外仓本记录随 `fault-tolerance-v3-plan/` 一起提交。两者均**尚未推送**（内仓分支 `fault-tolerance-v3` 领先 origin 12 个提交，外仓 `main` 领先 4 个）；按既有习惯，等本轮签收后再推。

**通过条件核对**（M5 计划）：两套网表各完成按吞吐确定的样本量 ✓（4 900/4 900）；每域报告分母、样本量与不确定性 ✓（`strata.csv` 每层 planned/attempted/valid 与精确区间，合成为 Šidák 盒）；所有 SDC、检测和超时样本均有原始日志支撑、可单独复现 ✓（`nonmasked.csv` 的 235 行全部带 `raw`/`log`）。

---

## 已延后的候选（不在 06 范围）

- M6 写入校验与重写（`VME_FT_WCHK_ON`）
- MT 寄存器存储保护（影子奇偶 / 阵列内奇偶 / 运行校验和，R1 面积数据见 04 附录）
- LSU 精确 trap 修复（Lsu.scala，根因见 03 §3.6；卡死场景在注错实验中归类为 hang）
- 看门狗、done 掩码保护
- 永久故障
- Highmem 顶层的完整门级注错
- RVVI 内容对齐

---

## 附：代码入口索引

| 对象 | 路径 |
|---|---|
| VME FT 头文件（宏默认值） | [hdl/verilog/rvv/inc/rvv_backend_vme_ft.svh](hdl/verilog/rvv/inc/rvv_backend_vme_ft.svh) |
| FT 核心逻辑 | [hdl/verilog/rvv/design/Zvt/zvt_ft.sv](hdl/verilog/rvv/design/Zvt/zvt_ft.sv) |
| RS 奇偶保护 | [hdl/verilog/rvv/design/Zvt/zvt_ft_rs.sv](hdl/verilog/rvv/design/Zvt/zvt_ft_rs.sv) |
| PE 交错发射 | [hdl/verilog/rvv/design/Zvt/zvt_pe_array.sv](hdl/verilog/rvv/design/Zvt/zvt_pe_array.sv) |
| RVV FT | [hdl/verilog/rvv/design/rvv_backend_ft.sv](hdl/verilog/rvv/design/rvv_backend_ft.sv) |
| Trap 仲裁 | [hdl/verilog/rvv/design/RvvCore.sv:488](hdl/verilog/rvv/design/RvvCore.sv#L488) |
| FT 错误上报 `err_valid_o`（M1R 后无 trap PC；仿真侧只打印 uop PC） | [hdl/verilog/rvv/design/rvv_backend_ft.sv:372](hdl/verilog/rvv/design/rvv_backend_ft.sv#L372) |
| 标量 FaultManager | [hdl/chisel/src/coralnpu/scalar/FaultManager.scala](hdl/chisel/src/coralnpu/scalar/FaultManager.scala) |
| 主机状态寄存器 | [hdl/chisel/src/coralnpu/CoreTlulCSR.scala:202](hdl/chisel/src/coralnpu/CoreTlulCSR.scala#L202) |
| SRAM 适配（工艺宏分支） | [hdl/verilog/Sram.v](hdl/verilog/Sram.v) |
| 旧综合工程（参考脚本和约束） | `/home/lizeyu/eng/coral/synthesis/VmeCoreMiniAxi_fi/syn/` |
| 本地 SRAM 库 | `/home/tools/tech_lib/tsmc12/mc/tsn12ffcllspsram_20131200_130b/` |
| 本地标准单元库 | `/home/tools/tech_lib/tsmc12/std/tcbn12ffcllbwp6t16p96cpd_120a/`（Verilog：`…_vlg/TSMCHOME/digital/Front_End/verilog/tcbn12ffcllbwp6t16p96cpd_120a/tcbn12ffcllbwp6t16p96cpd.v`；`.db`：`…/NLDM/…/tcbn12ffcllbwp6t16p96cpdffgnp0p88v0c.db`） |
| 冻结网表（本机） | `coralnpu/synthesis/vme_core_mini/tsmc12_ft/runs/{base,ftprod}-b2f62229/`，Bazel 入口 [synthesis/vme_core_mini/tsmc12_ft/BUILD](../coralnpu/synthesis/vme_core_mini/tsmc12_ft/BUILD) |
| 门级仿真 | [tests/cocotb/fi/BUILD](../coralnpu/tests/cocotb/fi/BUILD)、[vme_gls_bench.py](../coralnpu/tests/cocotb/fi/vme_gls_bench.py)（内仓 `4a6afe5b`） |
| 06 M2/M3 证据 | `test-data/06-m2m3-gls-b2f62229/`（不入库，见 `INDEX.txt`） |
| 门级注错框架（M4） | [tests/cocotb/fi/](../coralnpu/tests/cocotb/fi/BUILD)：`fault_sampler.py`、`fi_lib.py`、`fi_classify.py`、`fi_trial.py`、`fi_campaign.py`（内仓 `cc4a6790`） |
| 06 M4 证据 | `test-data/06-m4-fi-cc4a6790/`（不入库，见 `INDEX.txt`） |
| M5 负载与准备（M5-prep） | [tests/cocotb/fi/](../coralnpu/tests/cocotb/fi/BUILD)：`vme_gemm_int8.cc`、`fi_workloads.py`、`fi_workload_scan.py`、`fi_report.py`；`fi_trial.py` 的 `fi_rvv_corrected_test`（内仓 `a2c70151`、`abec2dc5`） |
| 06 M5 准备证据 | `test-data/06-m5-prep/`（不入库，见 `INDEX.txt`） |
| Z01X SET 实验存档（参考） | `/tmp/z01x_set_probe/` |
| 05 结项外仓提交 | `3757e81d`（`fault-tolerance-v3-plan/`） |
| 05 结项内仓提交 | `58325904`（`coralnpu` branch `fault-tolerance-v3`） |
| M0 内仓提交 | `8fee255a`（两处 VCS 修复 + 生产回归目标） |
| 06 生产回归日志 | `test-data/06-prod-regress-58325904/`（不入库，见 `INDEX.txt`） |
