| AGA wide fetch (FMODE 3) hardware test: the code of a boot block (make_adf.sh fmodetest).
| One lores bitplane fetched 64 bits at a time; every 64-bit group of the bitplane is the
| same four words: 0xFF00 0x0F0F 0x3333 0x5555, so each 64 pixels show
|   8 on 8 off | 4 on 4 off x2 | 2 on 2 off x4 | 1 on 1 off x8   (white on black)
| Words 1-3 come from chip48 (the sram sequencer of the top): wrong ones show up as black or
| as another pattern in the last three quarters of each group.
| GNU as (m68k-linux-gnu-as -m68020), MIT syntax.

	.text
	.globl	start
start:
	lea	0xdff000,%a5
	move.w	#0x7fff,0x9a(%a5)	| INTENA: all off
	move.w	#0x7fff,0x9c(%a5)	| INTREQ: clear
	move.w	#0x7fff,0x96(%a5)	| DMACON: all off

	| the bitplane at 0x100000: 16 KB of the 8-byte group
	lea	0x100000,%a0
	move.w	#2047,%d0
fill:	move.l	#0xff000f0f,(%a0)+
	move.l	#0x33335555,(%a0)+
	dbf	%d0,fill

	| the copper list at 0x180000
	lea	0x180000,%a0
	move.l	%a0,%a1
	lea	clist(%pc),%a2
	moveq	#(clist_end-clist)/4-1,%d0
copy:	move.l	(%a2)+,(%a0)+
	dbf	%d0,copy

	move.l	%a1,0x80(%a5)		| COP1LC
	move.w	%d0,0x88(%a5)		| COPJMP1
	move.w	#0x8380,0x96(%a5)	| DMACON: SET, DMAEN, BPLEN, COPEN
hang:	bra.s	hang

	.balign	4
clist:
	.long	0x01001201		| BPLCON0: 1 bitplane, colour, ECSENA
	.long	0x01020000		| BPLCON1
	.long	0x01040000		| BPLCON2
	.long	0x01060000		| BPLCON3
	.long	0x01080000		| BPL1MOD
	.long	0x010a0000		| BPL2MOD
	.long	0x008e2c81		| DIWSTRT
	.long	0x00902cc1		| DIWSTOP
	.long	0x00920038		| DDFSTRT
	.long	0x009400d0		| DDFSTOP
	.long	0x01fc0003		| FMODE: 64-bit bitplane fetch
	.long	0x00e00010		| BPL1PTH = 0x10
	.long	0x00e20000		| BPL1PTL = 0x0000
	.long	0x01800000		| COLOR00 black
	.long	0x01820fff		| COLOR01 white
	.long	0xfffffffe		| end
clist_end:
