"""Generate finite exact instruction certificates for KEPT slots 17–31."""
windows = [
    ("entered_loop", 0x413418, 10, 0x413444),
    ("in_bounds", 0x413444, 9, 0x413474),
    ("at_take_swap", 0x413474, 10, 0x41349C),
    ("null_taken", 0x41349C, 15, 0x413588),
    ("ready_for_restore", 0x413588, 15, 0x4135C0),
    ("null_restored", 0x4135C0, 25, 0x4136B0),
    ("round_end", 0x4136B0, 2, 0x413418),
]
prev = "round_state"
heads = []
clauses = []
for name, address, words, target in windows:
    expr = f"symTo (scan_plan {address:#x} {words}) {words} ({target:#x} # 64) ({prev} s i)"
    next_state = f"({name} s i)"
    heads.append(name)
    print(f"\nunfoldable pub {name} : LinuxState → ℕ → Sym")
    print(f"{name} s i = get ({expr})")
    clauses.append((name, address, words, target, prev, next_state, expr))
    prev = name

print("\npub record RoundCertificate (s : LinuxState) (i : ℕ) : Type 0 where")
for name, _, _, _, _, nxt, expr in clauses:
    print(f"    pub reaches_{name} : {expr} ≡ some {nxt}")

print("    pub normal : round_end s i ≡ round_state s (suc i)")

print("\nunfoldable pub scan_eval : Unit {0}")
print("unfolding slot_ranges eval_body exchange_plan_at null_branch ready_to_restore after_restore next_slot")
print("    scan_plan zero_slots round_state advance_round pinR " + " ".join(heads))
print("scan_eval = tt")

registers = [0, 9, 10, 11, 12, 19, 20, 21, 22]
for i in range(15):
    print(f"\nround_regs_{i} : (s : LinuxState) → (round_end s {i}).regs ≡ (round_state s {i+1}).regs")
    print("unfolding scan_eval")
    print(f"round_regs_{i} s = fun_ext (λ j.")
    print(f"    let motive = λ (k : Bits 5). (round_end s {i}).regs k ≡ (round_state s {i+1}).regs k in")
    for reg in registers:
        print(f"    by_cases (j == {reg} # 5) (λ hit. subst motive (sym (eq_of_beq j ({reg} # 5) hit)) refl) (λ away{reg}.")
    no = ", ".join(f"away{r}" for r in registers)
    print(f"    rw ({no}) refl" + ")" * (len(registers) + 1))
    print(f"\ncertificate_{i} : (s : LinuxState) → RoundCertificate s {i}")
    print("unfolding scan_eval")
    print(f"certificate_{i} s = record {{")
    for name, *_ in clauses:
        print(f"    reaches_{name} = refl;")
    print(f"    normal = λ p. record {{ regs = round_regs_{i} s p; sp = (round_state s {i+1}).sp;")
    print(f"        pc = (round_state s {i+1}).pc; flags = (round_state s {i+1}).flags; ws = (round_state s {i+1}).ws }};")
    print("}")

print("\npub run_round : {svc : LinuxState → LinuxState → Type 0} → (l : Launch) → launchOk k64 image l ≡ true →")
print("    (s : LinuxState) → TextIntact l s → AllocatorFrame s → WindowIntact l s →")
print("    (i : ℕ) → RoundCertificate s i → Steps svc (gam s (round_state s i)) (gam s (round_state s (suc i)))")
print("run_round {svc} l ok s text frame keep i cert =")
print("    let fit = λ (a n : ℕ). scan_fits a n in")
for name, address, words, target, prev, nxt, _ in clauses:
    print(f"    let step_{name} = run_ok (fit {address:#x} {words} omega omega l ok s text frame keep) svc")
    print(f"        {words} ({target:#x} # 64) ({prev} s i) {nxt} cert.reaches_{name} in")
for name, *_ in clauses[:-1]:
    print(f"    steps_app step_{name} (")
print("    subst (λ q. Steps svc (gam s (null_restored s i)) (gam s q)) cert.normal step_round_end" + ")" * (len(clauses) - 1))

print("\npub scans_remaining : {svc : LinuxState → LinuxState → Type 0} → (l : Launch) → launchOk k64 image l ≡ true →")
print("    (s : LinuxState) → TextIntact l s → AllocatorFrame s → WindowIntact l s →")
print("    Steps svc (gam s (round_state s 0)) (gam s (round_state s 15))")
print("scans_remaining l ok s text frame keep =")
for i in range(15):
    print(f"    let r{i} = run_round l ok s text frame keep {i} (certificate_{i} s) in")
for i in range(14):
    print(f"    steps_app r{i} (")
print("    r14" + ")" * 14)
