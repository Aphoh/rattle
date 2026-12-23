
"GraceZipVerdict.optimized_with_shrink_reset_at_input" :
  (mapping : "RattleBehavior.Budget.MappingBudget") → (defaults : "RattleBehavior.Budget.RuntimeConfig") →
  "ZipShrink.Aggregate.Remaining" →
  (input : "RattleLinuxInputs.Inputs.Inputs") →
  "std.Path.◌≡◌" {0} "std.Bool.Bool" ("RattleLinuxInputs.Inputs.are_possible" input) "std.Bool.true" →
  "TableInlining.PostRefinement" mapping
    record {stack_size = defaults.stack_size; thread_overhead = defaults.thread_overhead;
      table_space = defaults.table_space; uses_avx512 = defaults.uses_avx512; inputs = "std.Option.some" input}
    "GraceZipVerdict.actual_program"
"GraceZipVerdict.optimized_with_shrink_reset_at_input" = λ mapping defaults rest input possible.
  "GraceZipVerdict.optimized_with_recent_at_input" mapping defaults ("ZipShrink.Aggregate.extend_recent" rest) input possible

"GraceZipVerdict.optimized_with_shrink_reset_64k_at_input" :
  (maximum : "Prim.Native.Nat.ℕ") → (defaults : "RattleBehavior.Budget.RuntimeConfig") →
  "ZipShrink.Aggregate.Remaining" →
  (input : "RattleLinuxInputs.Inputs.Inputs") →
  "std.Path.◌≡◌" {0} "std.Bool.Bool" ("RattleLinuxInputs.Inputs.are_possible" input) "std.Bool.true" →
  "TableInlining.PostRefinement"
    record {page_bytes = \nat 65536; max_request = maximum}
    record {stack_size = defaults.stack_size; thread_overhead = defaults.thread_overhead;
      table_space = defaults.table_space; uses_avx512 = defaults.uses_avx512; inputs = "std.Option.some" input}
    "GraceZipVerdict.actual_program"
"GraceZipVerdict.optimized_with_shrink_reset_64k_at_input" = λ maximum.
  "GraceZipVerdict.optimized_with_shrink_reset_at_input" ("ZipGraceOptimizer.Result.grace_mapping" maximum)
