# SPDX-License-Identifier: Apache-2.0
# Diagnostic. The proof uses the native decoder and verifies every successor.
from collections import deque
from pathlib import Path
from struct import unpack_from
import sys

blob = Path(sys.argv[1]).read_bytes()
entry = unpack_from('<Q', blob, 24)[0]
lo, hi = 0x410000, 0x440000
stop = {0xd61f0000, 0xd63f0000, 0xd65f0000}
def signed_scaled(value, n):
    value &= (1 << n) - 1
    return 4 * (value - ((value & (1 << (n - 1))) << 1))
def successors(pc, word):
    if word & 0xfffffc1f in stop:
        return ()
    if word >> 16 == 0 or word & 0xffe0001f == 0xd4200000:
        return ()
    if word >> 26 == 0b000101:
        return (pc + signed_scaled(word, 26),)
    if word >> 26 == 0b100101:
        return (pc + signed_scaled(word, 26), pc + 4)
    if word & 0xff000010 == 0x54000000 or word & 0x7e000000 == 0x34000000:
        return (pc + signed_scaled(word >> 5, 19), pc + 4)
    if word & 0x7e000000 == 0x36000000:
        return (pc + signed_scaled(word >> 5, 14), pc + 4)
    return (pc + 4,)
reached = {entry}
open = deque([entry])
exit = set()
while open:
    start = open.popleft()
    w = unpack_from('<I', blob, start - 0x400000)[0]
    for n in successors(start, w):
        if not lo <= n < hi:
            exit.add((start, n))
        elif n not in reached:
            reached.add(n)
            open.append(n)
ordered = sorted(reached)
ranges = [(ordered[0], ordered[0] + 4)]
for a in ordered[1:]:
    if a == ranges[-1][1]:
        ranges[-1] = (ranges[-1][0], a+4)
    else:
        ranges.append((a, a+4))
print(f'entry={entry:#x} reached_words={len(reached)} ranges={len(ranges)} escaped={len(exit)}')
print('indirect sites reached', [hex(x) for x in [0x41083c,0x4108a0,0x4109cc,0x410a94,0x410b1c,0x412e40] if x in reached])
print('spawn addresses reached', sum(0x410660 <= x < 0x410878 for x in reached))
print('clone reached', 0x410720 in reached)
if len(sys.argv) == 3:
    out = Path(sys.argv[2])
    out.write_text(''.join(f'{a:#x}\t{b:#x}\n' for a,b in ranges))
