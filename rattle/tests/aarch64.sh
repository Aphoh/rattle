#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# aarch64.sh [BAZEL_OPTION..]: runs all program tests for AArch64, and compares the results with
# aarch64_failures.bzl. It fails if a test fails that the list does not have, or if one on the list
# passes. A machine of another processor needs `--test_env=RATTLE_EMULATOR=/path/to/qemu-aarch64-static`.
# BAZEL names the `bazel` command.

set -euo pipefail
cd "$(dirname "$0")/.."

read -ra bazel <<<"${BAZEL:-bazel}"
setting=--repo_env=RATTLE_AARCH64_TESTS=1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"${bazel[@]}" query $setting 'filter("[.]aarch64(_o3)?_test$", tests(//tests/... + //library/... + //examples/...))' | sort >"$work/all"
"${bazel[@]}" query $setting 'attr(tags, "\bdoes_not_build\b", //tests/... + //library/... + //examples/...)' | sort >"$work/listed"
comm -12 "$work/all" "$work/listed" >"$work/unbuilt"
comm -23 "$work/all" "$work/listed" >"$work/built"

failed=0
for name in $(grep -o '"//[^"]*"' tests/aarch64_failures.bzl | tr -d '"'); do
  grep -qxF -e "${name}_test" -e "$name.aarch64_test" "$work/all" ||
    { echo "error: the list has $name, which has no program test for AArch64"; failed=1; }
done

"${bazel[@]}" test $setting --keep_going --build_tests_only "$@" --target_pattern_file="$work/built" || failed=1

# Each of the others has to fail to build. A test summary names only a few of them.
if [ -s "$work/unbuilt" ]; then
  "${bazel[@]}" build $setting --keep_going --show_result=1000000 "$@" --target_pattern_file="$work/unbuilt" 2>&1 |
    tee "$work/log" || :
  while read -r name; do
    grep -qxF "Target $name failed to build" "$work/log" ||
      { echo "error: the list says that $name does not build, but it did"; failed=1; }
  done <"$work/unbuilt"
fi

[ $failed = 0 ] && echo "all results are as tests/aarch64_failures.bzl says"
exit $failed
