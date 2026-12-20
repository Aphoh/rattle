#!/usr/bin/env python3
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

"""Keeps, of what `listing whole` quotes, `main` and the items that it names, as one crate.

bootstrap/recheck/quote.awk turns the result into modules, with crates=Quoted-0.code."""

import re
import sys

text = sys.stdin.read()
main = re.match(r"-- main (\d+)\n", text).group(1)
types, terms, codes = {}, {}, {}
for line in text.splitlines():
    m = re.match(r'"(Quoted-\d+\.[a-z]+-\d+|Quoted-\d+\.code)" ([:=]) (.*)$', line)
    if m:
        (types if m.group(2) == ":" else terms)[m.group(1)] = m.group(3)
item = re.compile(r'record \{0 = (\d+); 1 = "(Quoted-\d+\.[a-z]+-\d+)"\}')
ids, fields = {}, {}
for name, code in terms.items():
    if name.endswith(".code"):
        for field, body in re.findall(r"(types|impls|functions|statics|thread_locals) = (.*?)(?=; [a-z_]+ = |\}$)", code):
            for entry in re.findall(r'record \{0 = \d+; 1 = "[^"]+"\}|"Quoted-[^"]+"', body):
                m = item.match(entry)
                if m:
                    ids[m.group(1)] = m.group(2)
                    fields.setdefault(field, []).append((m.group(2), entry))
                else:
                    own = entry.strip('"')
                    ids[re.search(r"\d+", terms[own]).group(0)] = own
                    fields.setdefault(field, []).append((own, entry))
kept, todo = [], [ids[main]]
while todo:
    name = todo.pop()
    if name in kept:
        continue
    kept.append(name)
    todo += re.findall(r'"(Quoted-\d+\.[a-z]+-\d+)"', terms[name])
    todo += [ids[n] for n in re.findall(r"\b(\d{12,})\b", terms[name]) if n in ids]
out = [f"-- main {main}"]
for name in sorted(kept, key=lambda n: (int(n.split("-")[1].split(".")[0]), n.split(".")[1].split("-")[0], int(n.rsplit("-", 1)[1]))):
    out += [f'"{name}" : {types[name]}', f'"{name}" = {terms[name]}']
lists = []
for field in ["types", "impls", "functions", "statics", "thread_locals"]:
    entries = [e for n, e in fields.get(field, []) if n in kept]
    lists.append(f"{field} = " + "".join(e + " ∷ " for e in entries) + "[]")
out.append('"Quoted-0.code" = record {' + "; ".join(lists) + "}")
print("\n".join(out))
