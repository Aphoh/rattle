#!/usr/bin/env python3
"""Generate kernel-checked AnTT litmus conformance proofs (AArch64.MemoryModel.HerdLitmus)
cross-checked against herdtools7's `catalogue/aarch64/tests/kinds.txt`.

External herdtools7 data is used ONLY to verify expected Allowed/Forbidden verdicts; the
generated AnTT file imports only AArch64.MemoryModel.{Model,Rel} and standard library modules,
stays completely axiom-free, and checks on both `antt-core` kernels (`new` and `proved`).
"""
from __future__ import annotations

import os
import sys
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple

KINDS_TXT = "/home/ubuntu/repos/oracles/herdtools7/catalogue/aarch64/tests/kinds.txt"
OUT_ANTT = "/home/ubuntu/repos/rattle/arm64-model/antt/AArch64/MemoryModel/HerdLitmus.antt"


def load_herd_kinds(path: str) -> Dict[str, str]:
    kinds: Dict[str, str] = {}
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split()
            if len(parts) >= 2:
                kinds[parts[0]] = parts[1]
    return kinds


@dataclass
class Ev:
    name: str
    tid: Optional[int]  # None = init write
    loc: Optional[int]  # None = fence
    kind: str           # e.g. "Wr PlainW false", "Rd Acq false", "Fence DmbFull"
    val: int = 0

    def is_read(self) -> bool:
        return self.kind.startswith("Rd ")

    def is_write(self) -> bool:
        return self.kind.startswith("Wr ")

    def is_acq(self) -> bool:
        return self.kind.startswith("Rd Acq ")

    def is_acqpc(self) -> bool:
        return self.kind.startswith("Rd AcqPC ")

    def is_acq_or_pc(self) -> bool:
        return self.is_acq() or self.is_acqpc()

    def is_rel(self) -> bool:
        return self.kind.startswith("Wr RelW ")

    def is_dmb_full(self) -> bool:
        return self.kind == "Fence DmbFull"

    def is_dmb_ld(self) -> bool:
        return self.kind == "Fence DmbLd"

    def is_dmb_st(self) -> bool:
        return self.kind == "Fence DmbSt"

    def is_isb(self) -> bool:
        return self.kind == "Fence Isb"


@dataclass
class LitmusTest:
    # Theorem suffix, e.g. "mp_dmb_sys"
    slug: str
    # Name in herdtools7's catalogue/aarch64/tests/kinds.txt (None if classic MCA test not in that file)
    herd_name: Optional[str]
    verdict: str  # "Allowed" or "Forbidden"
    events: List[Ev]
    po: List[Tuple[str, str]]
    rf: List[Tuple[str, str]]
    co: List[Tuple[str, str]]
    addr: List[Tuple[str, str]] = field(default_factory=list)
    data: List[Tuple[str, str]] = field(default_factory=list)
    ctrl: List[Tuple[str, str]] = field(default_factory=list)
    rmw: List[Tuple[str, str]] = field(default_factory=list)
    # For Forbidden tests: ("External", [edge_spec, ...]) | ("Internal", [edge_spec, ...]) | ("Atomic", (r, w, w0, w'))
    refutation: Optional[Tuple] = None
    # For Allowed tests: explicit ranking or auto-computed
    rank: Optional[Dict[str, int]] = None


def build_tests() -> List[LitmusTest]:
    tests: List[LitmusTest] = []

    def add(t: LitmusTest) -> None:
        tests.append(t)

    # ------------------------------------------------------------------
    # 1. MP family
    # ------------------------------------------------------------------
    # MP (Allowed)
    add(LitmusTest(
        slug="mp_plain", herd_name="MP", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    # MP+dmb.sy+po (Allowed)
    add(LitmusTest(
        slug="mp_dmbsy_po", herd_name="MP+dmb.sy+po", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    # MP+po+dmb.sy (Allowed)
    add(LitmusTest(
        slug="mp_po_dmbsy", herd_name="MP+po+dmb.sy", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "F1"), ("F1", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    # MP+dmb.sys (Forbidden)
    add(LitmusTest(
        slug="mp_dmb_sys", herd_name="MP+dmb.sys", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"),
            ("Ry1", "F1"), ("F1", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_full", "Ry1", "F1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # MP+rel+acq (Forbidden)
    add(LitmusTest(
        slug="mp_rel_acq", herd_name="MP+rel+acq", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr RelW false", 1),
            Ev("Ry1", 1, 1, "Rd Acq false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("po_rel", "Wx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acq_po", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # MP+rel+acqpc (Forbidden — LDAPR still orders [Q];po)
    add(LitmusTest(
        slug="mp_rel_acqpc", herd_name="MP+rel+acqpc", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr RelW false", 1),
            Ev("Ry1", 1, 1, "Rd AcqPC false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("po_rel", "Wx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acqpc_po", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # MP+dmb.st+dmb.ld (Forbidden)
    add(LitmusTest(
        slug="mp_dmbst_dmbld", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbSt", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbLd", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"),
            ("Ry1", "F1"), ("F1", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("dmb_st", "Wx1", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_ld", "Ry1", "F1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # MP+dmb.sy+addr (Forbidden)
    add(LitmusTest(
        slug="mp_dmbsy_addr", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        addr=[("Ry1", "Rx0")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("addr", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # MP+dmb.sy+ctrlisb (Forbidden)
    add(LitmusTest(
        slug="mp_dmbsy_ctrlisb", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence Isb", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"),
            ("Ry1", "F1"), ("F1", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        ctrl=[("Ry1", "F1"), ("Ry1", "Rx0")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("ctrl_isb_r", "Ry1", "F1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 2. SB family
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="sb_plain", herd_name="SB", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Ry0", 0, 1, "Rd PlainR false", 0),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Ry0"), ("Wy1", "Rx0")],
        rf=[("Iy", "Ry0"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="sb_dmbsy_po", herd_name="SB+dmb.sy+po", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Ry0", 0, 1, "Rd PlainR false", 0),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Ry0"), ("Wx1", "Ry0"), ("Wy1", "Rx0")],
        rf=[("Iy", "Ry0"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="sb_dmb_sys", herd_name="SB+dmb.sys", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Ry0", 0, 1, "Rd PlainR false", 0),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Ry0"), ("Wx1", "Ry0"),
            ("Wy1", "F1"), ("F1", "Rx0"), ("Wy1", "Rx0")],
        rf=[("Iy", "Ry0"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Ry0"),
            ("fre", "Ry0", "Iy", "Wy1"),
            ("dmb_full", "Wy1", "F1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # SB+dmb.sy+rel-acq (Forbidden: [L];po;[A] is in bob!)
    add(LitmusTest(
        slug="sb_dmbsy_rel_acq", herd_name="SB+dmb.sy+rel-acq", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Ry0", 0, 1, "Rd PlainR false", 0),
            Ev("Wy1", 1, 1, "Wr RelW false", 1),
            Ev("Rx0", 1, 0, "Rd Acq false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Ry0"), ("Wx1", "Ry0"), ("Wy1", "Rx0")],
        rf=[("Iy", "Ry0"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Ry0"),
            ("fre", "Ry0", "Iy", "Wy1"),
            ("rel_acq", "Wy1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # SB+dmb.sy+rel-acqpc (Allowed: [L];po;[Q] is NOT in bob!)
    add(LitmusTest(
        slug="sb_dmbsy_rel_acqpc", herd_name="SB+dmb.sy+rel-acqpc", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Ry0", 0, 1, "Rd PlainR false", 0),
            Ev("Wy1", 1, 1, "Wr RelW false", 1),
            Ev("Rx0", 1, 0, "Rd AcqPC false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Ry0"), ("Wx1", "Ry0"), ("Wy1", "Rx0")],
        rf=[("Iy", "Ry0"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    # ------------------------------------------------------------------
    # 3. LB family
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="lb_plain", herd_name="LB", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="lb_dmbsy_po", herd_name="LB+dmb.sy+po", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "F0"), ("F0", "Wy1"), ("Rx1", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="lb_dmb_sys", herd_name="LB+dmb.sys", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "F0"), ("F0", "Wy1"), ("Rx1", "Wy1"),
            ("Ry1", "F1"), ("F1", "Wx1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("dmb_full", "Rx1", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_full", "Ry1", "F1", "Wx1"),
            ("rfe", "Wx1", "Rx1"),
        ]),
    ))

    add(LitmusTest(
        slug="lb_datas", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        data=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        refutation=("External", [
            ("data", "Rx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("data", "Ry1", "Wx1"),
            ("rfe", "Wx1", "Rx1"),
        ]),
    ))

    add(LitmusTest(
        slug="lb_addrs", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        addr=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        refutation=("External", [
            ("addr", "Rx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("addr", "Ry1", "Wx1"),
            ("rfe", "Wx1", "Rx1"),
        ]),
    ))

    add(LitmusTest(
        slug="lb_ctrls", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        ctrl=[("Rx1", "Wy1"), ("Ry1", "Wx1")],
        refutation=("External", [
            ("ctrl_w", "Rx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("ctrl_w", "Ry1", "Wx1"),
            ("rfe", "Wx1", "Rx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 4. 2+2W family
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="two_plus_two_w", herd_name="2+2W", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "Wy1"), ("Wy2", "Wx1")],
        rf=[],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"),
            ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
    ))

    add(LitmusTest(
        slug="two_plus_two_w_dmbsy_po", herd_name="2+2W+dmb.sy+po", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "F0"), ("F0", "Wy1"), ("Wx2", "Wy1"), ("Wy2", "Wx1")],
        rf=[],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"),
            ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
    ))

    add(LitmusTest(
        slug="two_plus_two_w_dmb_sys", herd_name="2+2W+dmb.sys", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "F0"), ("F0", "Wy1"), ("Wx2", "Wy1"),
            ("Wy2", "F1"), ("F1", "Wx1"), ("Wy2", "Wx1")],
        rf=[],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"),
            ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
        refutation=("External", [
            ("dmb_full", "Wx2", "F0", "Wy1"),
            ("coe", "Wy1", "Wy2"),
            ("dmb_full", "Wy2", "F1", "Wx1"),
            ("coe", "Wx1", "Wx2"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 5. IRIW family (multi-copy atomicity!)
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="iriw_plain", herd_name=None, verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Rx1", 2, 0, "Rd PlainR false", 1),
            Ev("Ry0", 2, 1, "Rd PlainR false", 0),
            Ev("Ry1", 3, 1, "Rd PlainR false", 1),
            Ev("Rx0", 3, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Ry0"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Iy", "Ry0"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="iriw_dmb_sys", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Rx1", 2, 0, "Rd PlainR false", 1),
            Ev("F2", 2, None, "Fence DmbFull", 0),
            Ev("Ry0", 2, 1, "Rd PlainR false", 0),
            Ev("Ry1", 3, 1, "Rd PlainR false", 1),
            Ev("F3", 3, None, "Fence DmbFull", 0),
            Ev("Rx0", 3, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "F2"), ("F2", "Ry0"), ("Rx1", "Ry0"),
            ("Ry1", "F3"), ("F3", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Iy", "Ry0"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("rfe", "Wx1", "Rx1"),
            ("dmb_full", "Rx1", "F2", "Ry0"),
            ("fre", "Ry0", "Iy", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_full", "Ry1", "F3", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    add(LitmusTest(
        slug="iriw_addrs", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Rx1", 2, 0, "Rd PlainR false", 1),
            Ev("Ry0", 2, 1, "Rd PlainR false", 0),
            Ev("Ry1", 3, 1, "Rd PlainR false", 1),
            Ev("Rx0", 3, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Ry0"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Iy", "Ry0"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        addr=[("Rx1", "Ry0"), ("Ry1", "Rx0")],
        refutation=("External", [
            ("rfe", "Wx1", "Rx1"),
            ("addr", "Rx1", "Ry0"),
            ("fre", "Ry0", "Iy", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("addr", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    add(LitmusTest(
        slug="iriw_acqs", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Rx1", 2, 0, "Rd Acq false", 1),
            Ev("Ry0", 2, 1, "Rd PlainR false", 0),
            Ev("Ry1", 3, 1, "Rd Acq false", 1),
            Ev("Rx0", 3, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Ry0"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Iy", "Ry0"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("rfe", "Wx1", "Rx1"),
            ("acq_po", "Rx1", "Ry0"),
            ("fre", "Ry0", "Iy", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acq_po", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 6. WRC family (multi-copy atomicity!)
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="wrc_plain", herd_name=None, verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Rx1", 1, 0, "Rd PlainR false", 1),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Ry1", 2, 1, "Rd PlainR false", 1),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="wrc_dmb_sys", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Rx1", 1, 0, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Ry1", 2, 1, "Rd PlainR false", 1),
            Ev("F2", 2, None, "Fence DmbFull", 0),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "F1"), ("F1", "Wy1"), ("Rx1", "Wy1"),
            ("Ry1", "F2"), ("F2", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("rfe", "Wx1", "Rx1"),
            ("dmb_full", "Rx1", "F1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_full", "Ry1", "F2", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    add(LitmusTest(
        slug="wrc_addrs", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Rx1", 1, 0, "Rd PlainR false", 1),
            Ev("Wy1", 1, 1, "Wr PlainW false", 1),
            Ev("Ry1", 2, 1, "Rd PlainR false", 1),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        addr=[("Rx1", "Wy1"), ("Ry1", "Rx0")],
        refutation=("External", [
            ("rfe", "Wx1", "Rx1"),
            ("addr", "Rx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("addr", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    add(LitmusTest(
        slug="wrc_rel_acq", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Rx1", 1, 0, "Rd PlainR false", 1),
            Ev("Wy1", 1, 1, "Wr RelW false", 1),
            Ev("Ry1", 2, 1, "Rd Acq false", 1),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1")],
        refutation=("External", [
            ("rfe", "Wx1", "Rx1"),
            ("po_rel", "Rx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acq_po", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 7. ISA2 family
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="isa2_plain", herd_name=None, verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Iz", None, 2, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wz1", 1, 2, "Wr PlainW false", 1),
            Ev("Rz1", 2, 2, "Rd PlainR false", 1),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Wz1"), ("Rz1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Wz1", "Rz1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Iz", "Wz1")],
    ))

    add(LitmusTest(
        slug="isa2_dmb_sys", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Iz", None, 2, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Wz1", 1, 2, "Wr PlainW false", 1),
            Ev("Rz1", 2, 2, "Rd PlainR false", 1),
            Ev("F2", 2, None, "Fence DmbFull", 0),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"),
            ("Ry1", "F1"), ("F1", "Wz1"), ("Ry1", "Wz1"),
            ("Rz1", "F2"), ("F2", "Rx0"), ("Rz1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Wz1", "Rz1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Iz", "Wz1")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_full", "Ry1", "F1", "Wz1"),
            ("rfe", "Wz1", "Rz1"),
            ("dmb_full", "Rz1", "F2", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    add(LitmusTest(
        slug="isa2_rel_acq_acq", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Iz", None, 2, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr RelW false", 1),
            Ev("Ry1", 1, 1, "Rd Acq false", 1),
            Ev("Wz1", 1, 2, "Wr PlainW false", 1),
            Ev("Rz1", 2, 2, "Rd Acq false", 1),
            Ev("Rx0", 2, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Wz1"), ("Rz1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Wz1", "Rz1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Iz", "Wz1")],
        refutation=("External", [
            ("po_rel", "Wx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acq_po", "Ry1", "Wz1"),
            ("rfe", "Wz1", "Rz1"),
            ("acq_po", "Rz1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 8. S family
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="s_plain", herd_name="S", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="s_dmbsy_po", herd_name="S+dmb.sy+po", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "F0"), ("F0", "Wy1"), ("Wx2", "Wy1"), ("Ry1", "Wx1")],
        rf=[("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="s_po_dmbsy", herd_name="S+po+dmb.sy", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "Wy1"), ("Ry1", "F1"), ("F1", "Wx1"), ("Ry1", "Wx1")],
        rf=[("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"), ("Iy", "Wy1")],
    ))

    add(LitmusTest(
        slug="s_dmb_sys", herd_name="S+dmb.sys", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR false", 1),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Wx2", "F0"), ("F0", "Wy1"), ("Wx2", "Wy1"),
            ("Ry1", "F1"), ("F1", "Wx1"), ("Ry1", "Wx1")],
        rf=[("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Wx1", "Wx2"), ("Ix", "Wx2"), ("Iy", "Wy1")],
        refutation=("External", [
            ("dmb_full", "Wx2", "F0", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("dmb_full", "Ry1", "F1", "Wx1"),
            ("coe", "Wx1", "Wx2"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 9. R family
    # ------------------------------------------------------------------
    add(LitmusTest(
        slug="r_plain", herd_name="R", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Wy2", "Rx0")],
        rf=[("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
    ))

    add(LitmusTest(
        slug="r_dmbsy_po", herd_name="R+dmb.sy+po", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"), ("Wy2", "Rx0")],
        rf=[("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
    ))

    add(LitmusTest(
        slug="r_po_dmbsy", herd_name="R+po+dmb.sy", verdict="Allowed",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Wy2", "F1"), ("F1", "Rx0"), ("Wy2", "Rx0")],
        rf=[("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
    ))

    add(LitmusTest(
        slug="r_dmb_sys", herd_name="R+dmb.sys", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("F0", 0, None, "Fence DmbFull", 0),
            Ev("Wy1", 0, 1, "Wr PlainW false", 1),
            Ev("Wy2", 1, 1, "Wr PlainW false", 2),
            Ev("F1", 1, None, "Fence DmbFull", 0),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "F0"), ("F0", "Wy1"), ("Wx1", "Wy1"),
            ("Wy2", "F1"), ("F1", "Rx0"), ("Wy2", "Rx0")],
        rf=[("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
        refutation=("External", [
            ("dmb_full", "Wx1", "F0", "Wy1"),
            ("coe", "Wy1", "Wy2"),
            ("dmb_full", "Wy2", "F1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 10. Coherence (SC-per-location / Internal axiom!)
    # ------------------------------------------------------------------
    # CoRR (Forbidden): T0: W[x]=1; T1: R[x]=1 -> R[x]=0 (po-loc ; fr ; rf cycle)
    add(LitmusTest(
        slug="corr", herd_name="CoRR", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Rx1", 1, 0, "Rd PlainR false", 1),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Rx1", "Rx0")],
        rf=[("Wx1", "Rx1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1")],
        refutation=("Internal", [
            ("po_loc", "Rx1", "Rx0", 0),
            ("fr", "Rx0", "Ix", "Wx1"),
            ("rf", "Wx1", "Rx1"),
        ]),
    ))

    # CoWW (Forbidden): T0: W[x]=1 -> W[x]=2 with co: W2 -> W1 (po-loc ; co cycle)
    add(LitmusTest(
        slug="coww", herd_name="CoWW", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
        ],
        po=[("Wx1", "Wx2")],
        rf=[],
        co=[("Ix", "Wx2"), ("Wx2", "Wx1"), ("Ix", "Wx1")],
        refutation=("Internal", [
            ("po_loc", "Wx1", "Wx2", 0),
            ("co", "Wx2", "Wx1"),
        ]),
    ))

    # CoRW1 (Forbidden): T0: R[x]=1 -> W[x]=1 reading from own later write (po-loc ; rf cycle)
    add(LitmusTest(
        slug="corw1", herd_name="CoRW1", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wx1")],
        rf=[("Wx1", "Rx1")],
        co=[("Ix", "Wx1")],
        refutation=("Internal", [
            ("po_loc", "Rx1", "Wx1", 0),
            ("rf", "Wx1", "Rx1"),
        ]),
    ))

    # CoRW2 (Forbidden): T0: R[x]=1 -> W[x]=2; T1: W[x]=1 with co: W2 -> W1 (po-loc ; co ; rf cycle)
    add(LitmusTest(
        slug="corw2", herd_name="CoRW2", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wx2", 0, 0, "Wr PlainW false", 2),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wx2")],
        rf=[("Wx1", "Rx1")],
        co=[("Ix", "Wx2"), ("Wx2", "Wx1"), ("Ix", "Wx1")],
        refutation=("Internal", [
            ("po_loc", "Rx1", "Wx2", 0),
            ("co", "Wx2", "Wx1"),
            ("rf", "Wx1", "Rx1"),
        ]),
    ))

    # CoWR (Forbidden): T0: W[x]=1 -> R[x]=0 reading init (po-loc ; fr cycle)
    add(LitmusTest(
        slug="cowr", herd_name="CoWR", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Rx0", 0, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Rx0")],
        rf=[("Ix", "Rx0")],
        co=[("Ix", "Wx1")],
        refutation=("Internal", [
            ("po_loc", "Wx1", "Rx0", 0),
            ("fr", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # ------------------------------------------------------------------
    # 11. Exclusives & LSE RMW (CAS, SWP, LDXR/STXR)
    # ------------------------------------------------------------------
    # MP+rel+CASacq-ok (Forbidden)
    add(LitmusTest(
        slug="mp_rel_casacq_ok", herd_name="MP+rel+CASacq-ok", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr RelW false", 1),
            Ev("Ry1", 1, 1, "Rd Acq true", 1),
            Ev("Wy2", 1, 1, "Wr PlainW true", 2),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Wy2"), ("Wy2", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
        rmw=[("Ry1", "Wy2")],
        refutation=("External", [
            ("po_rel", "Wx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acq_po", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # MP+rel+SWPacq (Forbidden)
    add(LitmusTest(
        slug="mp_rel_swpacq", herd_name="MP+rel+SWPacq", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Wx1", 0, 0, "Wr PlainW false", 1),
            Ev("Wy1", 0, 1, "Wr RelW false", 1),
            Ev("Ry1", 1, 1, "Rd Acq true", 1),
            Ev("Wy2", 1, 1, "Wr PlainW true", 2),
            Ev("Rx0", 1, 0, "Rd PlainR false", 0),
        ],
        po=[("Wx1", "Wy1"), ("Ry1", "Wy2"), ("Wy2", "Rx0"), ("Ry1", "Rx0")],
        rf=[("Wy1", "Ry1"), ("Ix", "Rx0")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
        rmw=[("Ry1", "Wy2")],
        refutation=("External", [
            ("po_rel", "Wx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("acq_po", "Ry1", "Rx0"),
            ("fre", "Rx0", "Ix", "Wx1"),
        ]),
    ))

    # LB+rel+CAS (Forbidden: T0 R[x]=1 -> STLR[y]=1; T1 CAS(y, 1->2) -> W[x]=1 via aob/ctrl or rmw+rfe)
    # Specifically in LB+rel+CAS: T0: R[x]=1 ; STLR[y]=1; T1: CAS(y, 1->2) where W[x] is data-dep on R[y]
    # Even simpler direct rmw cycle: T0: R[x]=1 ; STLR[y]=1; T1: R_rmw[y]=1 --rmw--> W_rmw[x]=1 (or CAS on y + data to W[x])
    add(LitmusTest(
        slug="lb_rel_cas", herd_name="LB+rel+CAS", verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("Iy", None, 1, "Wr PlainW false", 0),
            Ev("Rx1", 0, 0, "Rd PlainR false", 1),
            Ev("Wy1", 0, 1, "Wr RelW false", 1),
            Ev("Ry1", 1, 1, "Rd PlainR true", 1),
            Ev("Wy2", 1, 1, "Wr PlainW true", 2),
            Ev("Wx1", 1, 0, "Wr PlainW false", 1),
        ],
        po=[("Rx1", "Wy1"), ("Ry1", "Wy2"), ("Wy2", "Wx1"), ("Ry1", "Wx1")],
        rf=[("Wx1", "Rx1"), ("Wy1", "Ry1")],
        co=[("Ix", "Wx1"), ("Iy", "Wy1"), ("Wy1", "Wy2"), ("Iy", "Wy2")],
        data=[("Ry1", "Wx1")],
        rmw=[("Ry1", "Wy2")],
        refutation=("External", [
            ("po_rel", "Rx1", "Wy1"),
            ("rfe", "Wy1", "Ry1"),
            ("data", "Ry1", "Wx1"),
            ("rfe", "Wx1", "Rx1"),
        ]),
    ))

    # LDXR/STXR exclusive atomicity (Forbidden via Atomic axiom)
    add(LitmusTest(
        slug="ldxr_stxr_excl", herd_name=None, verdict="Forbidden",
        events=[
            Ev("Ix", None, 0, "Wr PlainW false", 0),
            Ev("R0", 0, 0, "Rd PlainR true", 0),
            Ev("W0", 0, 0, "Wr PlainW true", 1),
            Ev("R1", 1, 0, "Rd PlainR true", 0),
            Ev("W1", 1, 0, "Wr PlainW true", 2),
        ],
        po=[("R0", "W0"), ("R1", "W1")],
        rf=[("Ix", "R0"), ("Ix", "R1")],
        co=[("Ix", "W0"), ("Ix", "W1"), ("W0", "W1")],
        rmw=[("R0", "W0"), ("R1", "W1")],
        refutation=("Atomic", ("R1", "W1", "Ix", "W0")),
    ))

    return tests


def compute_rank(t: LitmusTest) -> Dict[str, int]:
    """Compute a strict topological ranking over all edges of `internalRel` and `obBase`."""
    ev_map = {e.name: e for e in t.events}
    po_set = set(t.po)
    rf_set = set(t.rf)
    co_set = set(t.co)
    fr_set = set()
    for w, r in t.rf:
        for w2, w3 in t.co:
            if w2 == w:
                fr_set.add((r, w3))

    def is_int(a: str, b: str) -> bool:
        ta, tb = ev_map[a].tid, ev_map[b].tid
        return ta is not None and ta == tb

    edges = set()
    # Internal: po-loc ∪ fr ∪ co ∪ rf
    for a, b in po_set:
        la, lb = ev_map[a].loc, ev_map[b].loc
        if la is not None and la == lb:
            edges.add((a, b))
    edges |= rf_set | co_set | fr_set
    # dob
    edges |= set(t.addr) | set(t.data)
    for a, b in t.ctrl:
        if ev_map[b].is_write():
            edges.add((a, b))
    # aob
    edges |= set(t.rmw)
    # bob
    for a, f in po_set:
        if ev_map[f].is_dmb_full():
            for f2, b in po_set:
                if f2 == f:
                    edges.add((a, b))
        if ev_map[f].is_dmb_ld() and ev_map[a].is_read():
            for f2, b in po_set:
                if f2 == f:
                    edges.add((a, b))
        if ev_map[f].is_dmb_st() and ev_map[a].is_write():
            for f2, b in po_set:
                if f2 == f and ev_map[b].is_write():
                    edges.add((a, b))
    for a, b in po_set:
        if ev_map[a].is_rel() and ev_map[b].is_acq():
            edges.add((a, b))
        if ev_map[a].is_acq_or_pc():
            edges.add((a, b))
        if ev_map[b].is_rel():
            edges.add((a, b))
            for b2, c in co_set:
                if b2 == b and is_int(b2, c):
                    edges.add((a, c))

    # Kahn topological sort
    names = [e.name for e in t.events]
    indeg = {n: 0 for n in names}
    adj: Dict[str, List[str]] = {n: [] for n in names}
    for a, b in edges:
        adj[a].append(b)
        indeg[b] += 1
    q = [n for n in names if indeg[n] == 0]
    order: List[str] = []
    while q:
        u = q.pop(0)
        order.append(u)
        for v in adj[u]:
            indeg[v] -= 1
            if indeg[v] == 0:
                q.append(v)
    if len(order) != len(names):
        raise RuntimeError(f"Cycle detected in supposedly Allowed test {t.slug}! edges={edges}")
    return {n: i for i, n in enumerate(order)}


def emit_rel_table(fn_name: str, ty: str, pairs: List[Tuple[str, str]], pfx: str) -> str:
    lines = [f"abbrev {fn_name} : Rel {ty}"]
    for a, b in pairs:
        lines.append(f"{fn_name} {pfx}_{a} {pfx}_{b} = Unit {{0}}")
    lines.append(f"{fn_name} _ _ = ⊥")
    return "\n".join(lines)


def emit_pair_lt(fn_name: str, rel_name: str, rank_name: str, ty: str,
                 names: List[str], pairs: List[Tuple[str, str]], pfx: str) -> str:
    pair_set = set(pairs)
    lines = [f"{fn_name} : (x y : {ty}) → {rel_name} x y → {rank_name} x < {rank_name} y"]
    if not pair_set:
        lines.append(f"{fn_name} _ _ h = absurd h")
        return "\n".join(lines)
    for a in names:
        outs = [b for b in names if (a, b) in pair_set]
        if not outs:
            lines.append(f"{fn_name} {pfx}_{a} _ h = absurd h")
        else:
            for b in names:
                if (a, b) in pair_set:
                    lines.append(f"{fn_name} {pfx}_{a} {pfx}_{b} _ = omega")
                else:
                    lines.append(f"{fn_name} {pfx}_{a} {pfx}_{b} h = absurd h")
    return "\n".join(lines)


def emit_fr_lt(slug: str, ty: str, names: List[str], rf: List[Tuple[str, str]],
               co: List[Tuple[str, str]], pfx: str) -> str:
    rf_set = set(rf)
    co_set = set(co)
    lines = [f"{slug}_fr_step : (w x y : {ty}) → {slug}Rf w x → {slug}Co w y → {slug}Rank x < {slug}Rank y"]
    for w in names:
        r_outs = [x for x in names if (w, x) in rf_set]
        c_outs = [y for y in names if (w, y) in co_set]
        if not r_outs:
            lines.append(f"{slug}_fr_step {pfx}_{w} _ _ r _ = absurd r")
        elif not c_outs:
            lines.append(f"{slug}_fr_step {pfx}_{w} _ _ _ c = absurd c")
        else:
            for x in names:
                if (w, x) not in rf_set:
                    lines.append(f"{slug}_fr_step {pfx}_{w} {pfx}_{x} _ r _ = absurd r")
                else:
                    for y in names:
                        if (w, y) in co_set:
                            lines.append(f"{slug}_fr_step {pfx}_{w} {pfx}_{x} {pfx}_{y} _ _ = omega")
                        else:
                            lines.append(f"{slug}_fr_step {pfx}_{w} {pfx}_{x} {pfx}_{y} _ c = absurd c")
    lines.append(f"{slug}_fr_lt : (x y : {ty}) → fr {slug}Exec x y → {slug}Rank x < {slug}Rank y")
    lines.append(f"{slug}_fr_lt x y (w, r, c) = {slug}_fr_step w x y r c")
    return "\n".join(lines)


def emit_no_poLoc(slug: str, ty: str, ev_map: Dict[str, Ev], names: List[str],
                  po: List[Tuple[str, str]], pfx: str) -> str:
    po_set = set(po)
    lines = [
        f"{slug}_no_poLoc : (x y : {ty}) → {slug}Po x y",
        f"    → ((a : Nat) × (({slug}Ev x).loc ≡ some a) × (({slug}Ev y).loc ≡ some a)) → ⊥",
    ]
    for a in names:
        outs = [b for b in names if (a, b) in po_set]
        if not outs:
            lines.append(f"{slug}_no_poLoc {pfx}_{a} _ p _ = p")
        else:
            for b in names:
                if (a, b) not in po_set:
                    lines.append(f"{slug}_no_poLoc {pfx}_{a} {pfx}_{b} p _ = p")
                else:
                    la, lb = ev_map[a].loc, ev_map[b].loc
                    if la is None:
                        lines.append(f"{slug}_no_poLoc {pfx}_{a} {pfx}_{b} _ (_, e1, _) = none_ne_some e1")
                    elif lb is None:
                        lines.append(f"{slug}_no_poLoc {pfx}_{a} {pfx}_{b} _ (_, _, e2) = none_ne_some e2")
                    elif la != lb:
                        lines.append(f"{slug}_no_poLoc {pfx}_{a} {pfx}_{b} _ (_, e1, e2) = omega (some-injective _ _ (e1 ∙ sym e2))")
                    else:
                        raise RuntimeError(f"po-loc edge ({a},{b}) in Allowed test {slug}")
    return "\n".join(lines)


def emit_pred_absent(fn_name: str, pred: str, ty: str, ev_name: str, names: List[str], pfx: str, is_sum: bool = False) -> str:
    lines = [f"{fn_name} : (x : {ty}) → {pred} ({ev_name} x) → ⊥"]
    for n in names:
        if is_sum:
            lines.append(f"{fn_name} {pfx}_{n} (inl h) = h")
            lines.append(f"{fn_name} {pfx}_{n} (inr h) = h")
        else:
            lines.append(f"{fn_name} {pfx}_{n} h = h")
    return "\n".join(lines)


def emit_bob_dmb_full(slug: str, ty: str, ev_map: Dict[str, Ev], names: List[str],
                      po: List[Tuple[str, str]], pfx: str) -> str:
    po_set = set(po)
    lines = [
        f"{slug}_dmbFull_lt : (x f y : {ty}) → {slug}Po x f → IsDmbFull ({slug}Ev f) → {slug}Po f y → {slug}Rank x < {slug}Rank y"
    ]
    for f in names:
        if not ev_map[f].is_dmb_full():
            lines.append(f"{slug}_dmbFull_lt _ {pfx}_{f} _ _ df _ = absurd df")
        else:
            for x in names:
                if (x, f) not in po_set:
                    lines.append(f"{slug}_dmbFull_lt {pfx}_{x} {pfx}_{f} _ p1 _ _ = absurd p1")
                else:
                    for y in names:
                        if (f, y) not in po_set:
                            lines.append(f"{slug}_dmbFull_lt {pfx}_{x} {pfx}_{f} {pfx}_{y} _ _ p2 = absurd p2")
                        else:
                            lines.append(f"{slug}_dmbFull_lt {pfx}_{x} {pfx}_{f} {pfx}_{y} _ _ _ = omega")
    return "\n".join(lines)


def emit_bob_rel_acq(slug: str, ty: str, ev_map: Dict[str, Ev], names: List[str],
                     po: List[Tuple[str, str]], pfx: str) -> str:
    po_set = set(po)
    lines = [
        f"{slug}_relAcq_lt : (x y : {ty}) → IsRel ({slug}Ev x) → {slug}Po x y → IsAcq ({slug}Ev y) → {slug}Rank x < {slug}Rank y"
    ]
    for x in names:
        if not ev_map[x].is_rel():
            lines.append(f"{slug}_relAcq_lt {pfx}_{x} _ rl _ _ = absurd rl")
        else:
            for y in names:
                if not ev_map[y].is_acq():
                    lines.append(f"{slug}_relAcq_lt {pfx}_{x} {pfx}_{y} _ _ aq = absurd aq")
                elif (x, y) not in po_set:
                    lines.append(f"{slug}_relAcq_lt {pfx}_{x} {pfx}_{y} _ p _ = absurd p")
                else:
                    lines.append(f"{slug}_relAcq_lt {pfx}_{x} {pfx}_{y} _ _ _ = omega")
    return "\n".join(lines)


def emit_bob_aq_po(slug: str, ty: str, ev_map: Dict[str, Ev], names: List[str],
                   po: List[Tuple[str, str]], pfx: str) -> str:
    po_set = set(po)
    lines = [
        f"{slug}_aqPo_lt : (x y : {ty}) → IsAcqOrPC ({slug}Ev x) → {slug}Po x y → {slug}Rank x < {slug}Rank y"
    ]
    for x in names:
        if not ev_map[x].is_acq_or_pc():
            lines.append(f"{slug}_aqPo_lt {pfx}_{x} _ (inl h) _ = absurd h")
            lines.append(f"{slug}_aqPo_lt {pfx}_{x} _ (inr h) _ = absurd h")
        else:
            for y in names:
                if (x, y) not in po_set:
                    lines.append(f"{slug}_aqPo_lt {pfx}_{x} {pfx}_{y} _ p = absurd p")
                else:
                    lines.append(f"{slug}_aqPo_lt {pfx}_{x} {pfx}_{y} _ _ = omega")
    return "\n".join(lines)


def emit_bob_po_rel(slug: str, ty: str, ev_map: Dict[str, Ev], names: List[str],
                    po: List[Tuple[str, str]], pfx: str) -> str:
    po_set = set(po)
    lines = [
        f"{slug}_poRel_lt : (x y : {ty}) → {slug}Po x y → IsRel ({slug}Ev y) → {slug}Rank x < {slug}Rank y"
    ]
    for y in names:
        if not ev_map[y].is_rel():
            lines.append(f"{slug}_poRel_lt _ {pfx}_{y} _ rl = absurd rl")
        else:
            for x in names:
                if (x, y) not in po_set:
                    lines.append(f"{slug}_poRel_lt {pfx}_{x} {pfx}_{y} p _ = absurd p")
                else:
                    lines.append(f"{slug}_poRel_lt {pfx}_{x} {pfx}_{y} _ _ = omega")
    return "\n".join(lines)


def emit_bob_po_rel_coi(slug: str, ty: str, ev_map: Dict[str, Ev], names: List[str],
                        po: List[Tuple[str, str]], co: List[Tuple[str, str]], pfx: str) -> str:
    po_set = set(po)
    co_set = set(co)
    lines = [
        f"{slug}_poRelCoi_lt : (x b y : {ty}) → {slug}Po x b → IsRel ({slug}Ev b) → {slug}Co b y → {slug}Rank x < {slug}Rank y"
    ]
    for b in names:
        if not ev_map[b].is_rel():
            lines.append(f"{slug}_poRelCoi_lt _ {pfx}_{b} _ _ rl _ = absurd rl")
        else:
            for x in names:
                if (x, b) not in po_set:
                    lines.append(f"{slug}_poRelCoi_lt {pfx}_{x} {pfx}_{b} _ p _ _ = absurd p")
                else:
                    for y in names:
                        if (b, y) not in co_set:
                            lines.append(f"{slug}_poRelCoi_lt {pfx}_{x} {pfx}_{b} {pfx}_{y} _ _ c = absurd c")
                        else:
                            lines.append(f"{slug}_poRelCoi_lt {pfx}_{x} {pfx}_{b} {pfx}_{y} _ _ _ = omega")
    return "\n".join(lines)


def emit_test(t: LitmusTest) -> str:
    slug = t.slug
    pfx = slug
    ty = "".join(w.capitalize() for w in slug.split("_")) + "E"
    ev_map = {e.name: e for e in t.events}
    names = [e.name for e in t.events]

    out: List[str] = []
    herd_note = f"herd7 `{t.herd_name}`" if t.herd_name else f"ARMv8 MCA `{slug}`"
    out.append(f"-- {herd_note}: {t.verdict}")
    out.append(f"pub data {ty} : Type 0 where")
    out.append("  " + " ".join(f"{pfx}_{n}" for n in names) + f" : {ty}")
    out.append("")
    out.append(f"abbrev {slug}Ev : {ty} → Event")
    for e in t.events:
        tid_s = "none" if e.tid is None else f"some {e.tid}"
        loc_s = "none" if e.loc is None else f"some {e.loc}"
        out.append(f"{slug}Ev {pfx}_{e.name} = record {{ tid = {tid_s}; loc = {loc_s}; kind = {e.kind}; val = {e.val} }}")
    out.append("")
    out.append(emit_rel_table(f"{slug}Po", ty, t.po, pfx))
    out.append("")
    out.append(emit_rel_table(f"{slug}Rf", ty, t.rf, pfx))
    out.append("")
    out.append(emit_rel_table(f"{slug}Co", ty, t.co, pfx))
    if t.addr:
        out.append("")
        out.append(emit_rel_table(f"{slug}Addr", ty, t.addr, pfx))
    if t.data:
        out.append("")
        out.append(emit_rel_table(f"{slug}Data", ty, t.data, pfx))
    if t.ctrl:
        out.append("")
        out.append(emit_rel_table(f"{slug}Ctrl", ty, t.ctrl, pfx))
    if t.rmw:
        out.append("")
        out.append(emit_rel_table(f"{slug}Rmw", ty, t.rmw, pfx))
    out.append("")
    addr_ref = f"{slug}Addr" if t.addr else "Empty"
    data_ref = f"{slug}Data" if t.data else "Empty"
    ctrl_ref = f"{slug}Ctrl" if t.ctrl else "Empty"
    rmw_ref = f"{slug}Rmw" if t.rmw else "Empty"
    out.append(f"abbrev pub {slug}Exec : Execution {ty}")
    out.append(f"{slug}Exec = record {{")
    out.append(f"  ev = {slug}Ev; po = {slug}Po; rf = {slug}Rf; co = {slug}Co;")
    out.append(f"  addr = {addr_ref}; dataDep = {data_ref}; ctrl = {ctrl_ref}; rmw = {rmw_ref} }}")
    out.append("")

    if t.verdict == "Forbidden":
        assert t.refutation is not None
        ax_kind, payload = t.refutation
        if ax_kind == "External":
            edges = payload
            out.append(f"pub {slug}_forbidden : Consistent {slug}Exec → ⊥")
            out.append(f"{slug}_forbidden (_, extAx, _) =")
            edge_vars = []
            for idx, edge in enumerate(edges, 1):
                evn = f"e{idx}"
                edge_vars.append(evn)
                ek = edge[0]
                if ek == "dmb_full":
                    _, x, f, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_dmb_full {slug}Exec {{x = {pfx}_{x}}} {{f = {pfx}_{f}}} {{y = {pfx}_{y}}} tt tt tt in")
                elif ek == "dmb_ld":
                    _, x, f, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_dmb_ld {slug}Exec {{x = {pfx}_{x}}} {{f = {pfx}_{f}}} {{y = {pfx}_{y}}} tt tt tt tt in")
                elif ek == "dmb_st":
                    _, x, f, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_dmb_st {slug}Exec {{x = {pfx}_{x}}} {{f = {pfx}_{f}}} {{y = {pfx}_{y}}} tt tt tt tt tt in")
                elif ek == "po_rel":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_po_rel {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} tt tt in")
                elif ek == "acq_po":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_acq_po {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} (inl tt) tt in")
                elif ek == "acqpc_po":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_acq_po {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} (inr tt) tt in")
                elif ek == "rel_acq":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_rel_acq {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} tt tt tt in")
                elif ek == "addr":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_addr {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} tt in")
                elif ek == "data":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_data {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} tt in")
                elif ek == "ctrl_w":
                    _, x, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_ctrl_w {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} tt tt in")
                elif ek == "ctrl_isb_r":
                    _, x, f, y = edge
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_ctrl_isb_r {slug}Exec {{x = {pfx}_{x}}} {{f = {pfx}_{f}}} {{y = {pfx}_{y}}} tt tt tt tt in")
                elif ek == "rfe":
                    _, x, y = edge
                    t1, t2 = ev_map[x].tid, ev_map[y].tid
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_rfe {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} (tt, ext_of_ne_tid {{X = {slug}Exec}} {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} {{t1 = {t1}}} {{t2 = {t2}}} refl refl (λ e. omega e)) in")
                elif ek == "coe":
                    _, x, y = edge
                    t1, t2 = ev_map[x].tid, ev_map[y].tid
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{x} {pfx}_{y} = ob_coe {slug}Exec {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} (tt, ext_of_ne_tid {{X = {slug}Exec}} {{x = {pfx}_{x}}} {{y = {pfx}_{y}}} {{t1 = {t1}}} {{t2 = {t2}}} refl refl (λ e. omega e)) in")
                elif ek == "fre":
                    _, r, w, w2 = edge
                    t1, t2 = ev_map[r].tid, ev_map[w2].tid
                    out.append(f"  let {evn} : obBase {slug}Exec {pfx}_{r} {pfx}_{w2} = ob_fre {slug}Exec {{x = {pfx}_{r}}} {{y = {pfx}_{w2}}} (frI {slug}Exec {{w = {pfx}_{w}}} {{r = {pfx}_{r}}} {{w' = {pfx}_{w2}}} tt tt, ext_of_ne_tid {{X = {slug}Exec}} {{x = {pfx}_{r}}} {{y = {pfx}_{w2}}} {{t1 = {t1}}} {{t2 = {t2}}} refl refl (λ e. omega e)) in")
                else:
                    raise ValueError(f"Unknown edge kind {ek}")
            cyc = f"cycle{len(edges)}_absurd"
            out.append(f"  {cyc} extAx " + " ".join(edge_vars))
        elif ax_kind == "Internal":
            edges = payload
            out.append(f"pub {slug}_forbidden : Consistent {slug}Exec → ⊥")
            out.append(f"{slug}_forbidden (intAx, _, _) =")
            edge_vars = []
            for idx, edge in enumerate(edges, 1):
                evn = f"e{idx}"
                edge_vars.append(evn)
                ek = edge[0]
                if ek == "po_loc":
                    _, x, y, loc = edge
                    out.append(f"  let {evn} : internalRel {slug}Exec {pfx}_{x} {pfx}_{y} = inl (tt, ({loc}, refl, refl)) in")
                elif ek == "fr":
                    _, r, w, w2 = edge
                    out.append(f"  let {evn} : internalRel {slug}Exec {pfx}_{r} {pfx}_{w2} = inr (inl (inl (frI {slug}Exec {{w = {pfx}_{w}}} {{r = {pfx}_{r}}} {{w' = {pfx}_{w2}}} tt tt))) in")
                elif ek == "co":
                    _, x, y = edge
                    out.append(f"  let {evn} : internalRel {slug}Exec {pfx}_{x} {pfx}_{y} = inr (inl (inr tt)) in")
                elif ek == "rf":
                    _, x, y = edge
                    out.append(f"  let {evn} : internalRel {slug}Exec {pfx}_{x} {pfx}_{y} = inr (inr tt) in")
                else:
                    raise ValueError(f"Unknown internal edge {ek}")
            cyc = f"cycle{len(edges)}_absurd"
            out.append(f"  {cyc} intAx " + " ".join(edge_vars))
        elif ax_kind == "Atomic":
            r, w, w0, w2 = payload
            tr, tw2, tw = ev_map[r].tid, ev_map[w2].tid, ev_map[w].tid
            out.append(f"pub {slug}_forbidden : Consistent {slug}Exec → ⊥")
            out.append(f"{slug}_forbidden (_, _, atomicAx) =")
            out.append(f"  let fr1 : fre {slug}Exec {pfx}_{r} {pfx}_{w2} = (frI {slug}Exec {{w = {pfx}_{w0}}} {{r = {pfx}_{r}}} {{w' = {pfx}_{w2}}} tt tt, ext_of_ne_tid {{X = {slug}Exec}} {{x = {pfx}_{r}}} {{y = {pfx}_{w2}}} {{t1 = {tr}}} {{t2 = {tw2}}} refl refl (λ e. omega e)) in")
            out.append(f"  let co1 : coExt {slug}Exec {pfx}_{w2} {pfx}_{w} = (tt, ext_of_ne_tid {{X = {slug}Exec}} {{x = {pfx}_{w2}}} {{y = {pfx}_{w}}} {{t1 = {tw2}}} {{t2 = {tw}}} refl refl (λ e. omega e)) in")
            out.append(f"  atomic_absurd {slug}Exec atomicAx {{r = {pfx}_{r}}} {{w = {pfx}_{w}}} {{w' = {pfx}_{w2}}} tt fr1 co1")
        else:
            raise ValueError(f"Unknown axiom {ax_kind}")
    else:
        # Allowed test: compute strict topological rank and prove Consistent!
        rank = compute_rank(t)
        out.append(f"abbrev {slug}Rank : {ty} → Nat")
        for n in names:
            out.append(f"{slug}Rank {pfx}_{n} = {rank[n]}")
        out.append("")
        out.append(emit_pair_lt(f"{slug}_rf_lt", f"{slug}Rf", f"{slug}Rank", ty, names, t.rf, pfx))
        out.append("")
        out.append(emit_pair_lt(f"{slug}_co_lt", f"{slug}Co", f"{slug}Rank", ty, names, t.co, pfx))
        out.append("")
        out.append(emit_fr_lt(slug, ty, names, t.rf, t.co, pfx))
        out.append("")
        out.append(emit_no_poLoc(slug, ty, ev_map, names, t.po, pfx))
        out.append("")
        out.append(f"{slug}_int_lt : (x y : {ty}) → internalRel {slug}Exec x y → {slug}Rank x < {slug}Rank y")
        out.append(f"{slug}_int_lt x y (inl (p, sl))       = absurd ({slug}_no_poLoc x y p sl)")
        out.append(f"{slug}_int_lt x y (inr (inl (inl h))) = {slug}_fr_lt x y h")
        out.append(f"{slug}_int_lt x y (inr (inl (inr h))) = {slug}_co_lt x y h")
        out.append(f"{slug}_int_lt x y (inr (inr h))       = {slug}_rf_lt x y h")
        out.append("")
        out.append(emit_bob_dmb_full(slug, ty, ev_map, names, t.po, pfx))
        out.append("")
        out.append(emit_bob_rel_acq(slug, ty, ev_map, names, t.po, pfx))
        out.append("")
        out.append(emit_pred_absent(f"{slug}_no_dmbLd", "IsDmbLd", ty, f"{slug}Ev", names, pfx))
        out.append("")
        out.append(emit_bob_aq_po(slug, ty, ev_map, names, t.po, pfx))
        out.append("")
        out.append(emit_pred_absent(f"{slug}_no_dmbSt", "IsDmbSt", ty, f"{slug}Ev", names, pfx))
        out.append("")
        out.append(emit_bob_po_rel(slug, ty, ev_map, names, t.po, pfx))
        out.append("")
        out.append(emit_bob_po_rel_coi(slug, ty, ev_map, names, t.po, t.co, pfx))
        out.append("")
        out.append(f"{slug}_ob_lt : (x y : {ty}) → obBase {slug}Exec x y → {slug}Rank x < {slug}Rank y")
        out.append(f"{slug}_ob_lt x y (inl (inl (r, _)))       = {slug}_rf_lt x y r")
        out.append(f"{slug}_ob_lt x y (inl (inr (inl (f, _)))) = {slug}_fr_lt x y f")
        out.append(f"{slug}_ob_lt x y (inl (inr (inr (c, _)))) = {slug}_co_lt x y c")
        out.append(f"{slug}_ob_lt x y (inr (inl (inl (inl h)))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inl (inr h)))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inr (inl (_, h, _))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inr (inr (inl (_, inl h, _)))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inr (inr (inl (_, inr (_, h, _), _)))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inr (inr (inr (inl (_, h, _))))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inr (inr (inr (inr (_, inl h, _))))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inl (inr (inr (inr (inr (_, inr h, _))))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inr (inl (inl h)))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inr (inl (inr (_, (_, (_, h)), _))))) = absurd h")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inl (f, p1, (f', (e, df), p2)))))) =")
        out.append(f"  {slug}_dmbFull_lt x f y p1 df (subst (λ z. {slug}Po z y) (sym e) p2)")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inr (inl (a, (e1, rl), (b, p, (e2, aq)))))))) =")
        out.append(f"  {slug}_relAcq_lt x y rl (subst (λ z. {slug}Po x z) e2 (subst (λ z. {slug}Po z b) (sym e1) p)) (subst (λ z. IsAcq ({slug}Ev z)) e2 aq)")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inr (inr (inl (_, _, (f, _, (_, (_, dl), _))))))))) =")
        out.append(f"  absurd ({slug}_no_dmbLd f dl)")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inr (inr (inr (inl (a, (e, aq), p)))))))) =")
        out.append(f"  {slug}_aqPo_lt x y aq (subst (λ z. {slug}Po z y) (sym e) p)")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inr (inr (inr (inr (inl (_, _, (f, _, (_, (_, ds), _))))))))))) =")
        out.append(f"  absurd ({slug}_no_dmbSt f ds)")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inr (inr (inr (inr (inr (inl (b, p, (e, rl))))))))))) =")
        out.append(f"  {slug}_poRel_lt x y (subst (λ z. {slug}Po x z) e p) (subst (λ z. IsRel ({slug}Ev z)) e rl)")
        out.append(f"{slug}_ob_lt x y (inr (inr (inr (inr (inr (inr (inr (inr (inr (b, p, (b', (e, rl), (c, _)))))))))))) =")
        out.append(f"  {slug}_poRelCoi_lt x b y p rl (subst (λ z. {slug}Co z y) (sym e) c)")
        out.append("")
        out.append(f"pub {slug}_allowed : Consistent {slug}Exec")
        out.append(f"{slug}_allowed =")
        out.append(f"  (acyclic_of_rank {slug}Rank {slug}_int_lt,")
        out.append(f"   acyclic_of_rank {slug}Rank {slug}_ob_lt,")
        out.append(f"   λ _ _ (rm, _). rm)")

    return "\n".join(out)


def main() -> None:
    herd_kinds = load_herd_kinds(KINDS_TXT)
    tests = build_tests()
    checked_against_herd = 0
    for t in tests:
        if t.herd_name is not None:
            if t.herd_name not in herd_kinds:
                raise SystemExit(f"ERROR: {t.herd_name} not found in {KINDS_TXT}")
            expected = herd_kinds[t.herd_name]
            if expected != t.verdict:
                raise SystemExit(
                    f"ERROR: {t.herd_name} verdict mismatch: local={t.verdict}, herd={expected}"
                )
            checked_against_herd += 1

    header = """-- SPDX-License-Identifier: Apache-2.0
-- GENERATED by `arm64-model/conformance/gen_herd_litmus.py` — do not edit by hand.
--
-- Kernel-checked ARMv8 litmus conformance suite cross-checked against herdtools7's
-- `catalogue/aarch64/tests/kinds.txt` (Allowed / Forbidden expected outcomes under `aarch64.cat`).
-- Covers: MP, SB (incl. `LDAR` vs `LDAPR`), LB (incl. data/addr/ctrl deps), 2+2W, IRIW, WRC,
-- ISA2, S, R, Coherence (CoRR/CoWW/CoRW1/CoRW2/CoWR), and Exclusives/LSE RMW (CAS/SWP/LDXR-STXR).
use AArch64.MemoryModel.Model.{
    Acq, AcqPC, Consistent, DmbFull, DmbLd, DmbSt, Event, Execution, Fence, IsAcq, IsAcqOrPC,
    IsDmbFull, IsDmbLd, IsDmbSt, IsRel, Isb, PlainR, PlainW, Rd, RelW, Wr, atomic_absurd, coExt,
    extRel, fr, frI, fre, internalRel, obBase, ob_acq_po, ob_addr, ob_coe, ob_ctrl_isb_r,
    ob_ctrl_w, ob_data, ob_dmb_full, ob_dmb_ld, ob_dmb_st, ob_fre, ob_po_rel, ob_rel_acq, ob_rfe
}
use AArch64.MemoryModel.Rel.{
    Empty, Rel, acyclic_of_rank, cycle2_absurd, cycle3_absurd, cycle4_absurd, cycle5_absurd,
    cycle6_absurd
}
use X86.Init.{Nat, Option, false, inl, inr, none, some, true, ◌<◌, ◌≡◌}
use std.Option.{some-injective}
use std.Path.{refl, subst, sym, ◌∙◌}

ext_of_ne_tid : {E : Type 0} {X : Execution E} {x y : E} {t1 t2 : Nat}
    → (X.ev x).tid ≡ some t1 → (X.ev y).tid ≡ some t2 → (t1 ≡ t2 → ⊥) → extRel X x y
ext_of_ne_tid e1 e2 ne (t, h1, h2) =
  ne (some-injective _ _ (sym e1 ∙ h1) ∙ some-injective _ _ (sym h2 ∙ e2))

abbrev isSomeOpt : Option Nat → Type 0
isSomeOpt none = ⊥
isSomeOpt (some _) = Unit {0}

none_ne_some : {a : Nat} → none ≡ some a → ⊥
none_ne_some e = subst isSomeOpt (sym e) tt
"""
    blocks = [header] + [emit_test(t) for t in tests]
    with open(OUT_ANTT, "w", encoding="utf-8") as f:
        f.write("\n\n".join(blocks) + "\n")

    n_allowed = sum(1 for t in tests if t.verdict == "Allowed")
    n_forbidden = sum(1 for t in tests if t.verdict == "Forbidden")
    print(
        f"verified {checked_against_herd} tests directly against herdtools7 kinds.txt; "
        f"wrote {len(tests)} tests ({n_allowed} Allowed, {n_forbidden} Forbidden) to {OUT_ANTT}"
    )


if __name__ == "__main__":
    main()
