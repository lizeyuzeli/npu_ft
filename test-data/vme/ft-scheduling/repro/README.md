# 复现与来源

正式归档的工作目录是 `test-data/vme/ft-scheduling/`。仿真输出放到独立目录。使用本机已有的 CoralNPU、RISC-V GCC、Python/cocotb、VCS 和 Verdi 环境。VCS 阶段与其它本地实验按现有锁串行执行。

## 编译和运行

在本目录运行下列命令。环境中的 CoralFlow 依赖及其 runfiles 使用机器已有配置。某些缓存布局还需把 `third_party/python_runfiles_fix` 放进 `PYTHONPATH`。

```bash
export CORALNPU_ROOT=/path/to/coralnpu
export VME_CXX=/path/to/riscv32-unknown-elf-g++
export VME_OBJDUMP=/path/to/llvm-objdump
export VME_PYTHON=/path/to/python3
export PYTHONPATH="$PWD:$CORALNPU_ROOT:${PYTHONPATH:-}"
export LD_LIBRARY_PATH="$("$VME_PYTHON" -m cocotb_tools.config --lib-dir):${LD_LIBRARY_PATH:-}"
work=$(mktemp -d)

./build-kernels.sh "$work/elf"
"$VME_PYTHON" verify-kernels.py "$work/elf"

./build-model.sh ft_off "$work/ft-off-model"
./build-model.sh ft_on "$work/ft-on-model"
for mode in ft-off ft-on; do
  "$VME_PYTHON" run.py "$work/$mode-model" "$work/elf" "$work/$mode-run" \
    original-scheduled:31 original-scheduled:32 \
    mt4-before-lower-a:31 next-a-before-mt8:31 \
    retained-a-next-after-mt4:27 retained-a-next-after-mt4:28 \
    a3-b2:16 a3-b2:25 a3-b2:26 a3-b2:27
done
```

输出包括 `results.json`、各用例的 `enq-*.csv` 和 `gemm-k32.fsdb`。一次运行中的多用例共享该 FSDB，用 `results.json` 的 `begin_ps` / `end_ps` 分段。每个用例逐元素验证 A 打包和 GEMM 结果。物理深度是 32，参数是该模型的可见退休名额。

## 核对与波形

- [provenance.json](provenance.json)中的 ELF 整文件哈希来自当时实测文件。`verify-kernels.py` 核对入口点和全部 PT_LOAD 段。不同目录或源文件名可能改变 ELF 的调试和符号文件信息。重建的五个测试 ELF 的加载内容已和实测文件逐段核对。
- [rtl/VmeCoreMiniAxi.sv.gz](rtl/VmeCoreMiniAxi.sv.gz)是用于主要扫描的 32 项 VCS 模型的实际 SystemVerilog 编译输入。它已经包含可见名额补丁和完成链实验开关，主实验强制 `exp_retire_speed=0`。FT-on 编译保留注错支持，性能测试没有传入注错参数。归档保留拼接后的输入，以便重编同一个模型。现有产物无法从现有产物逐一追溯当时所有手写 SV 和 Chisel 的源提交。当前 CoralNPU checkout 提交号不作为这些历史波形的编译来源。
- `wave_report.py` 可从重跑或已有 FSDB 导出逐拍信号。用 `--origin-ps` 指定该用例 `k=20` 的 `mt0` 原件首拍时间。31/32 原调度的历史时间点列在来源清单里。例如选中 FT-on 用例后传入 `--ft-on --first-cycle -12 --last-cycle 55`。采样值保留二进制信号原样。
- `python3 render-timeline.py /tmp/vme-timeline.html` 用归档的定稿数据重建同一份 HTML。新的 FSDB 可用 `wave_report.py` 导出片段。冻结的 HTML 数据对应历史用例，不会自动切到新运行。归档没有收录全部候选 ELF、仿真二进制和原始 FSDB。

工具版本以来源清单为准。旧式交错、提前完成回传和物理 16 项的 Verilator 结果作为历史对照保存，以上 VCS runner 复现的是主要 32 项物理模型上的可见名额实验。
