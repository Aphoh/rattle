# SPDX-License-Identifier: Apache-2.0
"""Exercise the wrapping-add binder CLI without a compiler or linker."""

from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest


BINDER = Path(__file__).with_name("bind-add.py")
TEXT = 0x410000
TEXT_OFFSET = 0x10000
CALL = 0x4102A0
ENTRY = 0x4109DC
# Captured independently from the linked fixture. The binder loads Add.antt.
WORDS = (
    0xA9BF7BFD, 0x910003FD, 0xD10083FF, 0xF90003E0, 0xF90007E1,
    0xF94003E9, 0xF94007EA, 0x8B0A0129, 0xF9000BE9, 0xF9400BE0,
    0x14000002, 0xD4200000, 0x910003BF, 0xA8C17BFD, 0xD65F03C0,
)


def file_offset(address: int) -> int:
    return TEXT_OFFSET + address - TEXT


def linked_fixture() -> bytearray:
    text_size = ENTRY - TEXT + 4 * len(WORDS)
    data = bytearray(TEXT_OFFSET + text_size)
    data[:16] = b"\x7fELF\x02\x01\x01" + bytes(9)
    struct.pack_into("<HHIQQ", data, 16, 2, 183, 1, TEXT, 64)
    struct.pack_into("<HHH", data, 52, 64, 56, 1)
    struct.pack_into(
        "<IIQQQQQQ", data, 64, 1, 5, TEXT_OFFSET, TEXT, 0, text_size, text_size, 0x10000
    )
    struct.pack_into("<I", data, file_offset(CALL), 0x940001CF)
    struct.pack_into(f"<{len(WORDS)}I", data, file_offset(ENTRY), *WORDS)
    return data


class BindAddTest(unittest.TestCase):
    def check_image(
        self, data: bytearray, proof: str | None = None
    ) -> subprocess.CompletedProcess[str]:
        with tempfile.TemporaryDirectory() as directory:
            elf = Path(directory) / "add.elf"
            elf.write_bytes(data)
            command = [sys.executable, "-B", str(BINDER), str(elf)]
            if proof is not None:
                proof_file = Path(directory) / "Add.antt"
                proof_file.write_text(proof, encoding="utf-8")
                command.extend(["--proof", str(proof_file)])
            return subprocess.run(
                command, capture_output=True, text=True, check=False,
            )

    def test_fixture(self):
        result = self.check_image(linked_fixture())
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_definitions_alone(self):
        words = ", ".join(f"{word:#x} # 32" for word in WORDS)
        source = f"entry = {ENTRY:#x} # 64\nwordAt k = List.getD [ {words} ] k (0 # 32)\n"
        result = self.check_image(linked_fixture(), source)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_mutated_instructions(self):
        for name, address, replacement in (
            ("SUB in place of ADD", ENTRY + 28, 0xCB0A0129),
            ("ADD uses X11 in place of X10", ENTRY + 28, 0x8B0B0129),
            ("LDP restores X28 in place of X30", ENTRY + 52, 0xA8C173FD),
            ("RET uses X29 in place of X30", ENTRY + 56, 0xD65F03A0),
        ):
            with self.subTest(name=name):
                data = linked_fixture()
                struct.pack_into("<I", data, file_offset(address), replacement)
                result = self.check_image(data)
                self.assertEqual(result.returncode, 1, result)
                self.assertIn(f"{address:#x}: ELF holds {replacement:#010x}", result.stderr)

    def test_redirected_call(self):
        data = linked_fixture()
        struct.pack_into("<I", data, file_offset(CALL), 0x940001D0)
        result = self.check_image(data)
        self.assertEqual(result.returncode, 1, result)
        self.assertIn(f"{CALL:#x}: BL targets {ENTRY + 4:#x}", result.stderr)

    def test_ignores_neither_commented_nor_duplicate_definitions(self):
        words = ", ".join(f"{word:#x} # 32" for word in WORDS)
        definitions = f"entry = {ENTRY:#x} # 64\nwordAt k = List.getD [ {words} ] k (0 # 32)\n"
        for source in (f"{{-\n{definitions}-}}\n{definitions}", definitions * 2):
            with self.subTest(source=source):
                result = self.check_image(linked_fixture(), source)
                self.assertEqual(result.returncode, 1, result)


if __name__ == "__main__":
    unittest.main()
