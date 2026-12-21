#!/usr/bin/env python3
"""Modify the pinned scratch emitter's Table::new frame, before assembling."""
import sys
from pathlib import Path

source = Path(sys.argv[1])
text = source.read_text()


def replace_once(old: str, new: str) -> None:
    global text
    if text.count(old) != 1:
        raise SystemExit(f"unexpected pinned emitter structure: {old!r}")
    text = text.replace(old, new, 1)


replace_once(
    "        self.body(&mut frame, f.body)?;\n        frame.finish();",
    """        self.body(&mut frame, f.body)?;
        let alternate_table_frame = id.to_bits() == 0x24ef6f9b11240ea6;
        if alternate_table_frame {
            frame.reserve(16, 16)?;
        }
        frame.finish();""",
)
replace_once(
    r'''                abi::immediate(&mut self.code, 15, frame.size);
                self.code.push_str("sub sp,sp,x15\n");''',
    r'''                let scratch = if alternate_table_frame { 16 } else { 15 };
                abi::immediate(&mut self.code, scratch, frame.size);
                self.code.push_str(&format!("sub sp,sp,x{scratch}\n"));''',
)
source.write_text(text)
