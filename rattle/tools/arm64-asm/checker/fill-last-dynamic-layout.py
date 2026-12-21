#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Apply the existing caller-layout checker to the dynamic HCLEN call."""
from pathlib import Path
from runpy import run_path
import sys

checker_path = Path(sys.argv[1])
project_src = Path(sys.argv[2])
checker = run_path(str(checker_path))
specialize = checker["specialize"]
layout = checker["Layout"](1360, 0x41a5e0)
modules = specialize.__globals__["MODULES"]
for name in modules:
    modules[name] = "DynamicTriple" + name
for name, generated in modules.items():
    source = (project_src / (name + ".antt")).read_text()
    path = project_src / (generated + ".antt")
    tmp = path.with_suffix(".antt.new")
    tmp.write_text(specialize(name, source, layout))
    tmp.replace(path)
