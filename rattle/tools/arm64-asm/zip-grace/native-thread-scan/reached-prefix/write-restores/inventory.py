# SPDX-License-Identifier: Apache-2.0
"""Diagnostic inventory. Inputs must be the checked ELF and 256-bit-limb cover."""
from pathlib import Path
from hashlib import sha256
from struct import unpack_from
from collections import Counter
import re
import sys
blob = Path(sys.argv[1]).read_bytes()
assert sha256(blob).hexdigest() == '3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866'
text = Path(sys.argv[2]).read_text().split('mask j = ')[1]
words = [int(n, 0) for n in re.findall(r'\((0x[0-9a-f]+|0)\)', text)]
assert len(words) == 192
def at(pc):
    return unpack_from('<I', blob, pc - 0x400000)[0]
active = sorted(0x410000 + 4 * (i * 256 + j) for i, word in enumerate(words)
                for j in range(256) if word & 1 << j)
print('pc\tword\tclass\toperand')
counts = Counter()
for pc in active:
    word = at(pc)
    if (word & 0xffc07fff) == 0xa8c07bfd:
        kind, n = 'ldp_restore', (word >> 15 & 127) * 8
        assert at(pc + 4) == 0xd65f03c0
    elif (word & 0xffc07fff) == 0xa9807bfd:
        kind, n = 'stp_save', (((word >> 15 & 127) ^ 64) - 64) * 8
    elif (word & 0xfffffc1f) == 0xd65f0000:
        kind, n = 'ret', word >> 5 & 31
    elif word >> 26 == 0b100101:
        kind, n = 'bl', hex(pc + 4 * (((word & 0x3ffffff) ^ (1 << 25)) - (1 << 25)))
    elif (word & 0xffe0001f) == 0xd4000001:
        kind, n = 'svc', at(pc - 4) >> 5 & 0xffff
    else:
        continue
    counts[kind] += 1
    print(f'{pc:#x}\t{word:#010x}\t{kind}\t{n}')
print('candidate', len(active), 'of', 49152, dict(counts), file=sys.stderr)

