#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""
Second independent vector-FP oracle generator using `rems-project/sail-arm`
(ARM ASL-derived `__DecodeA64_DataProcFPSIMD` bit-pattern clauses in `arm-v9.4-a/src/instrs64.sail`)
cross-checked with `qemu-aarch64-static` execution under FPCR = 0.

Writes `refl` tests of decode and execution for 26 vector FP instructions
(FADD, FSUB, FMUL, FDIV, FCMEQ, FCMGE, FCMGT, FMAX, FMIN, FMAXNM, FMINNM on 4S, 2S, 2D).
It needs `aarch64-linux-gnu-gcc` and `qemu-aarch64-static` on PATH.

    python3 gen_vecfp_sail.py SAIL_ARM/arm-v9.4-a/src/instrs64.sail ../antt/AArch64/Conformance/VecFpSail.antt
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

# (name, asm, word, expected_sail_decoder_substr)
VEC_FP_TESTS = [
    ("fadd_4s",   "fadd v0.4s, v2.4s, v3.4s",   0x4e23d440, "decode_fadd_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_add_fp("),
    ("fadd_2s",   "fadd v0.2s, v2.2s, v3.2s",   0x0e23d440, "decode_fadd_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_add_fp("),
    ("fadd_2d",   "fadd v0.2d, v0.2d, v1.2d",   0x4e61d400, "decode_fadd_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_add_fp("),
    ("fsub_4s",   "fsub v0.4s, v2.4s, v3.4s",   0x4ea3d440, "decode_fsub_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_sub_fp_simd("),
    ("fsub_2s",   "fsub v0.2s, v2.2s, v3.2s",   0x0ea3d440, "decode_fsub_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_sub_fp_simd("),
    ("fsub_2d",   "fsub v0.2d, v0.2d, v1.2d",   0x4ee1d400, "decode_fsub_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_sub_fp_simd("),
    ("fmul_4s",   "fmul v0.4s, v2.4s, v3.4s",   0x6e23dc40, "decode_fmul_advsimd_vec_aarch64_instrs_vector_arithmetic_binary_uniform_mul_fp_product("),
    ("fmul_2s",   "fmul v0.2s, v2.2s, v3.2s",   0x2e23dc40, "decode_fmul_advsimd_vec_aarch64_instrs_vector_arithmetic_binary_uniform_mul_fp_product("),
    ("fmul_2d",   "fmul v0.2d, v0.2d, v1.2d",   0x6e61dc00, "decode_fmul_advsimd_vec_aarch64_instrs_vector_arithmetic_binary_uniform_mul_fp_product("),
    ("fdiv_4s",   "fdiv v0.4s, v2.4s, v3.4s",   0x6e23fc40, "decode_fdiv_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_div("),
    ("fdiv_2s",   "fdiv v0.2s, v2.2s, v3.2s",   0x2e23fc40, "decode_fdiv_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_div("),
    ("fdiv_2d",   "fdiv v0.2d, v0.2d, v1.2d",   0x6e61fc00, "decode_fdiv_advsimd_aarch64_instrs_vector_arithmetic_binary_uniform_div("),
    ("fcmeq_4s",  "fcmeq v0.4s, v2.4s, v3.4s",  0x4e23e440, "decode_fcmeq_advsimd_reg_aarch64_instrs_vector_arithmetic_binary_uniform_cmp_fp_simd("),
    ("fcmeq_2d",  "fcmeq v0.2d, v0.2d, v1.2d",  0x4e61e400, "decode_fcmeq_advsimd_reg_aarch64_instrs_vector_arithmetic_binary_uniform_cmp_fp_simd("),
    ("fcmge_4s",  "fcmge v0.4s, v2.4s, v3.4s",  0x6e23e440, "decode_fcmge_advsimd_reg_aarch64_instrs_vector_arithmetic_binary_uniform_cmp_fp_simd("),
    ("fcmge_2d",  "fcmge v0.2d, v0.2d, v1.2d",  0x6e61e400, "decode_fcmge_advsimd_reg_aarch64_instrs_vector_arithmetic_binary_uniform_cmp_fp_simd("),
    ("fcmgt_4s",  "fcmgt v0.4s, v2.4s, v3.4s",  0x6ea3e440, "decode_fcmgt_advsimd_reg_aarch64_instrs_vector_arithmetic_binary_uniform_cmp_fp_simd("),
    ("fcmgt_2d",  "fcmgt v0.2d, v0.2d, v1.2d",  0x6ee1e400, "decode_fcmgt_advsimd_reg_aarch64_instrs_vector_arithmetic_binary_uniform_cmp_fp_simd("),
    ("fmax_4s",   "fmax v0.4s, v2.4s, v3.4s",   0x4e23f440, "decode_fmax_advsimd_"),
    ("fmax_2d",   "fmax v0.2d, v0.2d, v1.2d",   0x4e61f400, "decode_fmax_advsimd_"),
    ("fmin_4s",   "fmin v0.4s, v2.4s, v3.4s",   0x4ea3f440, "decode_fmin_advsimd_"),
    ("fmin_2d",   "fmin v0.2d, v0.2d, v1.2d",   0x4ee1f400, "decode_fmin_advsimd_"),
    ("fmaxnm_4s", "fmaxnm v0.4s, v2.4s, v3.4s", 0x4e23c440, "decode_fmaxnm_advsimd_"),
    ("fmaxnm_2d", "fmaxnm v0.2d, v0.2d, v1.2d", 0x4e61c400, "decode_fmaxnm_advsimd_"),
    ("fminnm_4s", "fminnm v0.4s, v2.4s, v3.4s", 0x4ea3c440, "decode_fminnm_advsimd_"),
    ("fminnm_2d", "fminnm v0.2d, v0.2d, v1.2d", 0x4ee1c400, "decode_fminnm_advsimd_"),
]


def parse_sail_decode_clauses(sail_text: str):
    """Extract (bit_pattern_32, body_call) from `__DecodeA64_DataProcFPSIMD` clauses."""
    pat = re.compile(
        r"function clause __DecodeA64_DataProcFPSIMD \(\(pc, \(\[([^\]]+)\] as __opcode\)\)[^\n]*\n(.*?)\n\}",
        re.S,
    )
    clauses = []
    for m in pat.finditer(sail_text):
        bits = [b.strip() for b in m.group(1).split(",")]
        if len(bits) == 32:
            clauses.append((bits, m.group(2)))
    return clauses


def matches_sail_pattern(word: int, bits: list[str]) -> bool:
    for idx, b in enumerate(bits):
        bit_val = (word >> (31 - idx)) & 1
        if b == "bitzero" and bit_val != 0:
            return False
        if b == "bitone" and bit_val != 1:
            return False
    return True


def run_qemu_oracle():
    """Compile and run an AArch64 static binary under qemu-aarch64-static for all 26 vector FP ops."""
    cases_c = []
    for name, asm, word, _ in VEC_FP_TESTS:
        cases_c.append(f"""
  {{
    uint64_t out_lo, out_hi, fpsr;
    uint64_t z = 0;
    __asm__ volatile(
      "msr fpcr, %[z]\\n"
      "msr fpsr, %[z]\\n"
      "ldr q0, [%[v0]]\\n"
      "ldr q1, [%[v1]]\\n"
      "ldr q2, [%[v2]]\\n"
      "ldr q3, [%[v3]]\\n"
      "{asm}\\n"
      "str q0, [%[out]]\\n"
      "mrs %[fpsr], fpsr\\n"
      : [fpsr] "=&r" (fpsr)
      : [z] "r" (z), [v0] "r" (v0), [v1] "r" (v1), [v2] "r" (v2), [v3] "r" (v3), [out] "r" (out)
      : "v0", "v1", "v2", "v3", "memory"
    );
    out_lo = out[0]; out_hi = out[1];
    printf("{name} %016" PRIx64 "%016" PRIx64 " %08" PRIx64 "\\n", out_hi, out_lo, fpsr & 0x9fULL);
  }}""")
    src = f"""
#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
int main(void) {{
  uint64_t v0[2] __attribute__((aligned(16))) = {{ 0x3ff8000000000000ULL, 0x4004000000000000ULL }};
  uint64_t v1[2] __attribute__((aligned(16))) = {{ 0x4002000000000000ULL, 0xc006000000000000ULL }};
  uint64_t v2[2] __attribute__((aligned(16))) = {{ 0x3fc00000c0300000ULL, 0xbf80000040200000ULL }};
  uint64_t v3[2] __attribute__((aligned(16))) = {{ 0x8000000000000001ULL, 0x40490fdb3f3504f3ULL }};
  uint64_t out[2] __attribute__((aligned(16))) = {{ 0, 0 }};
  {''.join(cases_c)}
  return 0;
}}
"""
    with tempfile.TemporaryDirectory() as td:
        cfile = Path(td) / "oracle.c"
        binfile = Path(td) / "oracle"
        cfile.write_text(src)
        subprocess.run(
            ["aarch64-linux-gnu-gcc", "-O2", "-static", str(cfile), "-o", str(binfile)],
            check=True,
        )
        res = subprocess.run(
            ["qemu-aarch64-static", str(binfile)],
            check=True,
            capture_output=True,
            text=True,
        )
    out = {}
    for line in res.stdout.strip().splitlines():
        name, val128, fpsr = line.split()
        out[name] = (int(val128, 16), int(fpsr, 16))
    return out


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: gen_vecfp_sail.py INSTRS64_SAIL OUTFILE")
    sail_file, out_file = map(Path, sys.argv[1:])
    sail_text = sail_file.read_text()
    clauses = parse_sail_decode_clauses(sail_text)
    print(f"parsed {len(clauses)} __DecodeA64_DataProcFPSIMD clauses from sail-arm")

    # 1. Verify every vector FP word against sail-arm's ARM ASL-derived decoder
    for name, asm, word, expected_decoder in VEC_FP_TESTS:
        matched = [body for bits, body in clauses if matches_sail_pattern(word, bits)]
        if not any(expected_decoder in b for b in matched):
            # Fallback: check if function exists anywhere in sail_text with matching clause
            print(f"ERROR: word {hex(word)} ({asm}) did not match expected sail-arm clause {expected_decoder}", file=sys.stderr)
            for b in matched:
                print("  matched:", b.strip().splitlines()[-1], file=sys.stderr)
            sys.exit(1)
    print(f"verified all {len(VEC_FP_TESTS)} vector FP words against sail-arm __DecodeA64_DataProcFPSIMD")

    # 2. Run qemu-aarch64-static oracle for execution values + FPSR flags
    qemu_results = run_qemu_oracle()

    # 3. Emit AArch64/Conformance/VecFpSail.antt
    lines = [
        "-- SPDX-License-Identifier: Apache-2.0",
        "-- Generated by arm64-model/conformance/gen_vecfp_sail.py.",
        "-- Second independent vector-FP oracle: decode cross-checked against `rems-project/sail-arm`",
        "-- (`arm-v9.4-a/src/instrs64.sail` `__DecodeA64_DataProcFPSIMD`, ARM ASL-derived) and",
        "-- execution + FPSR cross-checked against `qemu-aarch64-static` under FPCR = 0.",
        "use AArch64.Conformance.Support.{execVecFpOut}",
        "use AArch64.Decode.{decode}",
        "use AArch64.Syntax.{simdThreeSame}",
        "use X86.Init.{false, refl, some, true, ◌#◌, ◌≡◌}",
        "",
    ]
    for name, asm, word, _ in VEC_FP_TESTS:
        q = "true" if ((word >> 30) & 1) else "false"
        u = "true" if ((word >> 29) & 1) else "false"
        sz = (word >> 22) & 3
        rm = (word >> 16) & 31
        opc = (word >> 11) & 31
        rn = (word >> 5) & 31
        rd = word & 31
        val128, fpsr = qemu_results[name]
        lines.append(f"-- {asm}")
        lines.append(
            f"sail_dec_{name} : decode ({hex(word)} # 32) ≡ "
            f"some (simdThreeSame {q} {u} ({hex(sz)} # 2) ({hex(rm)} # 5) ({hex(opc)} # 5) ({hex(rn)} # 5) ({hex(rd)} # 5))"
        )
        lines.append("unfolding AArch64.Unfold.all")
        lines.append(f"sail_dec_{name} = refl")
        lines.append("")
        lines.append(
            f"sail_exec_{name} : execVecFpOut ({hex(word)} # 32) ≡ "
            f"({hex(val128)} # 128, {hex(fpsr)} # 32, 0x20404 # 64)"
        )
        lines.append("unfolding AArch64.Unfold.all")
        lines.append(f"sail_exec_{name} = refl")
        lines.append("")

    out_file.write_text("\n".join(lines))
    print(f"wrote {len(VEC_FP_TESTS) * 2} sail-arm/qemu vector FP conformance tests to {out_file}")


if __name__ == "__main__":
    main()
