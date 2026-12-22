import csv
import hashlib
import re
import subprocess
import sys
from pathlib import Path

WORK = Path(__file__).resolve().parent
if len(sys.argv) not in (3, 4):
    raise SystemExit("usage: python3 audit.py PREPARED_GRACE_SOURCE FROZEN_ELF [STATIC_MANIFEST]")
ROOT = Path(sys.argv[1]).resolve(strict=True)
OPT = ROOT / "rattle/tools/arm64-asm/proofs/zip-optimizer-check"
MANIFEST = Path(sys.argv[3]) if len(sys.argv) == 4 else WORK / "statics.tsv"
ELF = Path(sys.argv[2]).resolve(strict=True)
ELF_SHA256 = "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
LEDGER, HEAP = 32, 33
CANDIDATES = {LEDGER: 0x480020, HEAP: 0x4403B4}
HOLE = (0x481000, 0x483000)
sys.setrecursionlimit(10000)


def terms(value):
    tokens = iter(re.findall(r"\(|\)|[^\s()]+", value))

    def node(token):
        if token != "(":
            return token
        children = []
        for child in tokens:
            if child == ")":
                return children
            children.append(node(child))
        raise ValueError("unclosed initializer")

    root = node(next(tokens))
    assert next(tokens, None) is None
    return root


def app(tree):
    if not isinstance(tree, list):
        return [tree]
    first, *args = tree
    return app(first) + args


def roundup(n, align):
    return (n + align - 1) // align * align


def initialize(tree):
    operator, *args = app(tree)
    if operator == "M.scalar_constant":
        ty, value = args
        sizes = {"M.u8": 1, "M.u16": 2, "M.u32": 4, "M.usize": 8, "M.raw_pointer": 8}
        size = sizes[app(ty)[-1]]
        return int(value).to_bytes(size, "little"), size
    if operator == "M.repeat_constant":
        _, count, item = args
        data, align = initialize(item)
        return data * int(count), align
    assert operator == "M.aggregate_constant", operator
    _, variant, fields = args
    assert variant == "0"
    data = b""
    align = 1
    while fields != "M.no_constants":
        next_field, item, fields = app(fields)
        assert next_field == "M.next_constant"
        piece, field_align = initialize(item)
        align = max(align, field_align)
        data = data.ljust(roundup(len(data), field_align), b"\0") + piece
    return data.ljust(roundup(len(data), align), b"\0"), align


def out(*args):
    return subprocess.check_output(("readelf", *args, str(ELF)), text=True)


def overlaps(left, right):
    return max(left[0], right[0]) < min(left[1], right[1])


def main():
    raw = ELF.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == ELF_SHA256
    assert "AArch64" in out("-h")
    assert "There are no relocations" in out("-rW")
    symbols = {}
    for match in re.finditer(r"^\s*\d+: ([a-f0-9]+)\s+(\d+)\s+(\S+)\s+\S+\s+\S+\s+(\S+)\s+(\S+)", out("-sW"), re.M):
        address, size, kind, section, name = match.groups()
        symbols.setdefault(name, []).append((int(address,16), int(size), kind, section))

    loads = []
    for line in out("-lW").splitlines():
        parts = line.split()
        if parts and parts[0] == "LOAD":
            offset, base, _, file_size, mem_size = (int(n, 16) for n in parts[1:6])
            loads.append((offset, base, file_size, mem_size, "".join(parts[6:-1])))
    assert loads[-1] == (0x4ffe8, 0x45ffe8, 0x50, 0x20028, "RW")
    assert loads[2] == (0x40000, 0x440000, 0x1d84, 0x1d84, "R")
    assert symbols["__rt_main_block_end"] == [(0x480010, 0, "NOTYPE", "7")]

    rows = list(csv.DictReader(MANIFEST.open(), delimiter="\t"))
    assert len(rows) == 54
    selected = [row for row in rows if row["main_scan"] == "1"]
    assert len(selected) == 31
    spans = [HOLE]
    clauses = []
    inventory = ['index\tid\tstart\tend_exclusive\tsize\tclassification']
    print("index\tid\taddress\tsize\talign\twrite\tELF evidence\tinitial byte digest")
    for row in selected:
        idx = int(row["index0"])
        ident = int(row["id_decimal"])
        module, item = row["optimizer_term"].split(".")
        text = (OPT / "src" / (module + ".antt")).read_text()
        definition = re.search(rf"^{item} = record \{{id = {ident}; .* initial = (.*); writable = (true|false); \}}$", text, re.M)
        assert definition is not None
        data, align = initialize(terms(definition[1]))
        writable = definition[2] == "true"
        size = len(data)
        name = f"__rt_{ident:016x}"
        if idx in CANDIDATES:
            assert row["symbol"] == "-" and name not in symbols
            addr = CANDIDATES[idx]
            if idx == LEDGER:
                assert writable and data == b"\0" and align == 1
                assert 0x480010 <= addr < roundup(0x480010, 65536)
                evidence = "k64 page tail"
            else:
                assert not writable and size == 0 and align == 1
                assert addr == 0x4403B4
                evidence = "empty range"
        else:
            addr, elf_size, kind, section = symbols[name][0]
            assert len(symbols[name]) == 1
            assert (addr, size, "OBJECT", row["section"]) == (int(row["address_or_tls_offset"], 16), elf_size, kind, section)
            assert size == int(row["size"])
            offset, base, file_size, mem_size, flags = next(load for load in loads if load[1] <= addr and addr + size <= load[1] + load[3])
            assert ("W" in flags) == writable
            materialized = bytes(raw[offset + a - base] if a < base + file_size else 0 for a in range(addr, addr + size))
            assert materialized == data, (idx, addr)
            evidence = "PT_LOAD symtab"
            assert (addr + size <= base + file_size) or (addr >= base + file_size)
        if not size:
            classification = "empty receiver"
        elif idx == LEDGER:
            classification = "zero in k64 mapped tail candidate"
        elif addr >= base + file_size:
            classification = "zero-fill PT_LOAD"
            assert not any(data)
        elif any(data):
            classification = "file-backed nonzero"
        else:
            classification = "file-backed all-zero"
        inventory.append(f"{idx}\t{ident:#018x}\t{addr:#08x}\t{addr + size:#08x}\t{size}\t{classification}")
        assert addr % align == 0
        span = addr, addr + size
        assert not any(overlaps(span, old) for old in spans)
        spans.append(span)
        clauses.append((ident, addr))
        print(f"{idx}\t{ident:#018x}\t{addr:#08x}\t{size}\t{align}\t{int(writable)}\t{evidence}\t{hashlib.sha256(data).hexdigest()}")

    mir = {path.stem: path.read_text() for path in (OPT / "src").glob("Mir*.antt")}
    for idx, owner, items in ((LEDGER, "Mir2", [214, 216, 217, 218, 219, 223]),
                              (HEAP, "Mir1", [3, 4, 5, 6])):
        ident = rows[idx]["id_decimal"]
        mentions = [(mod, re.match(r"item(\d+)", line)[1]) for mod, file in mir.items()
                    for line in file.splitlines() if re.search(rf"\b{ident}\b", line)]
        assert set(mentions) == {(owner, str(i)) for i in items} | {tuple(re.sub(r"\.item", ".", rows[idx]["optimizer_term"]).split("."))}
        for item in items:
            body = re.search(rf"^item{item} = .*body = (.*)$", mir[owner], re.M)[1]
            pointer, borrow = re.match(rf"\(\(M.seq \(\(M.assign (\d+)\) \(M.static_pointer {ident}\)\)\) \(\(M.seq \(\(M.assign (\d+)\) \(M.address_of ", body).groups()
            assert len(re.findall(rf"\b{pointer}\b", body)) >= 2
            pointer_roles = ("copy", "move", "local", "variable", "assign")
            assert re.findall(rf"M\.({'|'.join(pointer_roles)}) ({pointer})\b", body) == [("assign", pointer), ("copy", pointer)]
            borrow_uses = re.findall(rf"M\.({'|'.join(pointer_roles)}) ({borrow})\b", body)
            if idx == LEDGER:
                assert borrow_uses == [("assign", borrow)]
            else:
                assert borrow_uses == [("assign", borrow), ("copy", borrow)]
                callee = re.search(rf"\(M.function (\d+)\) nil\)\) \(\(cons \(M.copy {borrow}\)\)", body)[1]
                crates = (OPT / "src/Crates.antt").read_text()
                mod, target = re.search(rf"\{{0 = {callee}; 1 = (Mir\d+)\.(item\d+)\}}", crates).groups()
                receiver_body = re.search(rf"^{target} = .*body = (.*)$", mir[mod], re.M)[1]
                assert not re.search(rf"M\.({'|'.join(pointer_roles)}) 0\b", receiver_body)
                assert "M.static_pointer 6517731596697478926" in receiver_body
    (WORK / "placements.tsv").write_text("".join(f"{ident:#018x}\t{addr:#08x}\n" for ident, addr in clauses))
    (WORK / "initializer-inventory.tsv").write_text("\n".join(inventory) + "\n")
    print("PASS 29 exact ELF symbols and payloads, 2 absent symbols with MIR use checks and candidate placements")


if __name__ == "__main__":
    main()

