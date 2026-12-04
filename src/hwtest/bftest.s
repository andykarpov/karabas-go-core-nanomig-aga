| 68020 bitfield instructions hardware test: the code of a boot block (make_adf.sh bftest).
| Five bands from top to bottom, one per test: green = right, red = wrong. Without the bitfield
| instructions the first one traps (line F / illegal): a guru or a reset instead of the bands.
|   1 BFEXTU register   2 BFEXTS memory   3 BFINS memory   4 BFFFO register   5 BFCHG + BFTST
| GNU as (m68k-linux-gnu-as -m68020), MIT syntax.

	.text
	.globl	start
start:
	lea	0xdff000,%a5
	move.w	#0x7fff,0x9a(%a5)	| INTENA: all off
	move.w	#0x7fff,0x9c(%a5)	| INTREQ: clear
	move.w	#0x7fff,0x96(%a5)	| DMACON: all off
	moveq	#0,%d7			| bit n set = test n+1 wrong

	| 1: BFEXTU d0{4:12} of 0x12345678 = 0x234
	move.l	#0x12345678,%d0
	bfextu	%d0{#4:#12},%d1
	cmp.l	#0x234,%d1
	beq.s	1f
	bset	#0,%d7
1:
	| 2: BFEXTS (a0){12:8} of bytes 12 34 F6 78 = 0x4F sign extended... bits 12-19 = 0x4F
	|    and {16:8} = 0xF6 -> -10
	lea	0x100000,%a0
	move.l	#0x1234f678,(%a0)
	bfexts	(%a0){#16:#8},%d1
	cmp.l	#-10,%d1
	bne.s	2f
	bfextu	(%a0){#12:#8},%d1
	cmp.l	#0x4f,%d1
	beq.s	3f
2:	bset	#1,%d7
3:
	| 3: BFINS 0xA5 into (a0){28:8}, crossing a longword: 0x1234f67A 0x5xxxxxxx
	move.l	#0x1234f678,(%a0)
	move.l	#0x00000000,4(%a0)
	move.l	#0xa5,%d1
	bfins	%d1,(%a0){#28:#8}
	cmp.l	#0x1234f67a,(%a0)
	bne.s	4f
	cmp.l	#0x50000000,4(%a0)
	beq.s	5f
4:	bset	#2,%d7
5:
	| 4: BFFFO d0{0:32} of 0x00080000 = 12
	move.l	#0x00080000,%d0
	bfffo	%d0{#0:#32},%d1
	cmp.l	#12,%d1
	beq.s	6f
	bset	#3,%d7
6:
	| 5: BFCHG d0{8:8} of 0x12345678 = 0x12CB5678, then BFTST of the field: N = 1 (0xCB)
	move.l	#0x12345678,%d0
	bfchg	%d0{#8:#8}
	cmp.l	#0x12cb5678,%d0
	bne.s	7f
	bftst	%d0{#8:#8}
	bmi.s	8f
7:	bset	#4,%d7
8:
	| copper: 5 bands of 40 lines from line 0x2c, green or red each
	lea	0x180000,%a0
	move.l	%a0,%a1
	move.l	#0x01000201,(%a0)+	| BPLCON0: no bitplanes, colour, ECSENA
	moveq	#0,%d0			| band 0..4
	move.w	#0x2c07,%d1
band:	move.w	%d1,(%a0)+
	move.w	#0xfffe,(%a0)+
	move.w	#0x0180,(%a0)+		| COLOR00
	btst	%d0,%d7
	bne.s	9f
	move.w	#0x00f0,(%a0)+		| green
	bra.s	10f
9:	move.w	#0x0f00,(%a0)+		| red
10:	add.w	#0x2800,%d1		| 40 lines on (the last band ends at the next wait)
	addq.w	#1,%d0
	cmp.w	#5,%d0
	bne.s	band
	move.w	%d1,(%a0)+		| line 0xf4: black
	move.w	#0xfffe,(%a0)+
	move.l	#0x01800000,(%a0)+
	move.l	#0xfffffffe,(%a0)+	| end

	move.l	%a1,0x80(%a5)		| COP1LC
	move.w	%d0,0x88(%a5)		| COPJMP1
	move.w	#0x8280,0x96(%a5)	| DMACON: SET, DMAEN, COPEN
hang:	bra.s	hang
