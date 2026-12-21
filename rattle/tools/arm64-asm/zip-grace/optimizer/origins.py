#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Append to test-only PR27 capture. Export every specialized job's descriptor independently of exposure."""
from pathlib import Path

optimizer = Path("compiler/backend/passes/optimize")
record = optimizer/"rewrite/src/lib.rt"
output = optimizer/"src/waves/output.rt"
replace(record, "pub struct Rewrite {", """pub struct Rewrite {
    captured: Vec<Named<PackedFunction>>,""")
replace(record, "            missed: Vec::new(),", """            missed: Vec::new(),
            captured: Vec::new(),""")
replace(record, "    pub fn missed(&self)", """    pub fn with_captured(self, captured: Vec<Named<PackedFunction>>) -> Self {
        Rewrite { captured, ..self }
    }

    pub fn captured(&self) -> &[Named<PackedFunction>] {
        &self.captured
    }

    pub fn missed(&self)""")
# Use the producer's own ordinary descriptor builder on every job. Keep the
# exposure filter on the original call and all inputs to apply unchanged.
replace(output, "    let exposed = describe_exposed(&jobs);", """    let exposed = describe_exposed(&jobs, false);
    let captured = describe_exposed(&jobs, true);""")
replace(output, "changed, exposed))", "changed, exposed).with_captured(captured))")
replace(output, "fn describe_exposed(jobs: &Jobs<'_, '_>)", "fn describe_exposed(jobs: &Jobs<'_, '_>, all: bool)")
replace(output, "add_exposed(jobs, node, &mut mentioned, &mut exposed);", "add_exposed(jobs, node, &mut mentioned, &mut exposed, all);")
replace(output, "    out: &mut Vec<Named<PackedFunction>>,", "    out: &mut Vec<Named<PackedFunction>>,\n    all: bool,")
replace(output, "description(jobs, node, mentioned)", "description(jobs, node, mentioned, all)")
replace(output, "    mentioned: &mut Mentioned,\n) -> Option", "    mentioned: &mut Mentioned,\n    all: bool,\n) -> Option")
replace(output, "job.is_instance & jobs.plan.is_exposed(job.instance)", "job.is_instance & (all | jobs.plan.is_exposed(job.instance))")
key = '    apply::apply(&units, &[run], limits)'
replace(whole, key, """    let descriptors = [Unit::new(run.captured().to_vec(), Vec::new())];
    fs::write("origins.terms", terms::of_crates(&descriptors).as_bytes())
        .map_err(|e| format!("origins.terms: {e}"))?;
""" + key)
