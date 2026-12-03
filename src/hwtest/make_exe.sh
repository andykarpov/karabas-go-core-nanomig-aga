#!/bin/bash
# make_exe.sh NAME: NAME.s (GNU as, MIT syntax, position independent) -> NAME, an AmigaDOS
# executable of one code hunk without relocations (binutils-m68k-linux-gnu).
set -e
N=${1:?name}
m68k-linux-gnu-as -m68020 -o "$N.o" "$N.s"
m68k-linux-gnu-objcopy -O binary "$N.o" "$N.bin"
python3 - "$N" <<'PY'
import struct, sys
n = sys.argv[1]; b = open(n + '.bin', 'rb').read(); b += b'\0' * (-len(b) % 4); w = len(b) // 4
open(n, 'wb').write(struct.pack('>6I', 0x3f3, 0, 1, 0, 0, w) + struct.pack('>2I', 0x3e9, w) + b + struct.pack('>I', 0x3f2))
PY
rm -f "$N.o" "$N.bin"
echo "$N: $(stat -c %s "$N") bytes"
