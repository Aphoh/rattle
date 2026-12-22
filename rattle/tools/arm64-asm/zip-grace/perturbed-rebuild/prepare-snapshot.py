#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Restore the exact checker inputs using a current Grace proof bundle."""
from hashlib import sha256
from pathlib import Path
from shutil import copyfile
import sys

bundle, current, work = [Path(arg) for arg in sys.argv[1:]]
for row in (bundle / 'baseline-files.sha256').read_text().splitlines():
    expected, name = row.split('  ', 1)
    path = Path(name)
    assert not path.is_absolute() and '..' not in path.parts, path
    saved = work / 'delta' / path
    base = saved if saved.is_file() else current / path
    assert sha256(base.read_bytes()).hexdigest() == expected, base
    output = work / 'zip-grace' / path
    output.parent.mkdir(parents=True, exist_ok=True)
    copyfile(base, output)
