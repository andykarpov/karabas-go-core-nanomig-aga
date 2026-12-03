| copdump (make_exe.sh copdump): wait 1 s, then write gfxbase->copinit, gfxbase->LOFlist and
| ActiView->LOFCprList (each up to 0xfffffffe) to AGAP:cop; decode with copdec.py. Use: a script that
| runs "run >nil: multiview X screen", "wait 25", "agap:copdump" (the screen to look at in front).
	.text
start:	move.l	4.w,%a6
	lea	gfxname(%pc),%a1
	moveq	#0,%d0
	jsr	-552(%a6)		| OpenLibrary
	move.l	%d0,%a4			| gfx
	lea	dosname(%pc),%a1
	moveq	#0,%d0
	jsr	-552(%a6)
	move.l	%d0,%a6			| dos
	move.l	#50,%d1
	jsr	-198(%a6)		| Delay 1 s
	lea	fname(%pc),%a0
	move.l	%a0,%d1
	move.l	#1006,%d2
	jsr	-30(%a6)		| Open
	move.l	%d0,%d7
	beq.s	out
	move.l	38(%a4),%a3		| copinit
	bsr.s	dump
	move.l	50(%a4),%a3		| LOFlist
	bsr.s	dump
	move.l	34(%a4),%a3		| ActiView
	move.l	4(%a3),%a3		| View->LOFCprList
	move.l	4(%a3),%a3		| cprlist->start
	bsr.s	dump
	move.l	%d7,%d1
	jsr	-36(%a6)		| Close
out:	moveq	#0,%d0
	rts
| a3 = list: write its address, then the list up to and with 0xfffffffe (at most 4096 longs)
dump:	lea	hdr(%pc),%a0
	move.l	%a3,4(%a0)
	move.l	%d7,%d1
	move.l	%a0,%d2
	moveq	#8,%d3
	jsr	-48(%a6)		| Write
	move.l	%a3,%a0
	move.w	#4095,%d0
scan:	cmp.l	#0xfffffffe,(%a0)+
	dbeq	%d0,scan
	move.l	%a0,%d3
	sub.l	%a3,%d3
	move.l	%d7,%d1
	move.l	%a3,%d2
	jsr	-48(%a6)
	rts
	.balign	4
hdr:	.long	0x434f5021,0
gfxname: .asciz	"graphics.library"
dosname: .asciz	"dos.library"
fname:	.asciz	"AGAP:cop"
	.balign	4
