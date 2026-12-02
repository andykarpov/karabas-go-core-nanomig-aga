| AGA 8 bitplane hardware test: the code of a boot block (make_adf.sh bpl8test).
| One lores screen, 8 bitplanes, 256 colours of the 24-bit palette (BANK + LOCT), in 8 zones of
| 32 lines. Zone z shows colour indices (z & 3) * 64 + 0..63, one pixel each, repeated every
| 64 pixels (each bitplane of a zone is one 64-bit pattern, so a fetch of any width shows it).
| Zones 0-3 (top half) are fetched with FMODE 0, zones 4-7 (bottom half) with FMODE 3: the two
| halves must look the same.
| Colour i: R = G = i, B = 255 - i. So each zone is a ramp from blue-ish to yellow-ish, 64 steps,
| the zones getting brighter from top to bottom (indices 0-63, 64-127, 128-191, 192-255).
| A dead bitplane 7 or 8 makes zones look like others; a wrong FMODE 3 fetch breaks the bottom half.
| FMODE 3 runs with DDFSTOP 0xb8 (320 pixels): with 0xd0 the sixth 64-bit fetch takes the slots at
| the end of the line, the copper missed WAIT 0xffdf (Mini G 26120203) and zone 7 never started.
| What a real Agnus does there is not known; programs use an early DDFSTOP with FMODE 3.
| Passed on Mini G (26120203, 2026-12-03): all 8 zones right (bpl8test_aga.jpg).
| GNU as (m68k-linux-gnu-as -m68020), MIT syntax.

	.text
	.globl	start
start:
	lea	0xdff000,%a5
	move.w	#0x7fff,0x9a(%a5)	| INTENA: all off
	move.w	#0x7fff,0x9c(%a5)	| INTREQ: clear
	move.w	#0x7fff,0x96(%a5)	| DMACON: all off

	| bitplane buffers: 0x100000 + ((band * 8 + plane) << 11), 2 KB each, filled with the
	| 64-bit pattern of the plane: pixel px (msb first) = bit <plane> of band * 64 + px
	moveq	#0,%d7			| band 0..3
band:	moveq	#0,%d6			| plane 0..7
plane:	moveq	#0,%d2
	moveq	#0,%d3
	moveq	#0,%d5			| px 0..63
px:	move.l	%d7,%d0
	lsl.l	#6,%d0
	or.l	%d5,%d0			| index
	lsr.l	%d6,%d0
	lsr.l	#1,%d0			| bit <plane> into X
	cmp.w	#32,%d5
	bge.s	px_lo
	roxl.l	#1,%d2
	bra.s	px_nx
px_lo:	roxl.l	#1,%d3
px_nx:	addq.w	#1,%d5
	cmp.w	#64,%d5
	blt.s	px
	move.l	%d7,%d0
	lsl.l	#3,%d0
	add.l	%d6,%d0
	moveq	#11,%d1
	lsl.l	%d1,%d0
	add.l	#0x100000,%d0
	move.l	%d0,%a0
	move.w	#255,%d1		| 2 KB = 256 x 8 bytes
fill:	move.l	%d2,(%a0)+
	move.l	%d3,(%a0)+
	dbf	%d1,fill
	addq.w	#1,%d6
	cmp.w	#8,%d6
	blt.s	plane
	addq.w	#1,%d7
	cmp.w	#4,%d7
	blt.s	band

	| the copper list at 0x180000: the fixed part
	lea	0x180000,%a0
	move.l	%a0,%a1
	lea	clist(%pc),%a2
	moveq	#(clist_end-clist)/4-1,%d0
copy:	move.l	(%a2)+,(%a0)+
	dbf	%d0,copy

	| the palette: per bank the high nibbles (LOCT 0), then the low nibbles (LOCT 1)
	moveq	#0,%d7			| bank 0..7
bank:	move.w	%d7,%d0
	ror.w	#3,%d0			| BANK in BPLCON3 bits 15-13
	move.w	#0x0106,(%a0)+
	move.w	%d0,(%a0)+
	moveq	#0,%d6
hi:	bsr.w	creg
	move.w	%d4,%d0
	lsr.w	#4,%d0			| i >> 4
	move.w	%d0,%d1
	lsl.w	#8,%d1
	lsl.w	#4,%d0
	or.w	%d0,%d1			| R, G
	move.w	#255,%d0
	sub.w	%d4,%d0
	lsr.w	#4,%d0
	or.w	%d0,%d1			| B
	move.w	%d1,(%a0)+
	addq.w	#1,%d6
	cmp.w	#32,%d6
	blt.s	hi
	move.w	%d7,%d0
	ror.w	#3,%d0
	or.w	#0x0200,%d0		| LOCT
	move.w	#0x0106,(%a0)+
	move.w	%d0,(%a0)+
	moveq	#0,%d6
lo:	bsr.w	creg
	move.w	%d4,%d0
	and.w	#15,%d0
	move.w	%d0,%d1
	lsl.w	#8,%d1
	lsl.w	#4,%d0
	or.w	%d0,%d1
	move.w	#255,%d0
	sub.w	%d4,%d0
	and.w	#15,%d0
	or.w	%d0,%d1
	move.w	%d1,(%a0)+
	addq.w	#1,%d6
	cmp.w	#32,%d6
	blt.s	lo
	addq.w	#1,%d7
	cmp.w	#8,%d7
	blt.s	bank
	move.l	#0x01060000,(%a0)+	| BPLCON3: bank 0, LOCT 0

	| 8 zones of 32 lines: wait for the end of the line before, FMODE 3 from zone 4, pointers
	moveq	#0,%d7			| zone 0..7
zone:	move.w	%d7,%d0
	lsl.w	#5,%d0
	add.w	#0x2b,%d0		| the line before the zone
	cmp.w	#0x100,%d0
	blt.s	nowrap
	move.l	#0xffdffffe,(%a0)+	| past line 255
nowrap:	and.w	#0xff,%d0
	lsl.w	#8,%d0
	or.w	#0xdf,%d0
	move.w	%d0,(%a0)+
	move.w	#0xfffe,(%a0)+
	cmp.w	#4,%d7
	bne.s	nofm
	move.l	#0x01fc0003,(%a0)+	| FMODE: 64-bit bitplane fetch
	move.l	#0x009400b8,(%a0)+	| DDFSTOP 0xb8: 5 units of 64 bits per line (see the header)
nofm:	moveq	#0,%d6
ptr:	move.w	%d6,%d0
	lsl.w	#2,%d0
	add.w	#0xe0,%d0		| BPLxPTH
	move.w	%d0,(%a0)+
	move.w	#0x0010,(%a0)+
	addq.w	#2,%d0			| BPLxPTL
	move.w	%d0,(%a0)+
	move.w	%d7,%d0
	and.w	#3,%d0
	lsl.w	#3,%d0
	add.w	%d6,%d0
	moveq	#11,%d1
	lsl.w	%d1,%d0
	move.w	%d0,(%a0)+
	addq.w	#1,%d6
	cmp.w	#8,%d6
	blt.s	ptr
	addq.w	#1,%d7
	cmp.w	#8,%d7
	blt.s	zone
	move.l	#0xfffffffe,(%a0)+

	move.l	%a1,0x80(%a5)		| COP1LC
	move.w	%d0,0x88(%a5)		| COPJMP1
	move.w	#0x8380,0x96(%a5)	| DMACON: SET, DMAEN, BPLEN, COPEN
hang:	bra.s	hang

| colour register of entry d6 to the list, d4 = bank * 32 + d6
creg:	move.w	%d6,%d0
	add.w	%d0,%d0
	add.w	#0x180,%d0
	move.w	%d0,(%a0)+
	move.w	%d7,%d4
	lsl.w	#5,%d4
	add.w	%d6,%d4
	rts

	.balign	4
clist:
	.long	0x01000211		| BPLCON0: 8 bitplanes (BPU3), colour, ECSENA
	.long	0x01020000		| BPLCON1
	.long	0x01040000		| BPLCON2
	.long	0x010c0011		| BPLCON4: default sprite banks, no BPLAM xor
	.long	0x01080000		| BPL1MOD
	.long	0x010a0000		| BPL2MOD
	.long	0x008e2c81		| DIWSTRT
	.long	0x00902cc1		| DIWSTOP
	.long	0x00920038		| DDFSTRT
	.long	0x009400d0		| DDFSTOP
	.long	0x01fc0000		| FMODE 0
clist_end:
