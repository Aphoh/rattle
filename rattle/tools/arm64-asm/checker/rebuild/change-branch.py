#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Select x10 for conditional branches in the pinned Bits::fill_last emitter."""

import argparse
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("whole", type=Path)
    source = parser.parse_args().whole
    text = source.read_text()
    edits = [
        ("        next_label: 0,", "        next_label: 0,\n        condition_register: 9,"),
        ("    next_label: u32,", "    next_label: u32,\n    condition_register: u32,"),
        ("        let mut frame = self.frame(&f, env)?;",
         "        self.condition_register = if id.to_bits() == 0xd62595dfa6aa0833 { 10 } else { 9 };\n"
         "        let mut frame = self.frame(&f, env)?;"),
        (r'''                    frame.load(&mut self.code, test, 9)?;
                    self.code
                        .push_str(&format!("cbnz x9,1f\nb .L{other}\n1:\n"));''',
         r'''                    let register = self.condition_register;
                    frame.load(&mut self.code, test, register)?;
                    self.code
                        .push_str(&format!("cbnz x{register},1f\nb .L{other}\n1:\n"));'''),
    ]
    for old, new in edits:
        if text.count(old) != 1:
            parser.error(f"unexpected pinned emitter structure for {old!r}")
        text = text.replace(old, new, 1)
    source.write_text(text)


if __name__ == "__main__":
    main()
