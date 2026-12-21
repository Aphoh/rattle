#!/usr/bin/env python3
"""Exercise two 12-bit DEFLATE distances sharing one 11-bit root slot."""
import collections
import hashlib
import pathlib
import subprocess
import sys
import zlib


def canonical(lengths):
    counts = collections.Counter(length for length in lengths if length)
    next_code = {}
    code = 0
    for width in range(1, max(lengths) + 1):
        code = (code + counts[width - 1]) << 1
        next_code[width] = code
    table = {}
    for symbol, width in enumerate(lengths):
        if width:
            table[symbol] = (next_code[width], width)
            next_code[width] += 1
    return table


def stream():
    bits = []

    def field(value, width):
        bits.extend((value >> i) & 1 for i in range(width))

    def symbol(value, table):
        code, width = table[value]
        bits.extend((code >> i) & 1 for i in range(width - 1, -1, -1))

    order = (16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15)
    code_lengths = [4] * 13 + [0, 0, 0, 4, 4, 4]
    literals = [0] * 258
    literals[65], literals[256], literals[257] = 1, 2, 2
    distances = [12, 12, *range(1, 12)]
    lengths = canonical(code_lengths)
    literal = canonical(literals)
    distance = canonical(distances)
    assert distance[0][1] == distance[1][1] == 12
    assert distance[0][0] >> 1 == distance[1][0] >> 1
    field(1, 1)
    field(2, 2)
    field(len(literals) - 257, 5)
    field(len(distances) - 1, 5)
    field(len(order) - 4, 4)
    for index in order:
        field(code_lengths[index], 3)
    for width in literals + distances:
        symbol(width, lengths)
    symbol(65, literal)
    symbol(65, literal)
    for index in (0, 1):
        symbol(257, literal)
        symbol(index, distance)
    symbol(256, literal)
    data = bytes(sum(bit << i for i, bit in enumerate(bits[start:start + 8]))
                 for start in range(0, len(bits), 8))
    payload = b"A" * 8
    return b"\x78\x01" + data + zlib.adler32(payload).to_bytes(4, "big"), payload


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    elf = pathlib.Path(sys.argv[1]).resolve(strict=True)
    valid, payload = stream()
    assert digest(elf.read_bytes()) == "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
    for name, data, want, status in (
        ("long distances 1 and 2", valid, payload, 0),
        ("truncated second distance", valid[:-5], b"", 2),
        ("corrupt trailer", valid[:-1] + bytes([valid[-1] ^ 1]), b"", 2),
    ):
        try:
            reference = zlib.decompress(data)
        except zlib.error:
            assert status == 2, name
        else:
            assert status == 0 and reference == want, name
        result = subprocess.run([elf], input=data, capture_output=True, timeout=10)
        assert result.returncode == status and result.stdout == want, (name, result)
        print(f"{name} | {len(data)} input bytes sha256 {digest(data)} | "
              f"{len(result.stdout)} output bytes sha256 {digest(result.stdout)} | exit {status}")


if __name__ == "__main__":
    main()
