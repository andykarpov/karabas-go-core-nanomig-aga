| AGA 64-bit sprites (FMODE SPR32 + SPAGEM = 3) hardware test: a program (make_exe.sh spr64test)
| or a boot block (make_adf.sh spr64test). It takes the machine over and shows sprite 0, 64 pixels
| wide and 48 lines high, on black over one empty bitplane. Its four 16-pixel words, left to right:
|   1 red             (DATA FFFF, DATB 0000)
|   2 red / black     (DATA F0F0: 4-pixel stripes)
|   3 yellow, green   (DATA FF00, DATB FFFF: 8 pixels each)
|   4 yellow / green  (DATA AAAA, DATB FFFF: 1-pixel stripes)
| Without the 64-bit sprites only word 1 (or words 1-2, 32 bits) is shown.
| GNU as (m68k-linux-gnu-as -m68020), MIT syntax.

	.text
	.globl	start
start:
	lea	0xdff000,%a5
	move.w	#0x7fff,0x9a(%a5)	| INTENA: all off
	move.w	#0x7fff,0x9c(%a5)	| INTREQ: clear
	move.w	#0x7fff,0x96(%a5)	| DMACON: all off

	| the bitplane at 0x110000 (40 x 256 bytes) and the null sprite at 0x120000: zero
	lea	0x110000,%a0
	move.w	#2560-1,%d0
1:	clr.l	(%a0)+
	dbra	%d0,1b
	lea	0x120000,%a0
	moveq	#8-1,%d0
2:	clr.l	(%a0)+
	dbra	%d0,2b

	| sprite 0 at 0x120100 (64-bit aligned): POS, 3 pad words, CTL, 3 pad words, 48 lines of
	| DATA (4 words) + DATB (4 words), then 16 bytes of zero
	lea	0x120100,%a0
	move.l	#0x60500000,(%a0)+	| POS: VSTART 0x60, HSTART 0xa0
	clr.l	(%a0)+
	move.l	#0x90000000,(%a0)+	| CTL: VSTOP 0x90
	clr.l	(%a0)+
	moveq	#48-1,%d0
3:	move.l	#0xfffff0f0,(%a0)+	| DATA words 1, 2
	move.l	#0xff00aaaa,(%a0)+	| DATA words 3, 4
	move.l	#0x00000000,(%a0)+	| DATB words 1, 2
	move.l	#0xffffffff,(%a0)+	| DATB words 3, 4
	dbra	%d0,3b
	clr.l	(%a0)+
	clr.l	(%a0)+
	clr.l	(%a0)+
	clr.l	(%a0)+

	| copper list at 0x130000
	lea	0x130000,%a0
	move.l	%a0,%a1
	lea	coplist(%pc),%a2
4:	move.l	(%a2)+,%d0
	move.l	%d0,(%a0)+
	cmp.l	#0xfffffffe,%d0
	bne.s	4b

	move.l	%a1,0x80(%a5)		| COP1LC
	move.w	%d0,0x88(%a5)		| COPJMP1
	move.w	#0x83a0,0x96(%a5)	| DMACON: SET, DMAEN, BPLEN, COPEN, SPREN
hang:	bra.s	hang

	.align	2
coplist:
	.long	0x01001200		| BPLCON0: 1 plane, colour
	.long	0x01020000		| BPLCON1
	.long	0x01040024		| BPLCON2: sprites in front
	.long	0x01060c00		| BPLCON3
	.long	0x010c0011		| BPLCON4: sprite colours 16-31
	.long	0x01fc000c		| FMODE: sprites 64 bits, bitplanes 16
	.long	0x008e2c81		| DIWSTRT
	.long	0x00902cc1		| DIWSTOP
	.long	0x00920038		| DDFSTRT
	.long	0x009400d0		| DDFSTOP
	.long	0x01080000		| BPL1MOD
	.long	0x00e00011		| BPL1PT 0x110000
	.long	0x00e20000
	.long	0x01200012		| SPR0PT 0x120100
	.long	0x01220100
	.long	0x01240012		| SPR1PT .. SPR7PT: the null sprite 0x120000
	.long	0x01260000
	.long	0x01280012
	.long	0x012a0000
	.long	0x012c0012
	.long	0x012e0000
	.long	0x01300012
	.long	0x01320000
	.long	0x01340012
	.long	0x01360000
	.long	0x01380012
	.long	0x013a0000
	.long	0x013c0012
	.long	0x013e0000
	.long	0x01800000		| COLOR00 black
	.long	0x01820000		| COLOR01 black
	.long	0x01a20f00		| COLOR17 red
	.long	0x01a400f0		| COLOR18 green
	.long	0x01a60ff0		| COLOR19 yellow
	.long	0xfffffffe
