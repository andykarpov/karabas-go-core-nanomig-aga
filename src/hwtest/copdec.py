# copdec.py FILE: print the copper lists of a copdump file (register names, waits)
import struct, sys
NAMES={0x80:'COP1LCH',0x82:'COP1LCL',0x84:'COP2LCH',0x86:'COP2LCL',0x88:'COPJMP1',0x8a:'COPJMP2',0x8e:'DIWSTRT',0x90:'DIWSTOP',0x92:'DDFSTRT',0x94:'DDFSTOP',0x96:'DMACON',0x100:'BPLCON0',0x102:'BPLCON1',0x104:'BPLCON2',0x106:'BPLCON3',0x108:'BPL1MOD',0x10a:'BPL2MOD',0x10c:'BPLCON4',0x10e:'CLXCON2',0x1dc:'BEAMCON0',0x1e4:'DIWHIGH',0x1fc:'FMODE'}
def name(a):
    if a in NAMES: return NAMES[a]
    if 0xe0<=a<0x100: return 'BPL%dPT%s'%((a-0xe0)//4+1,'HL'[(a//2)&1])
    if 0x120<=a<0x140: return 'SPR%dPT%s'%((a-0x120)//4,'HL'[(a//2)&1])
    if 0x140<=a<0x180: return 'SPR%d%s'%((a-0x140)//8,['POS','CTL','DATA','DATB'][(a//2)&3])
    if 0x180<=a<0x1c0: return 'COLOR%02d'%((a-0x180)//2)
    return '%03x'%a
d=open(sys.argv[1],'rb').read(); i=0
while i<len(d):
    if d[i:i+4]==b'COP!':
        print('== list at %08x'%struct.unpack('>I',d[i+4:i+8])[0]); i+=8; continue
    a,v=struct.unpack('>HH',d[i:i+4]); i+=4
    if a&1: print('  WAIT/SKIP %04x %04x'%(a,v))
    else: print('  %-8s %04x'%(name(a&0x1fe),v))
