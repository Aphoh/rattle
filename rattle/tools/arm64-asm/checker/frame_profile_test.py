#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check that frame data follows the ELF words and rejects a mismatched SUB."""

from pathlib import Path
import runpy
import struct
import sys

checker = runpy.run_path(str(Path(__file__).with_name("frame-profile.py")))
data = Path(sys.argv[1]).read_bytes()
words = checker["executable_words"](data, 0x4219B4, 16)
assert checker["profile"](words) == (57984, 15)

# Unit-test fixture only. The integration replay uses a rebuild from the emitter.
changed = (words[0], words[1], 0xD29C5210, 0xCB3063FF)
assert checker["profile"](changed) == (58000, 16)
assert "local_bytes = 58000" in checker["render"](*checker["profile"](changed))

try:
    checker["profile"]((*changed[:3], words[3]))
except ValueError:
    pass
else:
    raise AssertionError("accepted a SUB that uses a different register from MOVZ")

try:
    checker["executable_words"](data[:16], 0x4219B4, 16)
except ValueError:
    pass
else:
    raise AssertionError("accepted a truncated ELF header")

print("frame profile tests passed")
