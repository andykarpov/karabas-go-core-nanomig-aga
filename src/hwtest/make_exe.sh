#!/bin/bash
# Builds NAME (no extension): an AmigaDOS executable (one code hunk) with the code of NAME.s, to run
# from a HDF (the core has no floppies since 26120302). The code must be position independent, as
# for make_adf.sh. Needs binutils-m68k-linux-gnu.
set -e
cd "$(dirname "$0")"
N=${1:?name of the .s file}
m68k-linux-gnu-as -m68020 -o $N.o $N.s
m68k-linux-gnu-objcopy -O binary -j .text $N.o $N.bin
N=$N python3 - <<'EOF'
import os, struct
n = os.environ['N']
code = open(n + '.bin', 'rb').read()
code += bytes(-len(code) % 4)
w = len(code) // 4
exe = struct.pack('>6I', 0x3f3, 0, 1, 0, 0, w)    # HUNK_HEADER: no names, 1 hunk, size
exe += struct.pack('>2I', 0x3e9, w) + code         # HUNK_CODE
exe += struct.pack('>I', 0x3f2)                    # HUNK_END
open(n, 'wb').write(exe)
print('%s: %d bytes of code' % (n, len(code)))
EOF
rm -f $N.o $N.bin
