
retained-a-next-after-mt4.elf:	file format elf32-littleriscv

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
      3c: 00010737     	lui	a4, 0x10
      40: 01070613     	addi	a2, a4, 0x10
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
      fc: 000107b7     	lui	a5, 0x10
     100: 00010737     	lui	a4, 0x10
     104: 000106b7     	lui	a3, 0x10
     108: 02078793     	addi	a5, a5, 0x20
     10c: 03070713     	addi	a4, a4, 0x30
     110: 04068693     	addi	a3, a3, 0x40
     114: 02060407     	vle8.v	v8, (a2)
     118: 02078507     	vle8.v	v10, (a5)
     11c: 02070607     	vle8.v	v12, (a4)
     120: 02068707     	vle8.v	v14, (a3)
     124: 000116b7     	lui	a3, 0x11
     128: 000117b7     	lui	a5, 0x11
     12c: 00011737     	lui	a4, 0x11
     130: 000115b7     	lui	a1, 0x11
     134: 42068693     	addi	a3, a3, 0x420
     138: 44078793     	addi	a5, a5, 0x440
     13c: 46070713     	addi	a4, a4, 0x460
     140: 48058593     	addi	a1, a1, 0x480
     144: 02068807     	vle8.v	v16, (a3)
     148: 02078907     	vle8.v	v18, (a5)
     14c: 02070a07     	vle8.v	v20, (a4)
     150: 02058b07     	vle8.v	v22, (a1)
     154: 01068793     	addi	a5, a3, 0x10
     158: 20060713     	addi	a4, a2, 0x200
     15c: 39068693     	addi	a3, a3, 0x390
     160: f28800f7     	<unknown>
     164: 02078613     	addi	a2, a5, 0x20
     168: 04078593     	addi	a1, a5, 0x40
     16c: 06078513     	addi	a0, a5, 0x60
     170: 02078007     	vle8.v	v0, (a5)
     174: 02060107     	vle8.v	v2, (a2)
     178: 02058207     	vle8.v	v4, (a1)
     17c: 02050307     	vle8.v	v6, (a0)
     180: 01070613     	addi	a2, a4, 0x10
     184: 02070593     	addi	a1, a4, 0x20
     188: 03070513     	addi	a0, a4, 0x30
     18c: 02070c07     	vle8.v	v24, (a4)
     190: 02060d07     	vle8.v	v26, (a2)
     194: 02058e07     	vle8.v	v28, (a1)
     198: 02050f07     	vle8.v	v30, (a0)
     19c: f28004f7     	<unknown>
     1a0: e4070613     	addi	a2, a4, -0x1c0
     1a4: e5070593     	addi	a1, a4, -0x1b0
     1a8: e6070513     	addi	a0, a4, -0x1a0
     1ac: e7070893     	addi	a7, a4, -0x190
     1b0: 02060407     	vle8.v	v8, (a2)
     1b4: 02058507     	vle8.v	v10, (a1)
     1b8: 02050607     	vle8.v	v12, (a0)
     1bc: 02088707     	vle8.v	v14, (a7)
     1c0: f38808f7     	<unknown>
     1c4: 07078613     	addi	a2, a5, 0x70
     1c8: 09078593     	addi	a1, a5, 0x90
     1cc: 0b078513     	addi	a0, a5, 0xb0
     1d0: 0d078893     	addi	a7, a5, 0xd0
     1d4: 02060807     	vle8.v	v16, (a2)
     1d8: 02058907     	vle8.v	v18, (a1)
     1dc: 02050a07     	vle8.v	v20, (a0)
     1e0: 02088b07     	vle8.v	v22, (a7)
     1e4: f3800cf7     	<unknown>
     1e8: 08078793     	addi	a5, a5, 0x80
     1ec: 04070713     	addi	a4, a4, 0x40
     1f0: f6f698e3     	bne	a3, a5, 0x160 <operator_main+0x140>
     1f4: f28800f7     	<unknown>
     1f8: 000117b7     	lui	a5, 0x11
     1fc: 00011737     	lui	a4, 0x11
     200: 00012637     	lui	a2, 0x12
     204: 7d078793     	addi	a5, a5, 0x7d0
     208: 7f070713     	addi	a4, a4, 0x7f0
     20c: 81060613     	addi	a2, a2, -0x7f0
     210: 02068007     	vle8.v	v0, (a3)
     214: 02078107     	vle8.v	v2, (a5)
     218: 02070207     	vle8.v	v4, (a4)
     21c: 02060307     	vle8.v	v6, (a2)
     220: 000107b7     	lui	a5, 0x10
     224: 00010737     	lui	a4, 0x10
     228: 000106b7     	lui	a3, 0x10
     22c: 00010637     	lui	a2, 0x10
     230: 3d078793     	addi	a5, a5, 0x3d0
     234: 3e070713     	addi	a4, a4, 0x3e0
     238: 3f068693     	addi	a3, a3, 0x3f0
     23c: 40060613     	addi	a2, a2, 0x400
     240: 02078c07     	vle8.v	v24, (a5)
     244: 02070d07     	vle8.v	v26, (a4)
     248: 02068e07     	vle8.v	v28, (a3)
     24c: 02060f07     	vle8.v	v30, (a2)
     250: f28004f7     	<unknown>
     254: f38808f7     	<unknown>
     258: f3800cf7     	<unknown>
     25c: 00004537     	lui	a0, 0x4
     260: 02150513     	addi	a0, a0, 0x21
     264: 0d200593     	li	a1, 0xd2
     268: 84b57057     	<unknown>
     26c: 01000513     	li	a0, 0x10
     270: 880572d7     	<unknown>
     274: 000107b7     	lui	a5, 0x10
     278: 42078793     	addi	a5, a5, 0x420
     27c: 00078693     	mv	a3, a5
     280: 00000713     	li	a4, 0x0
     284: 52e6f027     	<unknown>
     288: 00170713     	addi	a4, a4, 0x1
     28c: 08068693     	addi	a3, a3, 0x80
     290: fea71ae3     	bne	a4, a0, 0x284 <operator_main+0x264>
     294: 04078693     	addi	a3, a5, 0x40
     298: 00000713     	li	a4, 0x0
     29c: 20000537     	lui	a0, 0x20000
     2a0: 01000593     	li	a1, 0x10
     2a4: 00a76633     	or	a2, a4, a0
     2a8: 52c6f027     	<unknown>
     2ac: 00170713     	addi	a4, a4, 0x1
     2b0: 08068693     	addi	a3, a3, 0x80
     2b4: feb718e3     	bne	a4, a1, 0x2a4 <operator_main+0x284>
     2b8: 7ff78693     	addi	a3, a5, 0x7ff
     2bc: 00168693     	addi	a3, a3, 0x1
     2c0: 00000713     	li	a4, 0x0
     2c4: 40000537     	lui	a0, 0x40000
     2c8: 01000593     	li	a1, 0x10
     2cc: 00a76633     	or	a2, a4, a0
     2d0: 52c6f027     	<unknown>
     2d4: 00170713     	addi	a4, a4, 0x1
     2d8: 08068693     	addi	a3, a3, 0x80
     2dc: feb718e3     	bne	a4, a1, 0x2cc <operator_main+0x2ac>
     2e0: 7ff78793     	addi	a5, a5, 0x7ff
     2e4: 04178793     	addi	a5, a5, 0x41
     2e8: 00000713     	li	a4, 0x0
     2ec: 600005b7     	lui	a1, 0x60000
     2f0: 01000613     	li	a2, 0x10
     2f4: 00b766b3     	or	a3, a4, a1
     2f8: 52d7f027     	<unknown>
     2fc: 00170713     	addi	a4, a4, 0x1
     300: 08078793     	addi	a5, a5, 0x80
     304: fec718e3     	bne	a4, a2, 0x2f4 <operator_main+0x2d4>
     308: 0330000f     	fence	rw, rw
     30c: b00027f3     	csrr	a5, mcycle
     310: 00010737     	lui	a4, 0x10
     314: 410787b3     	sub	a5, a5, a6
     318: 40f72823     	sw	a5, 0x410(a4)
     31c: 00008067     	ret
