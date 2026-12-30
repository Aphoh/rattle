-- SPDX-License-Identifier: Apache-2.0
/-
Writes `AArch64.Audit` tests from the DeepMind model. A case is one line of text:
- `d WORD`: `decode WORD`.
- `x WORD SEED`: the registers, flags, status and memory that `execInstPure` changes. `SEED` gives
  the start state: the registers that the fields of `WORD` name, SP, the flags, the vector
  registers, FPSR, DIT and the store-exclusive schedule.
- `f SEED`: one function of `Float`. `SEED` gives the function and its arguments.
- `g SEED`: the same, with zeros, infinities, NaNs and the limits of the formats as arguments.
- `u WORD SEED`: a SIMD form that `execInstPure` runs and the model rejects. The model faults.
Usage, in the DeepMind checkout after `lake build Arm64.Trusted.ISA.Semantics`:
  lake env lean --run GenAudit.lean cases CASES OUTDIR
  lake env lean --run GenAudit.lean random SEED DECODES EXECS FLOATS EDGES TEMPLATES OUTDIR
`random` makes cases of its own, for a comparison that is not kept. `TEMPLATES` has a mask and a
value in each line, as `Decode.lean` compares them.
-/
import Std.Data.HashSet
import Arm64.Trusted.ISA.Semantics
open Arm64

/-! ## AnTT terms, as `Gen.lean` prints them -/

def hex (n : Nat) : String := "0x" ++ String.ofList (Nat.toDigits 16 n)
def bv {n : Nat} (b : BitVec n) : String := s!"({hex b.toNat} # {n})"
def bs (b : Bool) : String := if b then "true" else "false"
def list (l : List String) : String :=
  if l.isEmpty then "[]" else "[ " ++ ", ".intercalate l ++ " ]"

def reg : Reg → String
  | .gpr i => s!"(gpr {bv i})"
  | .sp => "sp"
  | .xzr => "xzr"

def rw : RegWidth → String | .W32 => "W32" | .W64 => "W64"
def mw : MemWidth → String | .B8 => "B8" | .H16 => "H16" | .W32 => "M32" | .X64 => "X64"
def smw : SimdMemSize → String
  | .B8 => "SB8" | .H16 => "SH16" | .S32 => "S32" | .D64 => "D64" | .Q128 => "Q128"
def nm {α} [Repr α] (a : α) : String := ((toString (repr a)).splitOn ".").getLast!
def aop : AtomicOp → String
  | .ADD => "LDADD" | .CLR => "LDCLR" | .EOR => "LDEOR" | .SET => "LDSET" | .SMAX => "LDSMAX"
  | .SMIN => "LDSMIN" | .UMAX => "LDUMAX" | .UMIN => "LDUMIN" | .SWP => "SWP"
def addr : AddrMode → String
  | .Offset b o => s!"(Offset {reg b} {bv o})"
  | .UnscaledOffset b o => s!"(UnscaledOffset {reg b} {bv o})"
  | .PreIndex b o => s!"(PreIndex {reg b} {bv o})"
  | .PostIndex b o => s!"(PostIndex {reg b} {bv o})"
  | .RegOffset b i e a => s!"(RegOffset {reg b} {reg i} {nm e} {a})"

def instr : Instr → Option String
  | .adr p rd o => some s!"adr {bs p} {reg rd} {bv o}"
  | .addSubImm w op rd rn i s => some s!"addSubImm {rw w} {nm op} {reg rd} {reg rn} {bv i} {bs s}"
  | .logicalImm w op rd rn m => some s!"logicalImm {rw w} {nm op} {reg rd} {reg rn} {bv m}"
  | .moveWide w op rd i hw => some s!"moveWide {rw w} {nm op} {reg rd} {bv i} {hw}"
  | .bitfield w op rd rn r s => some s!"bitfield {rw w} {nm op} {reg rd} {reg rn} {r} {s}"
  | .extr w rd rn rm l => some s!"extr {rw w} {reg rd} {reg rn} {reg rm} {l}"
  | .b o => some s!"b {bv o}"
  | .bl o => some s!"bl {bv o}"
  | .bCond c o => some s!"bCond {nm c} {bv o}"
  | .cbz w nz rt o => some s!"cbz {rw w} {bs nz} {reg rt} {bv o}"
  | .tbz w nz rt b o => some s!"tbz {rw w} {bs nz} {reg rt} {b} {bv o}"
  | .br r => some s!"br {reg r}"
  | .blr r => some s!"blr {reg r}"
  | .ret r => some s!"ret {reg r}"
  | .nop => some "nop"
  | .hint i => some s!"hint {bv i}"
  | .barrier c o => some s!"barrier {bv c} {bv o}"
  | .sysReg r s rt => some s!"sysReg {bs r} {bv s} {reg rt}"
  | .msrDitImm i => some s!"msrDitImm {bv i}"
  | .system h i => some s!"system {bs h} {bv i}"
  | .udf i => some s!"udf {bv i}"
  | .logicalShift w op rd rn rm s a => some s!"logicalShift {rw w} {nm op} {reg rd} {reg rn} {reg rm} {nm s} {a}"
  | .addSubShift w op rd rn rm s a => some s!"addSubShift {rw w} {nm op} {reg rd} {reg rn} {reg rm} {nm s} {a}"
  | .addSubExt w op rd rn rm e a => some s!"addSubExt {rw w} {nm op} {reg rd} {reg rn} {reg rm} {nm e} {a}"
  | .addSubCarry w op rd rn rm => some s!"addSubCarry {rw w} {nm op} {reg rd} {reg rn} {reg rm}"
  | .condCompareReg w s rn rm n c => some s!"condCompareReg {rw w} {bs s} {reg rn} {reg rm} {bv n} {nm c}"
  | .condCompareImm w s rn i n c => some s!"condCompareImm {rw w} {bs s} {reg rn} {bv i} {bv n} {nm c}"
  | .condSelect w op rd rn rm c => some s!"condSelect {rw w} {nm op} {reg rd} {reg rn} {reg rm} {nm c}"
  | .dataProc1 w op rd rn => some s!"dataProc1 {rw w} {nm op} {reg rd} {reg rn}"
  | .dataProc2 w op rd rn rm => some s!"dataProc2 {rw w} {nm op} {reg rd} {reg rn} {reg rm}"
  | .dataProc3 w op rd rn rm ra => some s!"dataProc3 {rw w} {nm op} {reg rd} {reg rn} {reg rm} {reg ra}"
  | .ldr w sz sg rt a => some s!"ldr {rw w} {mw sz} {bs sg} {reg rt} {addr a}"
  | .ldrLit w sg rt o => some s!"ldrLit {rw w} {bs sg} {reg rt} {bv o}"
  | .str sz rt a => some s!"str {mw sz} {reg rt} {addr a}"
  | .ldp w sg r1 r2 a => some s!"ldp {rw w} {bs sg} {reg r1} {reg r2} {addr a}"
  | .stp w r1 r2 a => some s!"stp {rw w} {reg r1} {reg r2} {addr a}"
  | .ldnp sz rn rt rt2 o => some s!"ldnp {mw sz} {reg rn} {reg rt} {reg rt2} {bv o}"
  | .stnp sz rn rt rt2 o => some s!"stnp {mw sz} {reg rn} {reg rt} {reg rt2} {bv o}"
  | .ldarStlr sz l rn rt => some s!"ldarStlr {mw sz} {bs l} {reg rn} {reg rt}"
  | .ldxr sz a rn rt => some s!"ldxr {mw sz} {bs a} {reg rn} {reg rt}"
  | .stxr sz r rs rn rt => some s!"stxr {mw sz} {bs r} {reg rs} {reg rn} {reg rt}"
  | .ldxp sz a rn rt rt2 => some s!"ldxp {mw sz} {bs a} {reg rn} {reg rt} {reg rt2}"
  | .stxp sz r rs rn rt rt2 => some s!"stxp {mw sz} {bs r} {reg rs} {reg rn} {reg rt} {reg rt2}"
  | .cas sz a r rs rn rt => some s!"cas {mw sz} {bs a} {bs r} {reg rs} {reg rn} {reg rt}"
  | .casp sz a r rs rs2 rn rt rt2 =>
      some s!"casp {mw sz} {bs a} {bs r} {reg rs} {reg rs2} {reg rn} {reg rt} {reg rt2}"
  | .atomicRmw op sz a r rs rn rt => some s!"atomicRmw {aop op} {mw sz} {bs a} {bs r} {reg rs} {reg rn} {reg rt}"
  | .ldapr sz rn rt => some s!"ldapr {mw sz} {reg rn} {reg rt}"
  | .ldapurStlur sz opc rn rt o => some s!"ldapurStlur {mw sz} {bv opc} {reg rn} {reg rt} {bv o}"
  | .prfm p a => some s!"prfm {bv p} {addr a}"
  | .prfmLit p o => some s!"prfmLit {bv p} {bv o}"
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
  | .fpDataProc1 ft opc rn rd => some s!"fpDataProc1 {bv ft} {bv opc} {bv rn} {bv rd}"
  | .fpDataProc2 ft rm opc rn rd => some s!"fpDataProc2 {bv ft} {bv rm} {bv opc} {bv rn} {bv rd}"
  | .fpCompare ft rm op rn opc2 => some s!"fpCompare {bv ft} {bv rm} {bv op} {bv rn} {bv opc2}"
  | .fpImm ft i8 rd => some s!"fpImm {bv ft} {bv i8} {bv rd}"
  | .fpCondCompare ft rm c rn op nzcv =>
      some s!"fpCondCompare {bv ft} {bv rm} {bv c} {bv rn} {bs op} {bv nzcv}"
  | .fpCondSelect ft rm c rn rd => some s!"fpCondSelect {bv ft} {bv rm} {bv c} {bv rn} {bv rd}"
  | .fpDataProc3 ft o1 rm o0 ra rn rd =>
      some s!"fpDataProc3 {bv ft} {bs o1} {bv rm} {bs o0} {bv ra} {bv rn} {bv rd}"
  | _ => none

def expected (w : BitVec 32) : String :=
  match decode w with
  | none => "none"
  | some i => match instr i with
    | some s => s!"some ({s})"
    | none => s!"some (unmodelled {bv w})"

def ctor (i : Instr) : String :=
  match instr i with
  | some s => (s.splitOn " ").head!
  | none => "unmodelled"

/-! ## Numbers from a seed (SplitMix64) -/

abbrev Gen := StateM UInt64

def next : Gen UInt64 := fun s =>
  let s := s + 0x9E3779B97F4A7C15
  let z := (s ^^^ (s >>> 30)) * 0xBF58476D1CE4E5B9
  let z := (z ^^^ (z >>> 27)) * 0x94D049BB133111EB
  (z ^^^ (z >>> 31), s)

def below (n : Nat) : Gen Nat := do pure ((← next).toNat % n)
def coin : Gen Bool := do pure ((← below 2) == 0)
def pick [Inhabited α] (a : Array α) : Gen α := do pure (a[← below a.size]!)
def bits (n : Nat) : Gen (BitVec n) := do
  let a := (← next).toNat
  let b := (← next).toNat
  pure (BitVec.ofNat n (a + b * 2 ^ 64))

/-! ## Operands -/

def special : Array Nat := #[0, 1, 2, 3, 7, 8, 16, 31, 32, 63, 64, 127, 128, 255, 256, 0x7fff, 0x8000,
  0x7fffffff, 0x80000000, 0xffffffff, 0x100000000, 0x7fffffffffffffff, 0x8000000000000000,
  0xffffffffffffffff, 0xfffffffffffffffe, 0xffffffff80000000, 0x80000000ffffffff, 0x0123456789abcdef,
  0x8080808080808080, 0x7f7f7f7f7f7f7f7f]

def address : Gen (BitVec 64) := do
  let a ← match ← below 12 with
    | 0 | 1 | 2 | 3 | 4 => pure (0x10000 + 16 * (← below 0x1000))
    | 5 => pure (0x10000 + (← below 0x10000))
    | 6 => pure (0x30000 + 8 * (← below 0x800))
    | 7 => pure (0x34000 + 8 * (← below 0x800))
    | 8 => pure ((← pick #[0x8000, 0x30000, 0x34000, 0x38000, 0x40000]) - 40 + (← below 80))
    | 9 => pure ((← pick #[0x8000, 0x30000, 0x34000, 0x38000, 0x40000]) - 32 + 8 * (← below 8))
    | 10 => pure ((← below 256) * 2 ^ 56 + 0x10000 + 16 * (← below 0x800))
    | _ => pure (← next).toNat
  pure (BitVec.ofNat 64 a)

def word64 : Gen (BitVec 64) := do
  match ← below 8 with
  | 0 | 1 => address
  | 2 | 3 => pure (BitVec.ofNat 64 (← pick special))
  | 4 => pure (BitVec.ofNat 64 (← below 70))
  | _ => bits 64

/-- A float of `e` exponent and `f` fraction bits, often special or close to a limit. -/
def float (e f : Nat) : Gen Nat := do
  let maxExp := 2 ^ e - 1
  let bias := 2 ^ (e - 1) - 1
  let sign := (← below 2) * 2 ^ (e + f)
  let frac ← match ← below 8 with
    | 0 => pure 0
    | 1 => pure 1
    | 2 => pure (2 ^ f - 1)
    | 3 => pure (2 ^ (f - 1))
    | 4 => pure (2 ^ (f - 1) + 1)
    | 5 => pure ((← below 8) * 2 ^ (f - 3))
    | _ => pure ((← next).toNat % 2 ^ f)
  let exp ← match ← below 10 with
    | 0 => pure 0
    | 1 => pure maxExp
    | 2 => pure (← pick #[1, 2, maxExp - 1, maxExp - 2])
    | 3 => pure (bias + (← pick #[0, 1, 2, 3]))
    | 4 => pure (bias - (← pick #[1, 2, 3]))
    | 5 => pure ((bias + (← pick #[22, 23, 24, 30, 31, 32, 52, 53, 62, 63, 64])) % (maxExp + 1))
    | 6 => pure (bias + f - (← below 4))
    | _ => below (maxExp + 1)
  pure (sign + exp * 2 ^ f + frac)

def vector : Gen (BitVec 128) := do
  match ← below 5 with
  | 0 => do
    let a ← float 8 23
    let b ← float 8 23
    let c ← float 8 23
    let d ← float 8 23
    pure (BitVec.ofNat 128 (a + b * 2 ^ 32 + c * 2 ^ 64 + d * 2 ^ 96))
  | 1 => do
    let a ← float 11 52
    let b ← float 11 52
    pure (BitVec.ofNat 128 (a + b * 2 ^ 64))
  | 2 => do
    let x ← pick #[0, 1, 0x7f, 0x80, 0x81, 0xff]
    let mut v := 0
    for i in [0:16] do
      let y ← if ← coin then pure x else below 256
      v := v + y * 2 ^ (8 * i)
    pure (BitVec.ofNat 128 v)
  | 3 => do
    let a := BitVec.ofNat 64 (← pick special)
    let b := BitVec.ofNat 64 (← pick special)
    pure (b ++ a)
  | _ => bits 128

/-! ## The start state -/

structure Start where
  regs : List (Nat × BitVec 64)
  sp : BitVec 64
  flags : BitVec 4
  vregs : List (Nat × BitVec 128)
  fpsr : BitVec 32
  dit : Bool
  excl : List Bool

def field (w : BitVec 32) (at_ : Nat) : Nat := (w.toNat >>> at_) % 32

def startFor (w : BitVec 32) : Gen Start := do
  let mut regs := []
  let mut vregs := []
  for at_ in [0, 5, 10, 16] do
    let n := field w at_
    if regs.lookup n |>.isNone then
      let value ← if at_ == 5 && (← below 4) != 0 then address
        else if at_ == 16 && (← coin) then pure (BitVec.ofNat 64 (← below 64))
        else word64
      regs := (n, value) :: regs
      vregs := (n, ← vector) :: vregs
  let sp ← match ← below 6 with
    | 0 => address
    | 1 => pure 0x20008#64
    | _ => pure 0x20000#64
  let flags ← bits 4
  let fpsr ← if ← coin then pure 0#32 else bits 32
  let excl ← pick #[[], [true], [false], [false, true]]
  pure { regs, sp, flags, vregs, fpsr, dit := ← coin, excl }

def byteAt (a : Nat) : Option (Option (Perm × Unit) × BitVec 8) :=
  let byte := BitVec.ofNat 8 (a * 157 + 49)
  let perm (r w x : Bool) := some (some (({ r := r, w := w, x := x } : Perm), ()), byte)
  if a < 0x8000 then none
  else if a < 0x30000 then perm true true false
  else if a < 0x34000 then perm true false false
  else if a < 0x38000 then perm true false true
  else if a < 0x40000 then perm true true false
  else none

def state (t : Start) : CpuState Unit Unit :=
  { regs := ⟨fun i => (t.regs.lookup i.toNat).getD (0x10000#64 + i.setWidth 64 * 0x1001#64)⟩
    vregs := ⟨fun i => (t.vregs.lookup i.toNat).getD 0#128⟩
    sp := t.sp
    pc := 0x20400#64
    pstate := PState.ofBits4 t.flags
    mem := { cells := fun a => byteAt a.toNat }
    tpidrEl0 := 0x1234#64
    fpsr := t.fpsr
    dit := t.dit
    exclFails := t.excl
    status := .Running
    os := () }

def startTerm (t : Start) : String :=
  s!"(given {list (t.regs.map fun (n, v) => s!"({hex n} # 5, {bv v})")} {bv t.sp} {bv t.flags} " ++
  s!"{list (t.vregs.map fun (n, v) => s!"({hex n} # 5, {bv v})")} {bv t.fpsr} {bs t.dit} " ++
  s!"{list (t.excl.map bs)})"

/-! ## The result of one instruction -/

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
  addrs.map (fun a => s.mem.read64 a) ++
  (List.range 32).flatMap (fun i =>
    let q := s.vregs.read (BitVec.ofNat 5 i)
    [q.extractLsb' 0 64, q.extractLsb' 64 64])

def accessBase (s : CpuState Unit Unit) : Instr → Option (BitVec 64)
  | .ldr _ _ _ _ a | .str _ _ a | .ldp _ _ _ _ a | .stp _ _ _ a
  | .ldrSimd _ _ a | .strSimd _ _ a | .ldpSimd _ _ _ a | .stpSimd _ _ _ a => some (evalAddrMode s a).1
  | .ldnp _ rn _ _ o | .stnp _ rn _ _ o | .ldapurStlur _ _ rn _ o => some (s.readReg64 rn + o)
  | .ldarStlr _ _ rn _ | .ldxr _ _ rn _ | .stxr _ _ _ rn _ | .ldxp _ _ rn _ _ | .stxp _ _ _ rn _ _
  | .cas _ _ _ _ rn _ | .casp _ _ _ _ _ rn _ _ | .atomicRmw _ _ _ _ _ rn _ | .ldapr _ rn _ =>
      some (s.readReg64 rn)
  | .ldrLit _ _ _ o => some (s.pc + o)
  | _ => none

/-! ## Functions of `Float` -/

def rm : Gen (FpRoundMode × String) := pick' #[(.RNE, "RNE"), (.RTP, "RTP"), (.RTN, "RTN"), (.RTZ, "RTZ"), (.RNA, "RNA")]
where pick' (a : Array (FpRoundMode × String)) : Gen (FpRoundMode × String) := do
  pure (a[← below a.size]?.getD (.RNE, "RNE"))

def format : Gen (FpFormat × String × Nat × Nat) := do
  match ← below 5 with
  | 0 | 1 => pure (fpFormat32, "fpFormat32", 8, 23)
  | 2 | 3 => pure (fpFormat64, "fpFormat64", 11, 52)
  | _ => pure (fpFormat16, "fpFormat16", 5, 10)

/-- Zeros, infinities, NaNs, one and the limits of the subnormal and normal numbers. -/
def edgeFloat (e f : Nat) : Gen Nat := do
  let inf := (2 ^ e - 1) * 2 ^ f
  let one := (2 ^ (e - 1) - 1) * 2 ^ f
  let v ← pick #[0, 1, 2 ^ f - 1, 2 ^ f, inf - 1, inf, inf + 1, inf + 2 ^ (f - 1), one, one + 1, one + 2 ^ f]
  pure ((← below 2) * 2 ^ (e + f) + v)

def operand (edge : Bool) (fmt : FpFormat) (e f : Nat) : Gen (BitVec fmt.width) := do
  pure (BitVec.ofNat fmt.width (← if edge then edgeFloat e f else float e f))

def pair {n : Nat} (r : BitVec n × BitVec 32) : String := s!"({bv r.1}, {bv r.2})"
def natPair (r : Nat × BitVec 32) : String := s!"({r.1}, {bv r.2})"
def int (i : Int) : String :=
  match i with
  | .ofNat n => s!"(Int.ofNat {n})"
  | .negSucc n => s!"(Int.negSucc {n})"
def pstate (p : PState) : String :=
  s!"record \{ n = {bs p.n}; z = {bs p.z}; c = {bs p.c}; v = {bs p.v} }"

def floatCase (edge : Bool) : Gen (String × String × String) := do
  let (fmt, f, e, fr) ← format
  let (r, rs) ← rm
  let a ← operand edge fmt e fr
  let b ← if (← below 6) == 0 then pure a
    else if (← below 6) == 0 then pure (fpNeg fmt a)
    else operand edge fmt e fr
  let c ← if (← below 6) == 0 then pure (fpNeg fmt (fpMul fmt .RNE a b).1) else operand edge fmt e fr
  let ab := s!"{bv a} {bv b}"
  match ← below 18 with
  | 0 => pure ("fpAdd", s!"fpAdd {f} {rs} {ab}", pair (fpAdd fmt r a b))
  | 1 => pure ("fpSub", s!"fpSub {f} {rs} {ab}", pair (fpSub fmt r a b))
  | 2 => pure ("fpMul", s!"fpMul {f} {rs} {ab}", pair (fpMul fmt r a b))
  | 3 => pure ("fpNMul", s!"fpNMul {f} {rs} {ab}", pair (fpNMul fmt r a b))
  | 4 => pure ("fpDiv", s!"fpDiv {f} {rs} {ab}", pair (fpDiv fmt r a b))
  | 5 => pure ("fpSqrt", s!"fpSqrt {f} {rs} {bv a}", pair (fpSqrt fmt r a))
  | 6 => do
    let exact ← coin
    pure ("fpRint", s!"fpRint {f} {rs} {bs exact} {bv a}", pair (fpRint fmt r exact a))
  | 7 => do
    let isMax ← coin
    let isNum ← coin
    pure ("fpMinMax", s!"fpMinMax {f} {bs isMax} {bs isNum} {ab}", pair (fpMinMax fmt isMax isNum a b))
  | 8 => pure ("fpFma", s!"fpFma {f} {rs} {bv c} {ab}", pair (fpFma fmt r c a b))
  | 9 => do
    let (dst, d, _, _) ← format
    pure ("fpConvert", s!"fpConvert {f} {d} {rs} {bv a}", pair (fpConvert fmt dst r a))
  | 10 => do
    let width ← pick #[32, 64]
    let unsigned ← coin
    let fbits ← if ← coin then pure 0 else below (width + 1)
    pure ("fpToInt", s!"fpToInt {f} {width} {bs unsigned} {rs} {fbits} {bv a}",
      pair (fpToInt fmt width unsigned r fbits a))
  | 11 => do
    let width ← pick #[32, 64]
    let unsigned ← coin
    let fbits ← if ← coin then pure 0 else below (width + 1)
    let x ← word64
    pure ("fixedToFp", s!"fixedToFp {f} {bs unsigned} {rs} {fbits} {bv (x.setWidth width)}",
      pair (fixedToFp fmt unsigned r fbits (x.setWidth width)))
  | 12 => do
    let signal ← coin
    let out := fpCmp fmt signal a b
    pure ("fpCmp", s!"fpCmp {f} {bs signal} {ab}", s!"({pstate out.1}, {bv out.2})")
  | 13 => do
    let k ← below 3
    let (n, out) := match k with
      | 0 => ("fpCompareEQ", fpCompareEQ fmt a b)
      | 1 => ("fpCompareGE", fpCompareGE fmt a b)
      | _ => ("fpCompareGT", fpCompareGT fmt a b)
    pure (n, s!"{n} {f} {ab}", s!"({bs out.1}, {bv out.2})")
  | 14 => do
    let out := processNaNs2 fmt a b
    pure ("processNaNs2", s!"processNaNs2 {f} {ab}",
      match out with | some p => s!"some {pair p}" | none => "none")
  | 15 => do
    let sign ← coin
    let sig ← match ← below 4 with
      | 0 => pure 0
      | 1 => below 16
      | 2 => pure ((← next).toNat % 2 ^ (fr + 1))
      | _ => pure ((← bits 128).toNat % 2 ^ (← below 110))
    let lo := fmt.minExp2
    let hi := fmt.maxExp2
    let exp2 : Int ← match ← below 4 with
      | 0 => pure (lo - (← below (2 * fr + 8) : Nat))
      | 1 => pure (hi - (← below (2 * fr + 8) : Nat) + 3)
      | 2 => pure (lo + (← below 8 : Nat) - 4)
      | _ => pure (((← below (2 ^ e) : Nat) : Int) - (2 ^ (e - 1) : Nat) - (fr : Nat))
    let sticky ← coin
    pure ("roundDyadic", s!"roundDyadic {f} {rs} {bs sign} {sig} {int exp2} {bs sticky}",
      natPair (roundDyadic fmt r sign sig exp2 sticky))
  | 16 => do
    let signA ← coin
    let signB ← coin
    let sigA ← pure (1 + (← next).toNat % 2 ^ (← below (2 * fr + 2) : Nat))
    let sigB ← pure (1 + (← next).toNat % 2 ^ (← below (2 * fr + 2) : Nat))
    let expA : Int := ((← below 40 : Nat) : Int) - 20
    let gap ← match ← below 4 with
      | 0 => pure 0
      | 1 => below 4
      | 2 => pure (2 * fr + 4 + (← below 6))
      | _ => below 400
    let expB : Int := if ← coin then expA + (gap : Nat) else expA - (gap : Nat)
    pure ("addFiniteDyadic",
      s!"addFiniteDyadic {f} {rs} {bs signA} {sigA} {int expA} {bs signB} {sigB} {int expB}",
      natPair (addFiniteDyadic fmt r signA sigA expA signB sigB expB))
  | _ => do
    let n := (← bits 128).toNat % 2 ^ (← below 120)
    let n ← if ← coin then pure n else
      let k := natSqrt n
      pure (k * k)
    pure ("natSqrt", s!"natSqrt {n}", s!"{natSqrt n}")

/-! ## Files -/

def opsNames : List String :=
  ["B8", "BFM", "D64", "H16", "M32", "Q128", "S32", "SB8", "SBFM", "SH16", "UBFM", "W32", "W64", "X64",
   "LDADD", "LDCLR", "LDEOR", "LDSET", "LDSMAX", "LDSMIN", "LDUMAX", "LDUMIN", "SWP",
   "EQ", "NE", "CS", "CC", "MI", "PL", "VS", "VC", "HI", "LS", "GE", "LT", "GT", "LE", "AL", "NV"]

def syntaxNames : List String :=
  ["ADD", "ADDS", "AND", "ANDS", "ASR", "ASRV", "BIC", "BICS", "CLS", "CLZ", "CSEL", "CSINC", "CSINV", "CSNEG",
   "EON", "EOR", "LSL", "LSLV", "LSR", "LSRV", "MADD", "MOVK", "MOVN", "MOVZ", "MSUB", "ORN", "ORR", "Offset",
   "PostIndex", "PreIndex", "RBIT", "REV", "REV16", "REV32", "ROR", "RORV", "RegOffset", "SDIV", "SMADDL",
   "SMSUBL", "SMULH", "SUB", "SUBS", "SXTB", "SXTH", "SXTW", "SXTX", "UDIV", "UMADDL", "UMSUBL", "UMULH", "UXTB",
   "UXTH", "UXTW", "UXTX", "UnscaledOffset", "addSubCarry", "addSubExt", "addSubImm", "addSubShift", "adr",
   "atomicRmw", "b", "bCond", "barrier", "bitfield", "bl", "blr", "br", "cas", "casp", "cbz", "condCompareImm",
   "condCompareReg", "condSelect", "dataProc1", "dataProc2", "dataProc3", "extr", "fmovGprVec", "fpCompare",
   "fpCondCompare", "fpCondSelect", "fpDataProc1", "fpDataProc2", "fpDataProc3", "fpImm", "gpr", "hint", "ldapr",
   "ldapurStlur", "ldarStlr", "ldnp", "ldp", "ldpSimd", "ldr", "ldrLit", "ldrSimd", "ldxp", "ldxr", "logicalImm",
   "logicalShift", "moveWide", "msrDitImm", "nop", "prfm", "prfmLit", "ret", "simdImmShift", "simdInsDup",
   "simdThreeSame", "simdTwoRegMisc", "sp", "stnp", "stp", "stpSimd", "str", "strSimd", "stxp", "stxr", "sysReg",
   "system", "tbz", "udf", "unmodelled", "xzr"]

def floatNames : List String :=
  ["RNA", "RNE", "RTN", "RTP", "RTZ", "addFiniteDyadic", "fixedToFp", "fpAdd", "fpCmp", "fpCompareEQ",
   "fpCompareGE", "fpCompareGT", "fpConvert", "fpDiv", "fpFma", "fpFormat16", "fpFormat32", "fpFormat64",
   "fpMinMax", "fpMul", "fpNMul", "fpRint", "fpSqrt", "fpSub", "fpToInt", "natSqrt", "processNaNs2",
   "roundDyadic"]

def initNames : List String := ["Int", "false", "none", "refl", "some", "true", "[]", "◌#◌", "◌≡◌", "◌∷◌"]

def useLine (mod : String) (names : List String) (toks : Std.HashSet String) : String :=
  match names.filter toks.contains with
  | [] => ""
  | used => s!"use {mod}.\{{", ".intercalate used}}\n"

def file (name body : String) : String :=
  let split := body.splitToList fun c => " ()\n[],{};.".contains c
  let toks : Std.HashSet String := split.foldl (·.insert ·) {}
  let toks := if body.contains '#' then toks.insert "◌#◌" else toks
  let toks := if body.contains '≡' then toks.insert "◌≡◌" else toks
  let toks := if body.contains '[' then (toks.insert "[]").insert "◌∷◌" else toks
  s!"-- SPDX-License-Identifier: Apache-2.0
-- Generated by arm64-model/conformance/GenAudit.lean from the DeepMind model; do not edit.
-- `{name}`: cases that the other conformance tests do not reach.
" ++ useLine "AArch64.Audit.Support" ["bare", "changes", "given"] toks ++
  useLine "AArch64.Conformance.Support" ["execWordFrom"] toks ++
  useLine "AArch64.Decode" ["decode"] toks ++ useLine "AArch64.Float" floatNames toks ++
  useLine "AArch64.Ops" opsNames toks ++
  useLine "AArch64.State" ["Exception", "unmodelledInstr"] toks ++ useLine "AArch64.Syntax" syntaxNames toks ++
  useLine "X86.Init" initNames toks ++ "\n" ++ body

def test (name claim : String) : String :=
  s!"{name} : {claim}\nunfolding AArch64.Audit.Support.all\n{name} = refl\n\n"

def decodeTest (name : String) (w : BitVec 32) : String :=
  match decode w with
  | none => test name s!"bare (decode {bv w}) ≡ none"
  | some _ => test name s!"decode {bv w} ≡ {expected w}"

def execTest (name : String) (w : BitVec 32) (seed : UInt64) : Option (String × String) := do
  let i ← decode w
  let _ ← instr i
  let t := ((startFor w).run seed).1
  let s := state t
  let addrs := match accessBase s i with
    | some ea => [ea - 8#64, ea, ea + 8#64, ea + 16#64, ea + 24#64]
    | none => []
  let obs := observe (execInstPure i s) addrs
  let edits := ((observe s addrs).zip obs).zipIdx.filterMap fun ((a, b), k) =>
    if a == b then none else some s!"({k}, {bv b})"
  pure (ctor i, test name
    s!"changes {startTerm t} {bv w} {list (addrs.map bv)}\n  ≡ {list edits}")

/-- The model does not have this SIMD form: it faults where `execInstPure` runs it. -/
def faultTest (name : String) (w : BitVec 32) (seed : UInt64) : String :=
  let t := ((startFor w).run seed).1
  test name s!"(execWordFrom {startTerm t} {bv w}).status ≡ Exception unmodelledInstr"

def floatTest (name : String) (edge : Bool) (seed : UInt64) : String × String :=
  let (fn, call, out) := ((floatCase edge).run seed).1
  (fn, test name s!"{call} ≡ {out}")

def parseHex (s : String) : Nat :=
  (s.drop 2).toString.foldl (fun n c =>
    n * 16 + (if c.isDigit then c.toNat - '0'.toNat else c.toNat - 'a'.toNat + 10)) 0

def writeFiles (outDir stem : String) (chunk : Nat) (tests : Array String) : IO Unit := do
  for f in [0:(tests.size + chunk - 1) / chunk] do
    let body := (tests.extract (f * chunk) ((f + 1) * chunk)).foldl (· ++ ·) ""
    let name := if tests.size ≤ chunk then stem else s!"{stem}{f}"
    IO.FS.writeFile s!"{outDir}/{name}.antt" (file s!"AArch64.Audit.{name}" body)

def main (args : List String) : IO Unit := do
  match args with
  | ["cases", path, outDir] =>
    let mut tests : Array String := #[]
    for line in (← IO.FS.readFile path).splitOn "\n" do
      match line.splitOn " " with
      | ["d", w] =>
        tests := tests.push (decodeTest s!"d{w.drop 2}" (BitVec.ofNat 32 (parseHex w)))
      | ["x", w, seed] =>
        match execTest s!"x{w.drop 2}_{seed}" (BitVec.ofNat 32 (parseHex w)) seed.toNat!.toUInt64 with
        | some (_, t) => tests := tests.push t
        | none => throw (IO.userError s!"not in the subset: {line}")
      | ["u", w, seed] =>
        tests := tests.push (faultTest s!"u{w.drop 2}_{seed}" (BitVec.ofNat 32 (parseHex w)) seed.toNat!.toUInt64)
      | ["f", seed] => tests := tests.push (floatTest s!"f{seed}" false seed.toNat!.toUInt64).2
      | ["g", seed] => tests := tests.push (floatTest s!"g{seed}" true seed.toNat!.toUInt64).2
      | _ => if !line.isEmpty && !line.startsWith "#" then throw (IO.userError s!"bad line: {line}")
    writeFiles outDir "Cases" tests.size tests
    IO.println s!"{tests.size} tests"
  | ["random", seedS, decodesS, execsS, floatsS, edgesS, templatePath, outDir] =>
    let templates : Array (Nat × Nat) := ((← IO.FS.readFile templatePath).splitOn "\n").toArray.filterMap
      fun line => match line.splitOn " " with
        | [m, v] => if m.startsWith "0x" then some (parseHex m, parseHex v) else none
        | _ => none
    let base := seedS.toNat!.toUInt64
    let wordFor : Gen (BitVec 32) := do
      let (m, v) := templates[← below templates.size]!
      let free ← bits 32
      let mut w : BitVec 32 := BitVec.ofNat 32 v ||| (free &&& ~~~(BitVec.ofNat 32 m))
      for at_ in [0, 5, 10, 16] do
        if (← below 12) == 0 then
          let ones : BitVec 32 := 31#32 <<< at_
          w := w ||| (ones &&& ~~~(BitVec.ofNat 32 m))
      if (← below 12) == 0 then
        let rn : BitVec 32 := ((w >>> 5) &&& 31#32)
        w := (w &&& ~~~(31#32 &&& ~~~(BitVec.ofNat 32 m))) ||| (rn &&& ~~~(BitVec.ofNat 32 m))
      if (← below 16) == 0 then
        w := w ^^^ (1#32 <<< (← below 32))
      if (← below 20) == 0 then
        w := free
      pure w
    let mut decodeTests : Array String := #[]
    let mut execTests : Array String := #[]
    let mut floatTests : Array String := #[]
    let mut index : Array String := #[]
    let mut counts : List (String × Nat) := []
    let count (c : List (String × Nat)) (k : String) : List (String × Nat) :=
      match c.lookup k with
      | some n => c.map fun (k', n') => if k' == k then (k', n + 1) else (k', n')
      | none => (k, 1) :: c
    let mut g := base
    let mut seen : Std.HashSet Nat := {}
    while decodeTests.size < decodesS.toNat! do
      let (w, g') := wordFor.run g
      g := g'
      if !seen.contains w.toNat then
        seen := seen.insert w.toNat
        index := index.push s!"d{decodeTests.size} d {hex w.toNat}"
        decodeTests := decodeTests.push (decodeTest s!"d{decodeTests.size}" w)
    let mut tries := 0
    while execTests.size < execsS.toNat! && tries < 100 * execsS.toNat! do
      tries := tries + 1
      let (w, g') := wordFor.run g
      let (seed, g'') := next.run g'
      g := g''
      let seed := seed % 1000000000
      match execTest s!"x{execTests.size}" w seed with
      | some (c, t) =>
        -- Not more than a share for each constructor, so that the rare ones get cases.
        if (counts.lookup c).getD 0 < execsS.toNat! / 40 then
          counts := count counts c
          index := index.push s!"x{execTests.size} x {hex w.toNat} {seed}"
          execTests := execTests.push t
      | none => pure ()
    for (kind, edge, n) in [("f", false, floatsS.toNat!), ("g", true, edgesS.toNat!)] do
      for i in [0:n] do
        let (seed, g') := next.run g
        g := g'
        let seed := seed % 1000000000
        let (fn, t) := floatTest s!"{kind}{i}" edge seed
        counts := count counts fn
        index := index.push s!"{kind}{i} {kind} {seed}"
        floatTests := floatTests.push t
    writeFiles outDir "RandomDecode" 1000 decodeTests
    writeFiles outDir "RandomExec" 500 execTests
    writeFiles outDir "RandomFloat" 1000 floatTests
    IO.FS.writeFile s!"{outDir}/index.txt" ("\n".intercalate index.toList ++ "\n")
    for (k, n) in counts do IO.println s!"{n} {k}"
    IO.println s!"{decodeTests.size} decode, {execTests.size} exec, {floatTests.size} float tests"
  | _ => throw (IO.userError "usage: cases CASES OUTDIR | random SEED DECODES EXECS FLOATS EDGES TEMPLATES OUTDIR")
