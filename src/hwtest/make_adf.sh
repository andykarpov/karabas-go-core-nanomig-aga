#!/bin/bash
# Builds NAME.adf: a boot block with the code of NAME.s (default agatest; needs binutils-m68k-linux-gnu).
set -e
cd "$(dirname "$0")"
N=${1:-agatest}
m68k-linux-gnu-as -m68020 -o $N.o $N.s
m68k-linux-gnu-objcopy -O binary -j .text $N.o $N.bin
N=$N python3 - <<'EOF'
import os, struct
n = os.environ['N']
code = open(n + '.bin', 'rb').read()
assert len(code) <= 1024 - 12, len(code)
bb = bytearray(1024)
bb[0:4] = b'DOS\0'
bb[8:12] = struct.pack('>I', 880)          # root block
bb[12:12 + len(code)] = code
s = 0
for i in range(0, 1024, 4):                # boot block checksum: add with carry, then invert
    s += struct.unpack('>I', bb[i:i + 4])[0]
    if s > 0xffffffff:
        s = (s & 0xffffffff) + 1
bb[4:8] = struct.pack('>I', (~s) & 0xffffffff)
open(n + '.adf', 'wb').write(bytes(bb) + bytes(901120 - 1024))
print('%s.adf: %d bytes of code' % (n, len(code)))
EOF
rm -f $N.o $N.bin
