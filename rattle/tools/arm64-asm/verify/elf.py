# SPDX-License-Identifier: Apache-2.0
"""Extract bytes from file-backed executable PT_LOAD ranges.

This trusted reader supports a subset of static little-endian AArch64 ELF64.
It checks the load map at one Linux page size and ignores section headers.
It does not model process startup, page padding, or the contents of BSS.
"""

import argparse
from dataclasses import dataclass
from pathlib import Path
import struct


ELF_HEADER = struct.Struct("<16sHHIQQQIHHHHHH")
PROGRAM_HEADER = struct.Struct("<IIQQQQQQ")
WORD = struct.Struct("<I")
ADDRESS_LIMIT = 1 << 64
PF_X = 1
PF_W = 2
PF_R = 4
PT_LOAD = 1
PT_GNU_STACK = 0x6474E551
PT_GNU_RELRO = 0x6474E552
METADATA_TYPES = {
    4,  # PT_NOTE
    6,  # PT_PHDR
    7,  # PT_TLS, which the runtime reads from the program headers
    0x6474E550,  # PT_GNU_EH_FRAME
    PT_GNU_STACK,
    PT_GNU_RELRO,
}


class ElfError(ValueError):
    """The file or requested range lies outside the supported ELF subset."""


@dataclass(frozen=True)
class Segment:
    offset: int
    address: int
    file_size: int
    memory_size: int
    flags: int


@dataclass(frozen=True)
class Image:
    data: bytes
    entry: int
    segments: tuple[Segment, ...]

    def executable_bytes(self, address: int, size: int) -> bytes:
        if address < 0 or size <= 0 or address % WORD.size or size % WORD.size:
            raise ElfError("instruction range must be nonempty and 4-byte aligned")
        for segment in self.segments:
            displacement = address - segment.address
            if (
                segment.flags & PF_X
                and 0 <= displacement
                and displacement + size <= segment.file_size
            ):
                offset = segment.offset + displacement
                return self.data[offset:offset + size]
        raise ElfError("instruction range is outside file-backed executable memory")

    def words(self, address: int, size: int) -> tuple[int, ...]:
        """Read little-endian instruction words from a range sized in bytes."""
        return tuple(word for (word,) in WORD.iter_unpack(self.executable_bytes(address, size)))


def load_elf(data: bytes, page_size: int = 65536) -> Image:
    """Validate the supported program headers and preserve the source bytes."""
    if page_size not in (4096, 16384, 65536):
        raise ElfError("page size must be 4096, 16384 or 65536")
    if len(data) < ELF_HEADER.size:
        raise ElfError("truncated ELF header")
    (
        ident, kind, machine, version, entry, phoff, _shoff, flags,
        ehsize, phentsize, phnum, _shentsize, _shnum, _shstrndx,
    ) = ELF_HEADER.unpack_from(data)
    if ident[:7] != b"\x7fELF\x02\x01\x01" or ident[7] not in (0, 3) or ident[8] != 0:
        raise ElfError("expected little-endian ELF64 for System V or Linux")
    if kind != 2 or machine != 183 or version != 1 or flags != 0:
        raise ElfError("expected a static AArch64 ET_EXEC file")
    if ehsize != ELF_HEADER.size or phentsize != PROGRAM_HEADER.size:
        raise ElfError("unsupported ELF or program header size")
    if (
        phnum in (0, 0xFFFF)
        or phoff < ehsize
        or phoff % 8 != 0
        or phoff + phnum * phentsize > len(data)
    ):
        raise ElfError("invalid or truncated program header table")

    segments = []
    executable_pages = []
    relro_pages = None
    previous_end_page = 0
    seen_stack = False
    for index in range(phnum):
        tag, flags, offset, address, _, file_size, memory_size, align = (
            PROGRAM_HEADER.unpack_from(data, phoff + index * phentsize)
        )
        if tag == 0:
            continue
        if tag != PT_LOAD and tag not in METADATA_TYPES:
            raise ElfError(f"unsupported program header type {tag:#x}")
        if offset + file_size > len(data):
            raise ElfError(f"program header {index} exceeds file bounds")
        if address + memory_size >= ADDRESS_LIMIT:
            raise ElfError(f"program header {index} exceeds the address space")
        start_page = address // page_size
        end_page = (address + memory_size + page_size - 1) // page_size
        if tag == PT_GNU_STACK:
            if seen_stack or flags != (PF_R | PF_W):
                raise ElfError("unsupported GNU_STACK")
            seen_stack = True
        if tag == PT_GNU_RELRO:
            if relro_pages is not None or not memory_size:
                raise ElfError("unsupported GNU_RELRO")
            relro_pages = (start_page, end_page)
        if tag != PT_LOAD:
            continue
        if file_size > memory_size or memory_size == 0:
            raise ElfError(f"invalid load sizes in program header {index}")
        if flags not in (PF_R, PF_R | PF_W, PF_R | PF_X):
            raise ElfError(f"unsupported load permissions in program header {index}")
        if align > 1 and (align & (align - 1) or (address - offset) % align):
            raise ElfError(f"invalid load alignment in program header {index}")
        if (address - offset) % page_size:
            raise ElfError(f"load mapping is incongruent at page size {page_size}")
        if start_page < previous_end_page:
            raise ElfError("load mappings overlap after page rounding or are out of order")
        if flags & PF_X:
            if not file_size or file_size != memory_size or (address | file_size) % WORD.size:
                raise ElfError("executable load must be entirely file-backed and word aligned")
            executable_pages.append((start_page, end_page))
        previous_end_page = end_page
        segments.append(Segment(offset, address, file_size, memory_size, flags))

    if relro_pages is not None:
        relro_start, relro_end = relro_pages
        if any(
            start < relro_end and relro_start < end for start, end in executable_pages
        ):
            raise ElfError("GNU_RELRO overlaps executable pages")
    image = Image(data, entry, tuple(segments))
    image.executable_bytes(entry, WORD.size)
    return image


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("elf", type=Path)
    parser.add_argument("address", type=lambda value: int(value, 0))
    parser.add_argument("size", type=lambda value: int(value, 0), help="range size in bytes")
    parser.add_argument("--page-size", type=int, default=65536)
    args = parser.parse_args()
    try:
        image = load_elf(args.elf.read_bytes(), args.page_size)
        words = image.words(args.address, args.size)
    except (OSError, ElfError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    for word in words:
        print(f"0x{word:08x}")


if __name__ == "__main__":
    main()
