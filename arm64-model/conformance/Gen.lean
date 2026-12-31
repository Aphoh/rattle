-- SPDX-License-Identifier: Apache-2.0
/-
Writes the AnTT conformance tests of `AArch64.Conformance` from the DeepMind model, for every
distinct 32-bit word of the given `.text` files:
- `DecodeCorpus*`: the result of `Arm64.decode`, printed as an AnTT term of `AArch64.Syntax`;
  an instruction outside the mirrored subset is expected as `unmodelled w`.
- `ExecCorpus*`: for words decoding into the subset, `execInstPure` from the state
  `AArch64.Conformance.Support.start`, as `AArch64.Conformance.Support.observe` observes it.
Usage: lake env lean --run Gen.lean OUTDIR CHUNK FILE...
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
def cc (c : CondCode) : String := ((toString (repr c)).splitOn ".").getLast!
def nm {α} [Repr α] (a : α) : String :=
  let s := toString (repr a)
  (s.splitOn ".").getLast!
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
  | .bCond c o => some s!"bCond {cc c} {bv o}"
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
  | .condCompareReg w s rn rm n c => some s!"condCompareReg {rw w} {bs s} {reg rn} {reg rm} {bv n} {cc c}"
  | .condCompareImm w s rn i n c => some s!"condCompareImm {rw w} {bs s} {reg rn} {bv i} {bv n} {cc c}"
  | .condSelect w op rd rn rm c => some s!"condSelect {rw w} {nm op} {reg rd} {reg rn} {reg rm} {cc c}"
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

def expected (w : BitVec 32) : String :=
  match decode w with
  | none => "none"
  | some i => match instr i with
    | some s => s!"some ({s})"
    | none => s!"some (unmodelled {bv w})"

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

def initNames : List String := ["false", "none", "refl", "some", "true", "◌#◌", "◌≡◌"]

-- The `use` line of `mod` for those of `names` that `body` uses.
def useLine (mod : String) (names : List String) (body : String) : String :=
  let toks : Std.HashSet String :=
    (body.splitToList (fun c => c == ' ' || c == '(' || c == ')' || c == '\n')).foldl (·.insert ·) {}
  let toks := if body.contains '#' then toks.insert "◌#◌" else toks
  let toks := if body.contains '≡' then toks.insert "◌≡◌" else toks
  match names.filter toks.contains with
  | [] => ""
  | used => s!"use {mod}.\{{", ".intercalate used}}\n"

def header (mod body : String) : String :=
  s!"-- SPDX-License-Identifier: Apache-2.0
-- Generated by arm64-model/conformance/Gen.lean from the DeepMind decoder. Do not edit.
-- `{mod}`: `decode w` for the distinct words of the input files.
use AArch64.Decode.\{decode}
" ++ useLine "AArch64.Ops" opsNames body ++ useLine "AArch64.Syntax" syntaxNames body ++
    useLine "X86.Init" initNames body ++ "\n"

def startMem : Mem Unit :=
  { cells := fun a =>
      if 0x8000 ≤ a.toNat && a.toNat < 0x40000
      then some (some ({ r := true, w := true, x := false }, ()), BitVec.ofNat 8 (a.toNat * 157 + 49))
      else none }

def start : CpuState Unit Unit :=
  { regs := ⟨fun i => 0x10000#64 + i.setWidth 64 * 0x1001#64⟩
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

-- The base address the instruction accesses from, if it accesses memory.
def accessBase : Instr → Option (BitVec 64)
  | .ldr _ _ _ _ a | .str _ _ a | .ldp _ _ _ _ a | .stp _ _ _ a
  | .ldrSimd _ _ a | .strSimd _ _ a | .ldpSimd _ _ _ a | .stpSimd _ _ _ a => some (evalAddrMode start a).1
  | .ldnp _ rn _ _ o | .stnp _ rn _ _ o | .ldapurStlur _ _ rn _ o => some (start.readReg64 rn + o)
  | .ldarStlr _ _ rn _ | .ldxr _ _ rn _ | .stxr _ _ _ rn _ | .ldxp _ _ rn _ _ | .stxp _ _ _ rn _ _
  | .cas _ _ _ _ rn _ | .casp _ _ _ _ _ rn _ _ | .atomicRmw _ _ _ _ _ rn _ | .ldapr _ rn _ =>
      some (start.readReg64 rn)
  | .ldrLit _ _ _ o => some (start.pc + o)
  | _ => none

def listStr (l : List (BitVec 64)) : String :=
  if l.isEmpty then "[]" else "[ " ++ ", ".intercalate (l.map b64) ++ " ]"

def writeChunks (outDir prefix_ : String) (hdr : String → String → String) (chunk : Nat)
    (tests : Array String) : IO Nat := do
  let nFiles := (tests.size + chunk - 1) / chunk
  for f in [0:nFiles] do
    let mod := s!"{prefix_}{f}"
    let mut body := ""
    for k in [f*chunk:min tests.size ((f+1)*chunk)] do
      body := body ++ tests[k]!
    IO.FS.writeFile s!"{outDir}/{mod}.antt" (hdr s!"AArch64.Conformance.{mod}" body ++ body)
  return nFiles

def execHeader (mod _body : String) : String :=
  s!"-- SPDX-License-Identifier: Apache-2.0
-- Generated by arm64-model/conformance/Gen.lean from the DeepMind model. Do not edit.
-- `{mod}`: `execInstPure` from `start` agrees with Lean's on those words.
-- Each test lists the observed values that differ from those of `start`.
use AArch64.Conformance.Support.\{execWord, observe, patch, start}
use X86.Init.\{[], refl, ◌#◌, ◌≡◌, ◌∷◌}

"

def main (args : List String) : IO Unit := do
  let outDir :: chunkS :: files := args | throw (IO.userError "usage: OUTDIR CHUNK FILE...")
  let chunk := chunkS.toNat!
  let mut seen : Std.HashSet UInt32 := {}
  let mut words : Array UInt32 := #[]
  for path in files do
    let bytes ← IO.FS.readBinFile path
    for k in [0:bytes.size / 4] do
      let b i := (bytes.get! (4*k+i)).toUInt32
      let w := b 0 ||| (b 1 <<< 8) ||| (b 2 <<< 16) ||| (b 3 <<< 24)
      if !seen.contains w then
        seen := seen.insert w
        words := words.push w
  let mut decodeTests : Array String := #[]
  let mut execTests : Array String := #[]
  for w in words.qsort (· < ·) do
    let wb : BitVec 32 := BitVec.ofNat 32 w.toNat
    let h := hex w.toNat
    decodeTests := decodeTests.push s!"w{h} : decode {bv wb} ≡ {expected wb}\nunfolding AArch64.Unfold.all\nw{h} = refl\n\n"
    match decode wb with
    | some i =>
      if (instr i).isSome then
        let addrs := match accessBase i with
          | some ea => [ea - 8#64, ea, ea + 8#64, ea + 16#64]
          | none => []
        let obs := observe (execInstPure i start) addrs
        let edits := ((observe start addrs).zip obs).zipIdx.filterMap fun ((a, b), k) =>
          if a == b then none else some s!"({k}, {b64 b})"
        let editStr := if edits.isEmpty then "[]" else "[ " ++ ", ".intercalate edits ++ " ]"
        execTests := execTests.push s!"x{h} : observe (execWord ({h} # 32)) {listStr addrs} ≡ patch (observe start {listStr addrs}) {editStr}\nunfolding AArch64.Unfold.all\nx{h} = refl\n\n"
    | none => pure ()
  let nd ← writeChunks outDir "DecodeCorpus" header chunk decodeTests
  let ne ← writeChunks outDir "ExecCorpus" execHeader chunk execTests
  IO.println s!"{decodeTests.size} decode tests in {nd} files, {execTests.size} exec tests in {ne} files"
