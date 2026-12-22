from hashlib import sha256
from pathlib import Path
from struct import iter_unpack

source = Path('/scratch/fixture/decompress').read_bytes()
assert sha256(source).hexdigest() == '3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866'
text_start = 0x410000
words = {text_start + 4 * i: w for i, (w,) in enumerate(iter_unpack('<I', source[0x10000:0x40000]))}
spawn_lo, spawn_hi = 0x410660, 0x410660 + 536

def sx(n, width):
    return (n ^ (1 << (width - 1))) - (1 << (width - 1))

def jump_to(pc, w):
    if w & 0x7c000000 == 0x14000000:
        return pc + 4 * sx(w & 0x3ffffff, 26)
    if w & 0xff000010 == 0x54000000 or w & 0x7e000000 == 0x34000000:
        return pc + 4 * sx((w >> 5) & 0x7ffff, 19)
    if w & 0x7e000000 == 0x36000000:
        return pc + 4 * sx((w >> 5) & 0x3fff, 14)
    return None

def mov_x8(w):
    if w & 0xff80001f == 0xd2800008:
        return ((w >> 5) & 0xffff) << ((w >> 21 & 3) * 16)
    return None

print('pc       region      prev word  immediate   direct predecessors   call return predecessors')
for pc, w in words.items():
    if w & 0xffe0001f != 0xd4000001:
        continue
    target = [hex(site) for site, other in words.items() if jump_to(site, other) == pc]
    ret = [hex(pc - 4)] if words.get(pc - 4, 0) & 0xfc000000 == 0x94000000 else []
    region = 'spawn' if spawn_lo <= pc < spawn_hi else 'other'
    prev = words.get(pc - 4, 0)
    print(f'{pc:08x} {region:10} {prev:08x} {str(mov_x8(prev)):10}', ' '.join(target), 'ret', ' '.join(ret))
print('Entering spawn range from direct branches elsewhere')
print([(hex(pc), hex(target)) for pc, w in words.items() if not spawn_lo <= pc < spawn_hi
       if (target := jump_to(pc, w)) is not None and spawn_lo <= target < spawn_hi])
print('Fallthrough predecessor', hex(spawn_lo - 4), hex(words[spawn_lo - 4]))
