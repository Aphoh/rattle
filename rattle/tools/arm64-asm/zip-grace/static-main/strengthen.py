from pathlib import Path
import sys

root = Path(sys.argv[1])
proofs = root / "rattle/tools/arm64-asm/proofs"

def change(folder, fn):
    path = proofs / folder / "src/Lib.antt"
    old = path.read_text()
    new = fn(old)
    assert new != old, path
    temp = path.with_suffix(".tmp")
    temp.write_text(new)
    temp.replace(path)

def one(text, old, new):
    assert text.count(old) == 1, old
    return text.replace(old, new)

def add_gap(text, mem_equality, permission):
    return one(text, "    let tls_cells = λ", f"""    let image_gap = λ (a : Bits 64) (lo : 0x4600b0 ≤ toNat a) (hi : toNat a < 0x490000)
        (outside : (toNat a < 0x47efb0) ⊎ (0x47efe0 ≤ toNat a)).
        ap (λ m. m.cells a) tail.8
        ∙ stack_tls_frame {permission}.mem (q.regs (12 # 5)) (q.regs (13 # 5)) a outside
        ∙ grown_cells_outside q base a (inl (omega (hi, exact_base, low_guard)))
        ∙ ap (λ m. m.cells a) {mem_equality}
        ∙ f.gap a lo (omega (hi, low_guard, inside)) in
    let tls_cells = λ""")

field = """    pub image_gap : (a : Bits 64) → 0x4600b0 ≤ toNat a → toNat a < 0x490000 →
        ((toNat a < 0x47efb0) ⊎ (0x47efe0 ≤ toNat a)) →
        out.mem.cells a ≡ (launch_cpu l).mem.cells a
"""

def insert_field(text):
    return one(text, "    pub lower_cells", field + "    pub lower_cells")

def startup(text):
    text = one(text, "from std.Logic use inl, inr\n", "from std.Logic use inl, inr, ◌⊎◌\n")
    text = insert_field(text)
    text = add_gap(text, "probe.4", "(wrapSvcState q (grown_answer q base))")
    return one(text, "kept_cells = kept; tls_cells = tls_cells;", "kept_cells = kept; image_gap = image_gap; tls_cells = tls_cells;")

def main(text):
    text = "from std.Logic use ◌⊎◌\n" + insert_field(text)
    return one(text, "        kept_cells = λ a lo hi.", """        image_gap = λ a lo hi outside.
            ap (λ m. m.cells a) entered.frame.mem ∙ restoring.image_gap a lo hi outside;
        kept_cells = λ a lo hi.""")

def tails(text):
    text = add_gap(text, "call.mem", "reply")
    text = one(text, "kept_cells = kept; tls_cells = tls_cells;", "kept_cells = kept; image_gap = image_gap; tls_cells = tls_cells;")
    return one(text, "        kept_cells = λ a lo hi.", """        image_gap = λ a lo hi outside.
            ap (λ m. m.cells a) kept.mem ∙ restored.image_gap a lo hi outside;
        kept_cells = λ a lo hi.""")

change("zip-startup-return-check", startup)
change("zip-launch-main-check", main)
change("zip-process-main-tail-check", tails)
change("zip-deterministic-startup-check", tails)

