#!/usr/bin/env bash
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
: "${CORALNPU_ROOT:?set CORALNPU_ROOT to your CoralNPU source checkout}"
: "${VME_CXX:=riscv32-unknown-elf-g++}"
: "${VME_OBJDUMP:=llvm-objdump}"
out=${1:?give an independent output directory}
mkdir -p "$out"
out=$(realpath "$out")

for name in original-scheduled mt4-before-lower-a next-a-before-mt8 retained-a-next-after-mt4 a3-b2; do
  "$VME_CXX" -march=rv32im_zicsr_zve32x -mabi=ilp32 -O2 -fno-tree-vectorize \
    -ffreestanding -msmall-data-limit=0 -ffunction-sections -fdata-sections \
    -I"$CORALNPU_ROOT" -nostdlib -Wl,--no-relax,--gc-sections,-T,"$here/kernels/link.ld" \
    "$here/kernels/start.S" "$here/kernels/$name.cc" -o "$out/$name.elf"
  (cd "$out" && "$VME_OBJDUMP" -d "$name.elf") > "$out/$name.asm"
done
