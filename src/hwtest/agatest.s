| AGA + 68020 hardware test: the code of a boot block (make_adf.sh puts it into agatest.adf).
| Kickstart calls it at offset 12; it takes the machine over and never returns.
| - 68020: MULS.L, DIVS.L, the 64-bit MULU.L; a bar at the bottom: green = right, red = wrong
|   (a 68000 traps on the first of them: a guru / reset instead of the picture)
| - AGA: 200 lines of background colour, red = 0..199 in 8-bit steps; each line writes the high
|   nibbles (BPLCON3 LOCT = 0) and then the low nibbles (LOCT = 1) of COLOR00. AGA: one smooth
|   ramp. ECS / OCS (no LOCT): the second write is a plain colour write, a 16-step sawtooth.
| GNU as (m68k-linux-gnu-as -m68020), MIT syntax.

	.text
	.globl	start
start:
	lea	0xdff000,%a5
	move.w	#0x7fff,0x9a(%a5)	| INTENA: all off
	move.w	#0x7fff,0x9c(%a5)	| INTREQ: clear
	move.w	#0x7fff,0x96(%a5)	| DMACON: all off

	| 68020 arithmetic
	moveq	#0,%d7			| 0 = right
	move.l	#123456,%d0
	move.l	#1000,%d1
	muls.l	%d1,%d0			| 123456000
	cmp.l	#123456000,%d0
	bne.s	fail
	divs.l	#7,%d0			| 17636571
	cmp.l	#17636571,%d0
	bne.s	fail
	mulu.l	%d1,%d2:%d0		| 17636571000 = 4 * 2^32 + 456701816
	cmp.l	#4,%d2
	bne.s	fail
	cmp.l	#456701816,%d0
	beq.s	built
fail:	moveq	#1,%d7
built:
	| copper list at 0x180000 (chip RAM 2M), clear of the boot block buffer
	lea	0x180000,%a0
	move.l	%a0,%a1
	move.l	#0x01000201,(%a0)+	| BPLCON0: no bitplanes, colour, ECSENA
	move.l	#0x01fc0000,(%a0)+	| FMODE 0
	moveq	#0,%d0			| line 0..199 = red level
	move.w	#0x2c07,%d1		| WAIT line 0x2c
line:	move.w	%d1,(%a0)+
	move.w	#0xfffe,(%a0)+
	move.l	#0x01060000,(%a0)+	| BPLCON3 LOCT = 0
	move.w	#0x0180,(%a0)+		| COLOR00 = high nibble of red
	move.w	%d0,%d2
	lsr.w	#4,%d2
	lsl.w	#8,%d2
	move.w	%d2,(%a0)+
	move.l	#0x01060200,(%a0)+	| BPLCON3 LOCT = 1
	move.w	#0x0180,(%a0)+		| COLOR00 = low nibble of red
	move.w	%d0,%d2
	and.w	#15,%d2
	lsl.w	#8,%d2
	move.w	%d2,(%a0)+
	add.w	#0x0100,%d1
	addq.w	#1,%d0
	cmp.w	#200,%d0
	bne.s	line

	| the 68020 bar: line 0xf4 to the end of the frame
	move.w	%d1,(%a0)+
	move.w	#0xfffe,(%a0)+
	move.l	#0x01060000,(%a0)+	| LOCT = 0: on AGA the low nibbles follow the high ones
	move.w	#0x0180,(%a0)+
	move.w	#0x00f0,%d2		| green
	tst.w	%d7
	beq.s	1f
	move.w	#0x0f00,%d2		| red
1:	move.w	%d2,(%a0)+
	move.l	#0xfffffffe,(%a0)+	| end

	move.l	%a1,0x80(%a5)		| COP1LC
	move.w	%d0,0x88(%a5)		| COPJMP1
	move.w	#0x8280,0x96(%a5)	| DMACON: SET, DMAEN, COPEN
hang:	bra.s	hang
