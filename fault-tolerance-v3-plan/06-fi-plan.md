# 06 · 门级注错与 FT 软件接口

> 本阶段目标：在综合得到的 TSMC12 门级网表上，完成可复现的 VCS 门级注错流程，
> 拿到代表性算子的无 FT / 生产 FT 对照覆盖率数据，
> 并补齐主机可见的 FT 失败原因上报。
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

## 里程碑概览

| 里程碑 | 简述 | 前置 | 状态 |
|---|---|---|---|
| M0 | 05 RTL 收尾：VCS 修复 + 生产回归 | — | ✅ `8fee255a` |
| M1 | `ft_cause` 软件接口 + 验收 | M0 | ✅ `4a4f1c8f`（接口沿用，验收由 M1R 取代） |
| M1R | 不可纠正错误只上报：删除 FT trap 注入路径 | M1 | ✅ `cc975023` |
| M1R-2 | 同拍耗尽修复 + 主机轮询验收 | M1R | ✅ `8299339d`、`c1f66512` |
| M2 | 综合与本地工艺适配 | M1R | 🔧 待综合（RTL 预检 `c1f66512`，目录更名 `b2f62229`） |
| M3 | 网表冻结：时序检查 + RS 奇偶功能验收 | M2 | |
| M4 | 注错框架试点（VME INT8 matmul） | M3 | |
| M5 | 正式注错实验 | M4 | |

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


### M2 实施记录（进行中，2026-11-30）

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

**待执行**：用户在独立终端运行两套完整综合（每套约 6 小时）。M1R（`cc975023`）与 M1R 第 2 轮（`8299339d`、`c1f66512`）改动了 FT 的 trap 路径、RS 存储和 RVV 耗尽处理，综合输入已变；`c1f66512` 上 base、ftprod 的 `ELAB_ONLY=1` 预检均通过（见 M1R 第 2 轮）。内仓 `b2f62229` 将综合入口统一为 `synthesis/vme_core_mini/tsmc12_ft/`，沿用上述预检的 RTL 和脚本。完整综合从该目录运行 `./run_dc.sh base` 与 `./run_dc.sh ftprod`。完成后补面积、WNS 和关键路径，再在网表上跑轻量读写套件。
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

第 4 项（负载 tag 位翻转 → 主机读到 11）是后续门级验收，本轮只是定义，**没有通过**。

冻结后，RTL 不再为注错数据修改；只有签收阶段发现的结构性问题才重开。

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

**主负载（VME）：** VME INT8 GEMM，以 `vme_matmul_test.cc` 为基础；形状按内存映射（DTCM）和 M4 实测吞吐确定。先在普通 `VmeCoreMiniAxi` 顶层开发。

**对照负载（RVV）：** 官方 `rvv_ml_ops_cocotb_test` 中的 INT8 matmul，在 VmeCoreMiniAxi 上运行。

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

主机检测与超时可同时发生（FT trap 后 LSU 卡死是已知边界），原始记录保留两个标志，报表单列「检测且超时」，不并入 SDC。「已证实的纠正」须有可观测的纠正事件；基线网表没有这类事件，屏蔽和纠正不混报。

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
| FT trap PC（TB_SUPPORT 分支） | [hdl/verilog/rvv/design/rvv_backend_ft.sv:378](hdl/verilog/rvv/design/rvv_backend_ft.sv#L378) |
| 标量 FaultManager | [hdl/chisel/src/coralnpu/scalar/FaultManager.scala](hdl/chisel/src/coralnpu/scalar/FaultManager.scala) |
| 主机状态寄存器 | [hdl/chisel/src/coralnpu/CoreTlulCSR.scala:202](hdl/chisel/src/coralnpu/CoreTlulCSR.scala#L202) |
| SRAM 适配（工艺宏分支） | [hdl/verilog/Sram.v](hdl/verilog/Sram.v) |
| 旧综合工程（参考脚本和约束） | `/home/lizeyu/eng/coral/synthesis/VmeCoreMiniAxi_fi/syn/` |
| 本地 SRAM 库 | `/home/tools/tech_lib/tsmc12/mc/tsn12ffcllspsram_20131200_130b/` |
| 本地标准单元库 | `/home/tools/tech_lib/tsmc12/`（VCS 模型和 Liberty 路径待综合阶段核实） |
| Z01X SET 实验存档（参考） | `/tmp/z01x_set_probe/` |
| 05 结项外仓提交 | `3757e81d`（`fault-tolerance-v3-plan/`） |
| 05 结项内仓提交 | `58325904`（`coralnpu` branch `fault-tolerance-v3`） |
| M0 内仓提交 | `8fee255a`（两处 VCS 修复 + 生产回归目标） |
| 06 生产回归日志 | `test-data/06-prod-regress-58325904/`（不入库，见 `INDEX.txt`） |
