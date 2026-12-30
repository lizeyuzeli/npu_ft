#!/usr/bin/env bash
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
: "${CORALNPU_ROOT:?set CORALNPU_ROOT to your CoralNPU source checkout}"
repo=$(realpath "$CORALNPU_ROOT")
: "${VME_PYTHON:=python3}"
mode=${1:?choose ft_off or ft_on}
out=${2:?give an independent model directory}
flags=()
case "$mode" in
  ft_off) ;;
  ft_on) flags=(+define+VME_FT_ON +define+VME_FT_RSPAR_ON +define+RVV_FT_ON +define+VME_FT_INJECT_ON) ;;
  *) echo "Unknown mode $mode" >&2; exit 2 ;;
esac

mkdir -p "$out"
cd "$out"
gzip -dc "$here/rtl/VmeCoreMiniAxi.sv.gz" > VmeCoreMiniAxi.sv
library=$("$VME_PYTHON" -c 'from cocotb_tools.config import lib_name_path; print(lib_name_path("vpi", "vcs"))')
vcs -full64 -sverilog -timescale=1ns/1ps -kdb -debug_access+all +acc+3 +vpi+1 -j1 \
  -load "$library" +define+USE_GENERIC +define+TB_SUPPORT +define+ZVE32F_ON +define+VLEN_128 \
  +define+ZVT_ON +define+ZVTBF16FMM_ON +define+ZVTI16I32MM_ON +define+RTBUF_DEPTH=32 \
  "${flags[@]}" +incdir+"$repo/hdl/verilog" -CFLAGS "-I$here/rtl" -LDFLAGS "-rdynamic" \
  -top VmeCoreMiniAxi -top vme_fsdb_dump VmeCoreMiniAxi.sv "$here/rtl/dump.sv" \
  "$here/rtl/sram_backdoor.cc" -o simv > vcs-compile.log 2>&1
