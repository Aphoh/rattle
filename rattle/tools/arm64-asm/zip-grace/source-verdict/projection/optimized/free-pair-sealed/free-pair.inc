
"GraceZipVerdict.optimized_with_free_pair_at_input" :
  (mapping : "RattleBehavior.Budget.MappingBudget") → (defaults : "RattleBehavior.Budget.RuntimeConfig") →
  "ZipFreePair.Aggregate.Remaining" →
  (input : "RattleLinuxInputs.Inputs.Inputs") →
  "std.Path.◌≡◌" {0} "std.Bool.Bool" ("RattleLinuxInputs.Inputs.are_possible" input) "std.Bool.true" →
  "TableInlining.PostRefinement" mapping
    record {stack_size = defaults.stack_size; thread_overhead = defaults.thread_overhead;
      table_space = defaults.table_space; uses_avx512 = defaults.uses_avx512; inputs = "std.Option.some" input}
    "GraceZipVerdict.actual_program"
"GraceZipVerdict.optimized_with_free_pair_at_input" = λ mapping defaults rest input possible.
  "GraceZipVerdict.optimized_with_sweep_at_input" mapping defaults ("ZipFreePair.Aggregate.extend_prior" rest) input possible

"GraceZipVerdict.optimized_with_free_pair_64k_at_input" :
  (maximum : "Prim.Native.Nat.ℕ") → (defaults : "RattleBehavior.Budget.RuntimeConfig") →
  "ZipFreePair.Aggregate.Remaining" →
  (input : "RattleLinuxInputs.Inputs.Inputs") →
  "std.Path.◌≡◌" {0} "std.Bool.Bool" ("RattleLinuxInputs.Inputs.are_possible" input) "std.Bool.true" →
  "TableInlining.PostRefinement"
    record {page_bytes = \nat 65536; max_request = maximum}
    record {stack_size = defaults.stack_size; thread_overhead = defaults.thread_overhead;
      table_space = defaults.table_space; uses_avx512 = defaults.uses_avx512; inputs = "std.Option.some" input}
    "GraceZipVerdict.actual_program"
"GraceZipVerdict.optimized_with_free_pair_64k_at_input" = λ maximum.
  "GraceZipVerdict.optimized_with_free_pair_at_input" ("ZipGraceOptimizer.Result.grace_mapping" maximum)
