
original-scheduled.elf:	file format elf32-littleriscv

Disassembly of section .text:

00000000 <_start>:
       0: 00018137     	lui	sp, 0x18
       4: 000062b7     	lui	t0, 0x6
       8: 60028293     	addi	t0, t0, 0x600
       c: 3002a073     	csrs	mstatus, t0
      10: 00000097     	auipc	ra, 0x0
      14: 010080e7     	jalr	0x10(ra) <operator_main>
      18: 08000073     	<unknown>
      1c: 0000006f     	j	0x1c <_start+0x1c>

00000020 <operator_main>:
      20: b0002873     	csrr	a6, mcycle
      24: 00004537     	lui	a0, 0x4
      28: 02150513     	addi	a0, a0, 0x21
      2c: 0c000593     	li	a1, 0xc0
      30: 84b57057     	<unknown>
      34: 01000513     	li	a0, 0x10
      38: 880572d7     	<unknown>
      3c: 00010637     	lui	a2, 0x10
      40: 01060613     	addi	a2, a2, 0x10
      44: 00012e37     	lui	t3, 0x12
      48: 00060e93     	mv	t4, a2
      4c: 820e0e13     	addi	t3, t3, -0x7e0
      50: 00000f13     	li	t5, 0x0
      54: 010005b7     	lui	a1, 0x1000
      58: 000e8893     	mv	a7, t4
      5c: 00000313     	li	t1, 0x0
      60: 01c30733     	add	a4, t1, t3
      64: 00000793     	li	a5, 0x0
      68: 12f77007     	<unknown>
      6c: 00178793     	addi	a5, a5, 0x1
      70: 02070713     	addi	a4, a4, 0x20
      74: fea79ae3     	bne	a5, a0, 0x68 <operator_main+0x48>
      78: 00088713     	mv	a4, a7
      7c: 00000793     	li	a5, 0x0
      80: 00b7e6b3     	or	a3, a5, a1
      84: 12d77027     	<unknown>
      88: 00178793     	addi	a5, a5, 0x1
      8c: 01070713     	addi	a4, a4, 0x10
      90: fea798e3     	bne	a5, a0, 0x80 <operator_main+0x60>
      94: 10088893     	addi	a7, a7, 0x100
      98: 00031663     	bnez	t1, 0xa4 <operator_main+0x84>
      9c: 00050313     	mv	t1, a0
      a0: fc1ff06f     	j	0x60 <operator_main+0x40>
      a4: 200e8e93     	addi	t4, t4, 0x200
      a8: 200e0e13     	addi	t3, t3, 0x200
      ac: 000f1663     	bnez	t5, 0xb8 <operator_main+0x98>
      b0: 00050f13     	mv	t5, a0
      b4: fa5ff06f     	j	0x58 <operator_main+0x38>
      b8: 0330000f     	fence	rw, rw
      bc: 00004537     	lui	a0, 0x4
      c0: 02150513     	addi	a0, a0, 0x21
      c4: 0d200593     	li	a1, 0xd2
      c8: 84b57057     	<unknown>
      cc: 00078513     	mv	a0, a5
      d0: 880572d7     	<unknown>
      d4: 43e06057     	<unknown>
      d8: 43e06457     	<unknown>
      dc: 43e06857     	<unknown>
      e0: 43e06c57     	<unknown>
      e4: 00004537     	lui	a0, 0x4
      e8: 08350513     	addi	a0, a0, 0x83
      ec: 1c000593     	li	a1, 0x1c0
      f0: 84b57057     	<unknown>
      f4: 00078513     	mv	a0, a5
      f8: 880572d7     	<unknown>
      fc: 000117b7     	lui	a5, 0x11
     100: 20060893     	addi	a7, a2, 0x200
     104: 42078793     	addi	a5, a5, 0x420
     108: 01060713     	addi	a4, a2, 0x10
     10c: 02060693     	addi	a3, a2, 0x20
     110: 03060593     	addi	a1, a2, 0x30
     114: 02060407     	vle8.v	v8, (a2)
     118: 02070507     	vle8.v	v10, (a4)
     11c: 02068607     	vle8.v	v12, (a3)
     120: 02058707     	vle8.v	v14, (a1)
     124: 02078713     	addi	a4, a5, 0x20
     128: 04078693     	addi	a3, a5, 0x40
     12c: 06078593     	addi	a1, a5, 0x60
     130: 02078807     	vle8.v	v16, (a5)
     134: 02070907     	vle8.v	v18, (a4)
     138: 02068a07     	vle8.v	v20, (a3)
     13c: 02058b07     	vle8.v	v22, (a1)
     140: f28800f7     	<unknown>
     144: 01078713     	addi	a4, a5, 0x10
     148: 03078693     	addi	a3, a5, 0x30
     14c: 05078593     	addi	a1, a5, 0x50
     150: 07078513     	addi	a0, a5, 0x70
     154: 02070007     	vle8.v	v0, (a4)
     158: 02068107     	vle8.v	v2, (a3)
     15c: 02058207     	vle8.v	v4, (a1)
     160: 02050307     	vle8.v	v6, (a0)
     164: 20060713     	addi	a4, a2, 0x200
     168: 21060693     	addi	a3, a2, 0x210
     16c: 22060593     	addi	a1, a2, 0x220
     170: 23060513     	addi	a0, a2, 0x230
     174: 02070c07     	vle8.v	v24, (a4)
     178: 02068d07     	vle8.v	v26, (a3)
     17c: 02058e07     	vle8.v	v28, (a1)
     180: 02050f07     	vle8.v	v30, (a0)
     184: f28004f7     	<unknown>
     188: f38808f7     	<unknown>
     18c: f3800cf7     	<unknown>
     190: 04060613     	addi	a2, a2, 0x40
     194: 08078793     	addi	a5, a5, 0x80
     198: f71618e3     	bne	a2, a7, 0x108 <operator_main+0xe8>
     19c: 00004537     	lui	a0, 0x4
     1a0: 02150513     	addi	a0, a0, 0x21
     1a4: 0d200593     	li	a1, 0xd2
     1a8: 84b57057     	<unknown>
     1ac: 01000513     	li	a0, 0x10
     1b0: 880572d7     	<unknown>
     1b4: 000107b7     	lui	a5, 0x10
     1b8: 42078793     	addi	a5, a5, 0x420
     1bc: 00078693     	mv	a3, a5
     1c0: 00000713     	li	a4, 0x0
     1c4: 52e6f027     	<unknown>
     1c8: 00170713     	addi	a4, a4, 0x1
     1cc: 08068693     	addi	a3, a3, 0x80
     1d0: fea71ae3     	bne	a4, a0, 0x1c4 <operator_main+0x1a4>
     1d4: 04078693     	addi	a3, a5, 0x40
     1d8: 00000713     	li	a4, 0x0
     1dc: 20000537     	lui	a0, 0x20000
     1e0: 01000593     	li	a1, 0x10
     1e4: 00a76633     	or	a2, a4, a0
     1e8: 52c6f027     	<unknown>
     1ec: 00170713     	addi	a4, a4, 0x1
     1f0: 08068693     	addi	a3, a3, 0x80
     1f4: feb718e3     	bne	a4, a1, 0x1e4 <operator_main+0x1c4>
     1f8: 7ff78693     	addi	a3, a5, 0x7ff
     1fc: 00168693     	addi	a3, a3, 0x1
     200: 00000713     	li	a4, 0x0
     204: 40000537     	lui	a0, 0x40000
     208: 01000593     	li	a1, 0x10
     20c: 00a76633     	or	a2, a4, a0
     210: 52c6f027     	<unknown>
     214: 00170713     	addi	a4, a4, 0x1
     218: 08068693     	addi	a3, a3, 0x80
     21c: feb718e3     	bne	a4, a1, 0x20c <operator_main+0x1ec>
     220: 7ff78793     	addi	a5, a5, 0x7ff
     224: 04178793     	addi	a5, a5, 0x41
     228: 00000713     	li	a4, 0x0
     22c: 600005b7     	lui	a1, 0x60000
     230: 01000613     	li	a2, 0x10
     234: 00b766b3     	or	a3, a4, a1
     238: 52d7f027     	<unknown>
     23c: 00170713     	addi	a4, a4, 0x1
     240: 08078793     	addi	a5, a5, 0x80
     244: fec718e3     	bne	a4, a2, 0x234 <operator_main+0x214>
     248: 0330000f     	fence	rw, rw
     24c: b00027f3     	csrr	a5, mcycle
     250: 00010737     	lui	a4, 0x10
     254: 410787b3     	sub	a5, a5, a6
     258: 40f72823     	sw	a5, 0x410(a4)
     25c: 00008067     	ret
