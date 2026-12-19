# SPDX-License-Identifier: Apache-2.0
"""Run with python3 elf_test.py."""

import hashlib
from pathlib import Path
import struct
import tarfile
import unittest

from elf import ElfError, load_elf


RATTLE = Path(__file__).resolve().parents[3]
GRACE = RATTLE / "build/link-test/zlib/final"
TEXT_ADDRESS = 0x410000
ARCHIVED_ENTRY = 0x410000


def small_elf() -> bytes:
    """Construct a sectionless ELF with text and an independently placed BSS."""
    data = bytearray(0x10008)
    data[:16] = b"\x7fELF\x02\x01\x01" + bytes(9)
    struct.pack_into("<HHIQQ", data, 16, 2, 183, 1, TEXT_ADDRESS, 64)
    struct.pack_into("<HHH", data, 52, 64, 56, 2)
    struct.pack_into("<IIQQQQQQ", data, 64, 1, 5, 0x10000, TEXT_ADDRESS, 0, 8, 8, 0x10000)
    struct.pack_into("<IIQQQQQQ", data, 120, 1, 6, 0, 0x420000, 0, 0, 8, 0x10000)
    data[-8:] = bytes.fromhex("29010a8bc0035fd6")
    return bytes(data)


def set_field(data: bytes, offset: int, width: int, value: int) -> bytes:
    return data[:offset] + value.to_bytes(width, "little") + data[offset + width:]


class ElfTest(unittest.TestCase):
    def test_file_backed_words(self):
        image = load_elf(small_elf())
        self.assertEqual(image.entry, TEXT_ADDRESS)
        self.assertEqual(image.words(TEXT_ADDRESS, 8), (0x8B0A0129, 0xD65F03C0))
        self.assertEqual(image.words(TEXT_ADDRESS + 4, 4), (0xD65F03C0,))

    def test_bad_range(self):
        image = load_elf(small_elf())
        for address, size in (
            (TEXT_ADDRESS + 1, 4),
            (TEXT_ADDRESS, 0),
            (TEXT_ADDRESS, -4),
            (TEXT_ADDRESS, 2),
            (TEXT_ADDRESS - 4, 8),
            (TEXT_ADDRESS + 4, 8),
            (TEXT_ADDRESS + 8, 4),
            (0x420000, 4),
        ):
            with self.subTest(address=address, size=size), self.assertRaises(ElfError):
                image.words(address, size)

    def test_truncations(self):
        for length in (0, 63, 175, 0x10007):
            with self.subTest(length=length), self.assertRaisesRegex(ElfError, "truncated|bounds"):
                load_elf(small_elf()[:length])

    def test_reject_unsupported_headers(self):
        for offset, width, value, reason in (
            (5, 1, 2, "little-endian"),
            (16, 2, 3, "ET_EXEC"),  # ET_DYN, including static PIE
            (18, 2, 62, "AArch64"),
            (32, 8, 0x10000, "program header table"),
            (54, 2, 48, "program header size"),
            (56, 2, 0xFFFF, "program header table"),
            (120, 4, 2, "unsupported program header type"),  # PT_DYNAMIC
            (120, 4, 3, "unsupported program header type"),  # PT_INTERP
            (120, 4, 0x6474E553, "unsupported program header type"),  # PT_GNU_PROPERTY
        ):
            with self.subTest(offset=offset, value=value), self.assertRaisesRegex(ElfError, reason):
                load_elf(set_field(small_elf(), offset, width, value))

    def test_reject_invalid_segments_or_entry(self):
        for offset, width, value, reason in (
            (68, 4, 7, "load permissions"),
            (68, 4, 4, "outside file-backed executable memory"),
            (72, 8, 0x10004, "file bounds"),
            (104, 8, 4, "load sizes"),
            (104, 8, 12, "entirely file-backed"),
            (104, 8, (1 << 64) - TEXT_ADDRESS, "address space"),
            (112, 8, 3, "load alignment"),
            (136, 8, 0x410000, "overlap"),
            (136, 8, 0x420004, "load alignment"),
            (24, 8, TEXT_ADDRESS + 2, "4-byte aligned"),
            (24, 8, TEXT_ADDRESS + 8, "outside file-backed executable memory"),
            (24, 8, 0x420000, "outside file-backed executable memory"),
        ):
            with self.subTest(offset=offset, value=value), self.assertRaisesRegex(ElfError, reason):
                load_elf(set_field(small_elf(), offset, width, value))

    def test_page_rounded_overlap(self):
        data = set_field(small_elf(), 128, 8, 0x4000)
        data = set_field(data, 136, 8, TEXT_ADDRESS + 0x4000)
        data = set_field(data, 168, 8, 0x4000)
        self.assertEqual(load_elf(data, 4096).entry, TEXT_ADDRESS)
        self.assertEqual(load_elf(data, 16384).entry, TEXT_ADDRESS)
        with self.assertRaisesRegex(ElfError, "page rounding"):
            load_elf(data, 65536)
        with self.assertRaisesRegex(ElfError, "page size"):
            load_elf(data, 8192)

    def test_reject_metadata_affecting_execution(self):
        relro = set_field(small_elf(), 120, 4, 0x6474E552)
        relro = set_field(relro, 136, 8, TEXT_ADDRESS)
        with self.assertRaisesRegex(ElfError, "GNU_RELRO overlaps executable pages"):
            load_elf(relro)
        stack = set_field(small_elf(), 120, 4, 0x6474E551)
        stack = set_field(stack, 124, 4, 7)
        with self.assertRaisesRegex(ElfError, "GNU_STACK"):
            load_elf(stack)


class GraceElfTest(unittest.TestCase):
    # Word counts from arm64-semantics/scan.log. Digests of executable sections
    # were obtained independently from the archives using the section table.
    ARCHIVED_TEXT = {
        "faster": {
            "compress": (76976, "f1215a950273eab8c3cb9d56c370a5547fc426cb95b089f87533740f313af344"),
            "decompress": (41466, "0ea592686d951dd622c924a2a35e1078e7ddc59a3c4f4e27b2292955e6bad4cd"),
            "round_trip": (86367, "903b639369907ed691e683ff4b078561ded0a54522dd1b85cc451ed200e1d9a6"),
        },
        "lean-zip": {
            "compress": (63310, "00bfa02c46de9d4a478f857944d95eb5105ee4af58e29ab85d41a52c22c15571"),
            "decompress": (40016, "629f19e64822281765fea10b8c177fd31a9d04524b5c020eb856f213089268ec"),
            "round_trip": (71535, "09d4e1ee76cdb2bef5b57457b6fc5a8f6e6d5800c150d96fa6821fc790810325"),
        },
    }

    def test_grace_archives(self):
        if not all((GRACE / f"{variant}.tar.gz").is_file() for variant in self.ARCHIVED_TEXT):
            self.skipTest("Grace archives unavailable under build/link-test/zlib/final")
        for variant, fixtures in self.ARCHIVED_TEXT.items():
            with tarfile.open(GRACE / f"{variant}.tar.gz") as archive:
                for name, (count, digest) in fixtures.items():
                    with archive.extractfile(name) as binary:
                        data = binary.read()
                    for page_size in (4096, 16384, 65536):
                        with self.subTest(variant=variant, name=name, page_size=page_size):
                            image = load_elf(data, page_size)
                            self.assertEqual(image.entry, ARCHIVED_ENTRY)
                            text = image.executable_bytes(ARCHIVED_ENTRY, count * 4)
                            self.assertEqual(hashlib.sha256(text).hexdigest(), digest)
                            with self.assertRaises(ElfError):
                                image.words(ARCHIVED_ENTRY + count * 4, 4)


if __name__ == "__main__":
    unittest.main()
