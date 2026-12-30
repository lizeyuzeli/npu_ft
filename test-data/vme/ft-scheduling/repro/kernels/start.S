.section .text.start,"ax"
.globl _start
_start:
  li sp, 0x18000
  li t0, 0x6600
  csrs mstatus, t0
  call operator_main
  .word 0x08000073
1: j 1b
