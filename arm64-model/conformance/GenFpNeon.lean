-- SPDX-License-Identifier: Apache-2.0
/-
Writes `AArch64/Conformance/FpNeonDeepMind.antt` from the pinned DeepMind Lean model (`d0650dd`),
checking decode and execution from `startFp` (with non-trivial V0..V31 float and integer values,
observing V0..V7 alongside GPRs, SP, PC, NZCV, status, FPSR, and memory) for scalar FP,
SIMD loads/stores, integer NEON, and negative tests for unmodeled words.
Usage: lake env lean --run GenFpNeon.lean OUTFILE BINFILE
-/
import Std.Data.HashSet
import Arm64.Trusted.ISA.Semantics
open Arm64

def hex (n : Nat) : String := "0x" ++ String.ofList (Nat.toDigits 16 n)
def b64 (b : BitVec 64) : String := s!"{hex b.toNat} # 64"
def bv {n : Nat} (b : BitVec n) : String := s!"({hex b.toNat} # {n})"
def bs (b : Bool) : String := if b then "true" else "false"

def reg : Reg → String
  | .gpr i => s!"(gpr {bv i})"
  | .sp => "sp"
  | .xzr => "xzr"

def rw : RegWidth → String | .W32 => "W32" | .W64 => "W64"
def mw : MemWidth → String | .B8 => "B8" | .H16 => "H16" | .W32 => "M32" | .X64 => "X64"
def smw : SimdMemSize → String
  | .B8 => "SB8" | .H16 => "SH16" | .S32 => "S32" | .D64 => "D64" | .Q128 => "Q128"
def nm {α} [Repr α] (a : α) : String := ((toString (repr a)).splitOn ".").getLast!
def addr : AddrMode → String
  | .Offset b o => s!"(Offset {reg b} {bv o})"
  | .UnscaledOffset b o => s!"(UnscaledOffset {reg b} {bv o})"
  | .PreIndex b o => s!"(PreIndex {reg b} {bv o})"
  | .PostIndex b o => s!"(PostIndex {reg b} {bv o})"
  | .RegOffset b i e a => s!"(RegOffset {reg b} {reg i} {nm e} {a})"

def instr : Instr → Option String
  | .ldpSimd sz vt1 vt2 a => some s!"ldpSimd {smw sz} {bv vt1} {bv vt2} {addr a}"
  | .stpSimd sz vt1 vt2 a => some s!"stpSimd {smw sz} {bv vt1} {bv vt2} {addr a}"
  | .ldrSimd sz vt a => some s!"ldrSimd {smw sz} {bv vt} {addr a}"
  | .strSimd sz vt a => some s!"strSimd {smw sz} {bv vt} {addr a}"
  | .fmovGprVec sf ft rm opc rn rd =>
      some s!"fmovGprVec {bs sf} {bv ft} {bv rm} {bv opc} {bv rn} {bv rd}"
  | .simdImmShift q op ih ib opc rn rd =>
      some s!"simdImmShift {bs q} {bs op} {bv ih} {bv ib} {bv opc} {bv rn} {bv rd}"
  | .simdInsDup q op i5 i4 rn rd =>
      some s!"simdInsDup {bs q} {bs op} {bv i5} {bv i4} {bv rn} {bv rd}"
  | .simdThreeSame q u sz rm opc rn rd =>
      some s!"simdThreeSame {bs q} {bs u} {bv sz} {bv rm} {bv opc} {bv rn} {bv rd}"
  | .simdTwoRegMisc q u sz opc rn rd =>
      some s!"simdTwoRegMisc {bs q} {bs u} {bv sz} {bv opc} {bv rn} {bv rd}"
  | .fpDataProc1 ft opc rn rd =>
      some s!"fpDataProc1 {bv ft} {bv opc} {bv rn} {bv rd}"
  | .fpDataProc2 ft rm opc rn rd =>
      some s!"fpDataProc2 {bv ft} {bv rm} {bv opc} {bv rn} {bv rd}"
  | .fpCompare ft rm op rn opc2 =>
      some s!"fpCompare {bv ft} {bv rm} {bv op} {bv rn} {bv opc2}"
  | .fpImm ft i8 rd =>
      some s!"fpImm {bv ft} {bv i8} {bv rd}"
  | .fpCondCompare ft rm c rn op nzcv =>
      some s!"fpCondCompare {bv ft} {bv rm} {bv c} {bv rn} {bs op} {bv nzcv}"
  | .fpCondSelect ft rm c rn rd =>
      some s!"fpCondSelect {bv ft} {bv rm} {bv c} {bv rn} {bv rd}"
  | .fpDataProc3 ft o1 rm o0 ra rn rd =>
      some s!"fpDataProc3 {bv ft} {bs o1} {bv rm} {bs o0} {bv ra} {bv rn} {bv rd}"
  | _ => none

def startMem : Mem Unit :=
  { cells := fun a =>
      if 0x8000 ≤ a.toNat && a.toNat < 0x40000
      then some (some ({ r := true, w := true, x := false }, ()), BitVec.ofNat 8 (a.toNat * 157 + 49))
      else none }

def fpVReg (i : BitVec 5) : BitVec 128 :=
  if i == 0#5 then 0x4004000000000000#64 ++ 0x3ff8000000000000#64
  else if i == 1#5 then 0xc006000000000000#64 ++ 0x4002000000000000#64
  else if i == 2#5 then 0xbf80000040200000#64 ++ 0x3fc00000c0300000#64
  else if i == 3#5 then 0x40490fdb3f3504f3#64 ++ 0x8000000000000001#64
  else if i == 4#5 then 0x7ff0000000000000#64 ++ 0xfff0000000000000#64
  else if i == 5#5 then 0x00000003fffffffd#64 ++ 0x00000002fffffffe#64
  else if i == 6#5 then 0x7ff8000000000001#64 ++ 0x7ff0000000000001#64
  else if i == 7#5 then 0x7fc000017f800001#64 ++ 0x7f800000ff800000#64
  else
    let lo : BitVec 64 := 0x1122334455667788#64 + i.setWidth 64 * 0x0101010101010101#64
    let hi : BitVec 64 := 0x8877665544332211#64 + i.setWidth 64 * 0x0203040506070809#64
    hi ++ lo

def startFp : CpuState Unit Unit :=
  { regs := ⟨fun i => 0x10000#64 + i.setWidth 64 * 0x1001#64⟩
    vregs := ⟨fpVReg⟩
    sp := 0x20000#64
    pc := 0x20400#64
    pstate := { n := true, z := false, c := true, v := false }
    mem := startMem
    tpidrEl0 := 0x1234#64
    exclFails := [false]
    status := .Running
    os := () }

def bitIf (b : Bool) : BitVec 64 := if b then 1#64 else 0#64

def statusTag : ExecStatus → BitVec 64
  | .Running => 0#64 | .Halted => 1#64 | .Exited _ => 2#64 | .Signaled _ => 3#64
  | .Panicked => 4#64 | .OutOfMemory => 5#64 | .Exception _ => 6#64

def exitCode : ExecStatus → BitVec 64
  | .Exited c => c | _ => 0#64

def observe (s : CpuState Unit Unit) (addrs : List (BitVec 64)) : List (BitVec 64) :=
  (List.range 31).map (fun i => s.regs.regs (BitVec.ofNat 5 i)) ++
  [s.sp, s.pc,
   (bitIf s.pstate.n <<< 3) ||| (bitIf s.pstate.z <<< 2) ||| (bitIf s.pstate.c <<< 1) ||| bitIf s.pstate.v,
   statusTag s.status, exitCode s.status, s.fpsr.setWidth 64, s.tpidrEl0, bitIf s.dit,
   BitVec.ofNat 64 s.exclFails.length] ++
  addrs.map (fun a => s.mem.read64 a)

def readVRegs (s : CpuState Unit Unit) (vs : List (BitVec 5)) : List (BitVec 64) :=
  vs.flatMap fun v =>
    let q := s.vregs.regs v
    [q.extractLsb' 0 64, q.extractLsb' 64 64]

def observeV (s : CpuState Unit Unit) (vs : List (BitVec 5)) (addrs : List (BitVec 64)) : List (BitVec 64) :=
  observe s addrs ++ readVRegs s vs

def accessBase : Instr → Option (BitVec 64)
  | .ldrSimd _ _ a | .strSimd _ _ a | .ldpSimd _ _ _ a | .stpSimd _ _ _ a => some (evalAddrMode startFp a).1
  | _ => none

def listStr64 (l : List (BitVec 64)) : String :=
  if l.isEmpty then "[]" else "[ " ++ ", ".intercalate (l.map b64) ++ " ]"

def listStr5 (l : List (BitVec 5)) : String :=
  if l.isEmpty then "[]" else "[ " ++ ", ".intercalate (l.map fun v => s!"{v.toNat} # 5") ++ " ]"

def main (args : List String) : IO Unit := do
  let [outFile, binFile] := args | throw (IO.userError "usage: OUTFILE BINFILE")
  let bytes ← IO.FS.readBinFile binFile
  let mut seen : Std.HashSet UInt32 := {}
  let mut words : Array UInt32 := #[]
  for k in [0:bytes.size / 4] do
    let b i := (bytes.get! (4*k+i)).toUInt32
    let w := b 0 ||| (b 1 <<< 8) ||| (b 2 <<< 16) ||| (b 3 <<< 24)
    if !seen.contains w then
      seen := seen.insert w
      words := words.push w
  let vs : List (BitVec 5) := [0#5, 1#5, 2#5, 3#5, 4#5, 5#5, 6#5, 7#5]
  let mut body := ""
  let mut nDec := 0
  let mut nExec := 0
  for w in words.qsort (· < ·) do
    let wb : BitVec 32 := BitVec.ofNat 32 w.toNat
    let h := hex w.toNat
    match decode wb with
    | some i =>
      match instr i with
      | some s =>
        body := body ++ s!"d{h} : decode {bv wb} ≡ some ({s})\nunfolding AArch64.Unfold.all\nd{h} = refl\n\n"
        nDec := nDec + 1
        let addrs := match accessBase i with
          | some ea => [ea - 8#64, ea, ea + 8#64, ea + 16#64, ea + 24#64]
          | none => []
        let obs := observeV (execInstPure i startFp) vs addrs
        let edits := ((observeV startFp vs addrs).zip obs).zipIdx.filterMap fun ((a, b), k) =>
          if a == b then none else some s!"({k}, {b64 b})"
        let editStr := if edits.isEmpty then "[]" else "[ " ++ ", ".intercalate edits ++ " ]"
        body := body ++ s!"x{h} : observeV (execWordFp ({h} # 32)) {listStr5 vs} {listStr64 addrs} ≡ patch (observeV startFp {listStr5 vs} {listStr64 addrs}) {editStr}\nunfolding AArch64.Unfold.all\nx{h} = refl\n\n"
        nExec := nExec + 1
      | none => throw (IO.userError s!"unexpected unmodelled word {h}")
    | none => throw (IO.userError s!"unexpected undecodable word {h}")
  -- Negative tests: words outside the modeled subset must still decode to `unmodelled w` and fault.
  let negWords : List (String × BitVec 32) :=
    [ ("crc32b",     0x1ac04000#32)
    , ("ldrSimdLit", 0x1c000040#32)
    , ("ldnpSimd",   0x2c400400#32)
    , ("aes",        0x4e284800#32)
    , ("sve",        0x04200000#32)
    , ("dcZva",      0xd50b7420#32) ]
  for (label, wb) in negWords do
    let h := hex wb.toNat
    body := body ++ s!"neg_dec_{label} : decode ({h} # 32) ≡ some (unmodelled ({h} # 32))\nunfolding AArch64.Unfold.all\nneg_dec_{label} = refl\n\n"
    body := body ++ s!"neg_exec_{label} : observeV (execWordFp ({h} # 32)) [] [] ≡ patch (observeV startFp [] []) [ (34, 0x6 # 64) ]\nunfolding AArch64.Unfold.all\nneg_exec_{label} = refl\n\n"
  let hdr :=
    "-- SPDX-License-Identifier: Apache-2.0\n" ++
    "-- Generated by arm64-model/conformance/GenFpNeon.lean from the pinned DeepMind model (d0650dd).\n" ++
    "-- Scalar FP, SIMD load/store, and integer NEON decode + execution conformance (with V0..V7 observed),\n" ++
    "-- plus negative tests confirming unmodeled words still decode to `unmodelled w` and fault.\n" ++
    "use AArch64.Conformance.Support.{execWordFp, observeV, patch, startFp}\n" ++
    "use AArch64.Decode.{decode}\n" ++
    "use AArch64.Ops.{D64, Q128, S32, SB8, SH16}\n" ++
    "use AArch64.Syntax.{\n" ++
    "    Offset, PostIndex, PreIndex, UnscaledOffset, fmovGprVec, fpCompare, fpCondCompare, fpCondSelect,\n" ++
    "    fpDataProc1, fpDataProc2, fpDataProc3, fpImm, gpr, ldpSimd, ldrSimd, simdImmShift, simdInsDup,\n" ++
    "    simdThreeSame, simdTwoRegMisc, stpSimd, strSimd, unmodelled\n" ++
    "}\n" ++
    "use X86.Init.{[], false, refl, some, true, ◌#◌, ◌≡◌, ◌∷◌}\n\n"
  IO.FS.writeFile outFile (hdr ++ body)
  IO.println s!"wrote {nDec} decode + {nExec} exec + {negWords.length} negative tests to {outFile}"
