/-
Independent FP oracle conformance generator using `kim-em/lean-hardware-float` (Apache-2.0, AArch64Float).
Generates `AArch64/Conformance/FpHardwareFloat.antt` with kernel-checked `refl` proofs checking:
  1. Scalar binary32 and binary64 FP operations (result bits AND FPSR flags under FPCR = 0)
     across normals, subnormals, ±0, ±inf, rounding ties, overflow, underflow, and canonical NaNs.
  2. All backend-emitted vector FP instructions (FADD, FSUB, FMUL, FDIV, FCMEQ, FCMGE, FCMGT,
     FMAX, FMIN, FMAXNM, FMINNM on 4S, 2S, 2D) evaluated as per-lane `AArch64Float.Ref` scalar ops
     with FPSR flags OR'd across lanes.
Usage: lake env lean --run GenHardwareFloat.lean OUTFILE
-/
import AArch64Float.Ref.Ops
open IEEEFloat AArch64Float

def hex (n : Nat) : String := "0x" ++ String.ofList (Nat.toDigits 16 n)
def bv32 (b : BitVec 32) : String := s!"({hex b.toNat} # 32)"
def bv64 (b : BitVec 64) : String := s!"({hex b.toNat} # 64)"
def bv128 (b : BitVec 128) : String := s!"({hex b.toNat} # 128)"

def fpsr32 (fl : Flags) : BitVec 32 := (fpsrOfFlags fl).setWidth 32

-- Same initial vector registers as `AArch64.Conformance.Support.fpVReg`.
def fpVReg (i : Nat) : BitVec 128 :=
  match i with
  | 0 => 0x4004000000000000#64 ++ 0x3ff8000000000000#64 -- f64: [1.5, 2.5]
  | 1 => 0xc006000000000000#64 ++ 0x4002000000000000#64 -- f64: [2.25, -2.75]
  | 2 => 0xbf80000040200000#64 ++ 0x3fc00000c0300000#64 -- f32: [-2.75, 1.5, 2.5, -1.0]
  | 3 => 0x40490fdb3f3504f3#64 ++ 0x8000000000000001#64 -- f32: [subnorm_min, -0.0, 0.70710677, pi]
  | 4 => 0x7ff0000000000000#64 ++ 0xfff0000000000000#64 -- f64: [-inf, +inf]
  | 5 => 0x00000003fffffffd#64 ++ 0x00000002fffffffe#64
  | 6 => 0x7ff8000000000001#64 ++ 0x7ff8000000000001#64
  | 7 => 0x7fc000017f800001#64 ++ 0x7f800000ff800000#64
  | _ => 0#128

def lane32 (v : BitVec 128) (k : Nat) : BitVec 32 := (v >>> (k * 32)).setWidth 32
def lane64 (v : BitVec 128) (k : Nat) : BitVec 64 := (v >>> (k * 64)).setWidth 64

def zip32 (nLanes : Nat) (vn vm : BitVec 128)
    (f : BitVec 32 → BitVec 32 → BitVec 32 × Flags) : BitVec 128 × BitVec 32 := Id.run do
  let mut acc : BitVec 128 := 0#128
  let mut fl : BitVec 32 := 0#32
  for i in [0:nLanes] do
    let (r, f') := f (lane32 vn i) (lane32 vm i)
    acc := acc ||| (r.setWidth 128 <<< (i * 32))
    fl := fl ||| fpsr32 f'
  return (acc, fl)

def zip64 (vn vm : BitVec 128)
    (f : BitVec 64 → BitVec 64 → BitVec 64 × Flags) : BitVec 128 × BitVec 32 := Id.run do
  let mut acc : BitVec 128 := 0#128
  let mut fl : BitVec 32 := 0#32
  for i in [0:2] do
    let (r, f') := f (lane64 vn i) (lane64 vm i)
    acc := acc ||| (r.setWidth 128 <<< (i * 64))
    fl := fl ||| fpsr32 f'
  return (acc, fl)

def cmpMask32 (pred : Ordering → Bool) (signal : Bool) (a b : BitVec 32) : BitVec 32 × Flags :=
  let (nzcv, fl) := Ref.fpCompare Format.binary32 Env.default signal a b
  -- NZCV: lt=1000(8), eq=0110(6), gt=0010(2), un=0011(3)
  let ok := match nzcv.toNat with
    | 8 => pred .lt
    | 6 => pred .eq
    | 2 => pred .gt
    | _ => false
  (if ok then 0xffffffff#32 else 0#32, fl)

def cmpMask64 (pred : Ordering → Bool) (signal : Bool) (a b : BitVec 64) : BitVec 64 × Flags :=
  let (nzcv, fl) := Ref.fpCompare Format.binary64 Env.default signal a b
  let ok := match nzcv.toNat with
    | 8 => pred .lt
    | 6 => pred .eq
    | 2 => pred .gt
    | _ => false
  (if ok then 0xffffffffffffffff#64 else 0#64, fl)

def main (args : List String) : IO Unit := do
  let [outFile] := args | throw (IO.userError "usage: OUTFILE")
  let env := Env.default
  let mut body := ""
  let mut count := 0

  -- 1. Scalar binary32 arithmetic & special values
  let f32Pairs : List (String × BitVec 32 × BitVec 32) :=
    [ ("norm",    0x3fc00000#32, 0x40200000#32) -- 1.5, 2.5
    , ("neg",     0xc0300000#32, 0x3f800000#32) -- -2.75, 1.0
    , ("subnorm", 0x00000001#32, 0x00000003#32) -- min subnorm, 3*min subnorm
    , ("zeros",   0x80000000#32, 0x00000000#32) -- -0.0, +0.0
    , ("infs",    0x7f800000#32, 0xff800000#32) -- +inf, -inf
    , ("ovf",     0x7f7fffff#32, 0x7f7fffff#32) -- max_finite, max_finite
    , ("tie",     0x3f800000#32, 0x33800000#32) -- 1.0, 2^-24 (halfway tie to even)
    , ("cancel",  0x40490fdb#32, 0xc0490fdb#32) -- pi, -pi
    ]
  for (tag, a, b) in f32Pairs do
    let (rAdd, flAdd) := Ref.fadd Format.binary32 env a b
    let (rSub, flSub) := Ref.fsub Format.binary32 env a b
    let (rMul, flMul) := Ref.fmul Format.binary32 env a b
    let (rDiv, flDiv) := Ref.fdiv Format.binary32 env a b
    let (rMin, flMin) := Ref.fmin Format.binary32 env a b
    let (rMax, flMax) := Ref.fmax Format.binary32 env a b
    let (rMinNm, flMinNm) := Ref.fminnm Format.binary32 env a b
    let (rMaxNm, flMaxNm) := Ref.fmaxnm Format.binary32 env a b
    body := body ++ s!"f32_add_{tag} : fpAdd fpFormat32 RNE {bv32 a} {bv32 b} ≡ ({bv32 rAdd}, {bv32 (fpsr32 flAdd)})\nunfolding AArch64.Unfold.all\nf32_add_{tag} = refl\n\n"
    body := body ++ s!"f32_sub_{tag} : fpSub fpFormat32 RNE {bv32 a} {bv32 b} ≡ ({bv32 rSub}, {bv32 (fpsr32 flSub)})\nunfolding AArch64.Unfold.all\nf32_sub_{tag} = refl\n\n"
    body := body ++ s!"f32_mul_{tag} : fpMul fpFormat32 RNE {bv32 a} {bv32 b} ≡ ({bv32 rMul}, {bv32 (fpsr32 flMul)})\nunfolding AArch64.Unfold.all\nf32_mul_{tag} = refl\n\n"
    body := body ++ s!"f32_div_{tag} : fpDiv fpFormat32 RNE {bv32 a} {bv32 b} ≡ ({bv32 rDiv}, {bv32 (fpsr32 flDiv)})\nunfolding AArch64.Unfold.all\nf32_div_{tag} = refl\n\n"
    body := body ++ s!"f32_min_{tag} : fpMinMax fpFormat32 false false {bv32 a} {bv32 b} ≡ ({bv32 rMin}, {bv32 (fpsr32 flMin)})\nunfolding AArch64.Unfold.all\nf32_min_{tag} = refl\n\n"
    body := body ++ s!"f32_max_{tag} : fpMinMax fpFormat32 true false {bv32 a} {bv32 b} ≡ ({bv32 rMax}, {bv32 (fpsr32 flMax)})\nunfolding AArch64.Unfold.all\nf32_max_{tag} = refl\n\n"
    body := body ++ s!"f32_minnm_{tag} : fpMinMax fpFormat32 false true {bv32 a} {bv32 b} ≡ ({bv32 rMinNm}, {bv32 (fpsr32 flMinNm)})\nunfolding AArch64.Unfold.all\nf32_minnm_{tag} = refl\n\n"
    body := body ++ s!"f32_maxnm_{tag} : fpMinMax fpFormat32 true true {bv32 a} {bv32 b} ≡ ({bv32 rMaxNm}, {bv32 (fpsr32 flMaxNm)})\nunfolding AArch64.Unfold.all\nf32_maxnm_{tag} = refl\n\n"
    count := count + 8

  -- 2. Scalar binary64 arithmetic & special values
  let f64Pairs : List (String × BitVec 64 × BitVec 64) :=
    [ ("norm",    0x3ff8000000000000#64, 0x4004000000000000#64) -- 1.5, 2.5
    , ("neg",     0xc006000000000000#64, 0x4002000000000000#64) -- -2.75, 2.25
    , ("subnorm", 0x0000000000000001#64, 0x0000000000000007#64) -- subnormals
    , ("zeros",   0x8000000000000000#64, 0x0000000000000000#64) -- -0.0, +0.0
    , ("infs",    0x7ff0000000000000#64, 0xfff0000000000000#64) -- +inf, -inf
    , ("ovf",     0x7fefffffffffffff#64, 0x7fefffffffffffff#64) -- max_finite + max_finite
    , ("tie",     0x3ff0000000000000#64, 0x3ca0000000000000#64) -- 1.0, 2^-53
    ]
  for (tag, a, b) in f64Pairs do
    let (rAdd, flAdd) := Ref.fadd Format.binary64 env a b
    let (rSub, flSub) := Ref.fsub Format.binary64 env a b
    let (rMul, flMul) := Ref.fmul Format.binary64 env a b
    let (rDiv, flDiv) := Ref.fdiv Format.binary64 env a b
    body := body ++ s!"f64_add_{tag} : fpAdd fpFormat64 RNE {bv64 a} {bv64 b} ≡ ({bv64 rAdd}, {bv32 (fpsr32 flAdd)})\nunfolding AArch64.Unfold.all\nf64_add_{tag} = refl\n\n"
    body := body ++ s!"f64_sub_{tag} : fpSub fpFormat64 RNE {bv64 a} {bv64 b} ≡ ({bv64 rSub}, {bv32 (fpsr32 flSub)})\nunfolding AArch64.Unfold.all\nf64_sub_{tag} = refl\n\n"
    body := body ++ s!"f64_mul_{tag} : fpMul fpFormat64 RNE {bv64 a} {bv64 b} ≡ ({bv64 rMul}, {bv32 (fpsr32 flMul)})\nunfolding AArch64.Unfold.all\nf64_mul_{tag} = refl\n\n"
    body := body ++ s!"f64_div_{tag} : fpDiv fpFormat64 RNE {bv64 a} {bv64 b} ≡ ({bv64 rDiv}, {bv32 (fpsr32 flDiv)})\nunfolding AArch64.Unfold.all\nf64_div_{tag} = refl\n\n"
    count := count + 4

  -- 3. Scalar sqrt, FMA, conversions (f32 <-> f64, int <-> float)
  for (tag, a) in [("four", 0x40800000#32), ("two", 0x40000000#32), ("neg", 0xbf800000#32), ("neg0", 0x80000000#32), ("sub", 0x00000004#32)] do
    let (r, fl) := Ref.fsqrt Format.binary32 env a
    body := body ++ s!"f32_sqrt_{tag} : fpSqrt fpFormat32 RNE {bv32 a} ≡ ({bv32 r}, {bv32 (fpsr32 fl)})\nunfolding AArch64.Unfold.all\nf32_sqrt_{tag} = refl\n\n"
    count := count + 1
  for (tag, a) in [("nine", 0x4022000000000000#64), ("two", 0x4000000000000000#64), ("neg", 0xbff0000000000000#64), ("neg0", 0x8000000000000000#64)] do
    let (r, fl) := Ref.fsqrt Format.binary64 env a
    body := body ++ s!"f64_sqrt_{tag} : fpSqrt fpFormat64 RNE {bv64 a} ≡ ({bv64 r}, {bv32 (fpsr32 fl)})\nunfolding AArch64.Unfold.all\nf64_sqrt_{tag} = refl\n\n"
    count := count + 1
  -- FMA: a + n * m (exact cancellation & double-rounding avoidance)
  for (tag, n, m, a) in
      [ ("basic", 0x3fc00000#32, 0x40200000#32, 0x3f800000#32)
      , ("cancel", 0x3f800001#32, 0x3f800001#32, 0xbf800002#32) ] do
    let (r, fl) := Ref.fmadd Format.binary32 env n m a
    body := body ++ s!"f32_fma_{tag} : fpFma fpFormat32 RNE {bv32 a} {bv32 n} {bv32 m} ≡ ({bv32 r}, {bv32 (fpsr32 fl)})\nunfolding AArch64.Unfold.all\nf32_fma_{tag} = refl\n\n"
    count := count + 1
  -- FCVT, SCVTF, UCVTF, FCVTZS, FCVTZU
  for (tag, x) in [("pi", 0x400921fb54442d18#64), ("sub", 0x3800000000000001#64), ("ovf", 0x47f0000000000000#64)] do
    let (r, fl) := Ref.fcvt env Format.binary64 Format.binary32 x
    body := body ++ s!"fcvt_d2s_{tag} : fpConvert fpFormat64 fpFormat32 RNE {bv64 x} ≡ ({bv32 r}, {bv32 (fpsr32 fl)})\nunfolding AArch64.Unfold.all\nfcvt_d2s_{tag} = refl\n\n"
    count := count + 1
  for (tag, x) in [("pos", 42#64), ("neg", (BitVec.ofInt 64 (-1234567))), ("min", 0x8000000000000000#64)] do
    let (rs, fls) := Ref.scvtf Format.binary64 env x
    let (ru, flu) := Ref.ucvtf Format.binary64 env x
    body := body ++ s!"scvtf_x2d_{tag} : fixedToFp fpFormat64 false RNE 0 {bv64 x} ≡ ({bv64 rs}, {bv32 (fpsr32 fls)})\nunfolding AArch64.Unfold.all\nscvtf_x2d_{tag} = refl\n\n"
    body := body ++ s!"ucvtf_x2d_{tag} : fixedToFp fpFormat64 true RNE 0 {bv64 x} ≡ ({bv64 ru}, {bv32 (fpsr32 flu)})\nunfolding AArch64.Unfold.all\nucvtf_x2d_{tag} = refl\n\n"
    count := count + 2
  for (tag, x) in [("pos", 0x4045400000000000#64), ("neg", 0xc05ec00000000000#64), ("ovf", 0x43f0000000000000#64), ("inf", 0x7ff0000000000000#64)] do
    let (rs, fls) := Ref.fcvtzs Format.binary64 env 64 x
    let (ru, flu) := Ref.fcvtzu Format.binary64 env 64 x
    body := body ++ s!"fcvtzs_d2x_{tag} : fpToInt fpFormat64 64 false RTZ 0 {bv64 x} ≡ ({bv64 rs}, {bv32 (fpsr32 fls)})\nunfolding AArch64.Unfold.all\nfcvtzs_d2x_{tag} = refl\n\n"
    body := body ++ s!"fcvtzu_d2x_{tag} : fpToInt fpFormat64 64 true RTZ 0 {bv64 x} ≡ ({bv64 ru}, {bv32 (fpsr32 flu)})\nunfolding AArch64.Unfold.all\nfcvtzu_d2x_{tag} = refl\n\n"
    count := count + 2

  -- 4. Vector FP instructions (per-lane AArch64Float.Ref oracle vs execWordFp!)
  let v0 := fpVReg 0
  let v1 := fpVReg 1
  let v2 := fpVReg 2
  let v3 := fpVReg 3
  let vecTests : List (String × BitVec 32 × BitVec 128 × BitVec 32) :=
    let mk32 (nm : String) (w : BitVec 32) (nL : Nat) (f : BitVec 32 → BitVec 32 → BitVec 32 × Flags) :=
      let (res, fl) := zip32 nL v2 v3 f
      (nm, w, res, fl)
    let mk64 (nm : String) (w : BitVec 32) (f : BitVec 64 → BitVec 64 → BitVec 64 × Flags) :=
      let (res, fl) := zip64 v0 v1 f
      (nm, w, res, fl)
    [ mk32 "fadd_4s"   0x4e23d440#32 4 (Ref.fadd Format.binary32 env)
    , mk32 "fadd_2s"   0x0e23d440#32 2 (Ref.fadd Format.binary32 env)
    , mk64 "fadd_2d"   0x4e61d400#32   (Ref.fadd Format.binary64 env)
    , mk32 "fsub_4s"   0x4ea3d440#32 4 (Ref.fsub Format.binary32 env)
    , mk32 "fsub_2s"   0x0ea3d440#32 2 (Ref.fsub Format.binary32 env)
    , mk64 "fsub_2d"   0x4ee1d400#32   (Ref.fsub Format.binary64 env)
    , mk32 "fmul_4s"   0x6e23dc40#32 4 (Ref.fmul Format.binary32 env)
    , mk32 "fmul_2s"   0x2e23dc40#32 2 (Ref.fmul Format.binary32 env)
    , mk64 "fmul_2d"   0x6e61dc00#32   (Ref.fmul Format.binary64 env)
    , mk32 "fdiv_4s"   0x6e23fc40#32 4 (Ref.fdiv Format.binary32 env)
    , mk32 "fdiv_2s"   0x2e23fc40#32 2 (Ref.fdiv Format.binary32 env)
    , mk64 "fdiv_2d"   0x6e61fc00#32   (Ref.fdiv Format.binary64 env)
    , mk32 "fcmeq_4s"  0x4e23e440#32 4 (cmpMask32 (· == .eq) false)
    , mk64 "fcmeq_2d"  0x4e61e400#32   (cmpMask64 (· == .eq) false)
    , mk32 "fcmge_4s"  0x6e23e440#32 4 (cmpMask32 (fun o => o == .gt || o == .eq) true)
    , mk64 "fcmge_2d"  0x6e61e400#32   (cmpMask64 (fun o => o == .gt || o == .eq) true)
    , mk32 "fcmgt_4s"  0x6ea3e440#32 4 (cmpMask32 (· == .gt) true)
    , mk64 "fcmgt_2d"  0x6ee1e400#32   (cmpMask64 (· == .gt) true)
    , mk32 "fmax_4s"   0x4e23f440#32 4 (Ref.fmax Format.binary32 env)
    , mk64 "fmax_2d"   0x4e61f400#32   (Ref.fmax Format.binary64 env)
    , mk32 "fmin_4s"   0x4ea3f440#32 4 (Ref.fmin Format.binary32 env)
    , mk64 "fmin_2d"   0x4ee1f400#32   (Ref.fmin Format.binary64 env)
    , mk32 "fmaxnm_4s" 0x4e23c440#32 4 (Ref.fmaxnm Format.binary32 env)
    , mk64 "fmaxnm_2d" 0x4e61c400#32   (Ref.fmaxnm Format.binary64 env)
    , mk32 "fminnm_4s" 0x4ea3c440#32 4 (Ref.fminnm Format.binary32 env)
    , mk64 "fminnm_2d" 0x4ee1c400#32   (Ref.fminnm Format.binary64 env)
    ]
  for (tag, w, res, fl) in vecTests do
    body := body ++ s!"vec_{tag} : execVecFpOut {bv32 w} ≡ ({bv128 res}, {bv32 fl}, 0x20404 # 64)\nunfolding AArch64.Unfold.all\nvec_{tag} = refl\n\n"
    count := count + 1

  let hdr :=
    "-- Generated by arm64-model/conformance/GenHardwareFloat.lean using `kim-em/lean-hardware-float` (AArch64Float, Apache-2.0).\n" ++
    "-- Independent oracle cross-checking bit-exact scalar FP (f32/f64 + FPSR flags under FPCR=0)\n" ++
    "-- and all 26 per-lane vector FP instructions (FADD/FSUB/FMUL/FDIV/FCMEQ/FCMGE/FCMGT/FMAX/FMIN/FMAXNM/FMINNM).\n" ++
    "use AArch64.Conformance.Support.{execVecFpOut}\n" ++
    "use AArch64.Float.{\n" ++
    "    RNE, RTZ, fixedToFp, fpAdd, fpConvert, fpDiv, fpFma, fpFormat32, fpFormat64,\n" ++
    "    fpMinMax, fpMul, fpSqrt, fpSub, fpToInt\n" ++
    "}\n" ++
    "use X86.Init.{false, refl, true, ◌#◌, ◌≡◌}\n\n"
  IO.FS.writeFile outFile (hdr ++ body)
  IO.println s!"wrote {count} lean-hardware-float oracle tests to {outFile}"
