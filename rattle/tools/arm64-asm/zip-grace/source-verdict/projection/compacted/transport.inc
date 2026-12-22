
"GraceZipVerdict.with_items_agrees" :
  "std.Path.◌≡◌" {0} "RattleDenotation.Program.Program"
    ("RattlePruning.Pruned.with_items" "GraceZipVerdict.actual_program" "GraceZipVerdict.kept")
    "ZipGraceOptimizer.ProjectedSelection.projection"
"GraceZipVerdict.with_items_agrees" = "std.Path.refl" {0} "RattleDenotation.Program.Program"
    ("RattlePruning.Pruned.with_items" "GraceZipVerdict.actual_program" "GraceZipVerdict.kept")

"GraceZipVerdict.compacted_at_input" :
  (mapping : "RattleBehavior.Budget.MappingBudget") → (defaults : "RattleBehavior.Budget.RuntimeConfig") →
  (input : "RattleLinuxInputs.Inputs.Inputs") →
  "std.Path.◌≡◌" {0} "std.Bool.Bool" ("RattleLinuxInputs.Inputs.are_possible" input) "std.Bool.true" →
  "ZipGraceOptimizer.SourceTransport.SourceRefinement" mapping
    record {stack_size = defaults.stack_size; thread_overhead = defaults.thread_overhead;
      table_space = defaults.table_space; uses_avx512 = defaults.uses_avx512; inputs = "std.Option.some" input}
    "GraceZipVerdict.actual_program" ("RattleLanguage.Types.scalar" ("RattleLanguage.Syntax.int" "RattleLanguage.Syntax.u8"))
"GraceZipVerdict.compacted_at_input" = λ mapping defaults.
  "ZipGraceOptimizer.SourceTransport.compacted_verdict_at_input" {0, 0} mapping defaults
    "GraceZipVerdict.actual_program"
    ("Rattle-decompress-contracts.main-guarantee" {0} ("RattleSpecs.ThisTarget.targeting" "RattleLanguage.Target.x86_64"))
    "GraceZipVerdict.actual_prunes" "GraceZipVerdict.with_items_agrees"
    "GraceZipVerdict.bound_correct".correct "GraceZipVerdict.bound_whole"

"GraceZipVerdict.compacted_64k_at_input" :
  (maximum : "Prim.Native.Nat.ℕ") → (defaults : "RattleBehavior.Budget.RuntimeConfig") →
  (input : "RattleLinuxInputs.Inputs.Inputs") →
  "std.Path.◌≡◌" {0} "std.Bool.Bool" ("RattleLinuxInputs.Inputs.are_possible" input) "std.Bool.true" →
  "ZipGraceOptimizer.SourceTransport.SourceRefinement"
    record {page_bytes = \nat 65536; max_request = maximum}
    record {stack_size = defaults.stack_size; thread_overhead = defaults.thread_overhead;
      table_space = defaults.table_space; uses_avx512 = defaults.uses_avx512; inputs = "std.Option.some" input}
    "GraceZipVerdict.actual_program" ("RattleLanguage.Types.scalar" ("RattleLanguage.Syntax.int" "RattleLanguage.Syntax.u8"))
"GraceZipVerdict.compacted_64k_at_input" = λ maximum.
  "GraceZipVerdict.compacted_at_input" ("ZipGraceOptimizer.Result.grace_mapping" maximum)

