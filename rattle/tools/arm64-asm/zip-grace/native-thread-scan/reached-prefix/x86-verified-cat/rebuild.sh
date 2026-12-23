#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
work="${1:-/tmp/rattle-grace-bootstrap}"
export CARGO_HOME="$work/cargo" RUSTUP_HOME="$work/rustup"
export PATH="$work/bin:$CARGO_HOME/bin:/scratch/bin:$PATH"
cd "$work/source/rattle"
ulimit -s "$(ulimit -Hs)"
bazel --output_user_root="$work/bazel-output" build --jobs=3 --nofetch     --define=variant=lean-zip --define=checked=off --//bazel:rattle=//:bootstrapped     //tests/programs/cat:cat
build=bazel-bin/tests/programs/cat
cmp "$build/cat" "$build/cat.verdict"
sha256sum "$build/cat" "$build/cat.theorem" "$build/cat.verdict.cache/Program.oantt"
