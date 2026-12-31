# SPDX-License-Identifier: Apache-2.0

"""A repository that holds what the environment says of the AArch64 tests.

With `--repo_env=RATTLE_AARCH64_TESTS=1`, each proved `program_test` without foreign code also builds for AArch64 Linux, as
with `aarch64_too`.
"""

def _aarch64_tests_impl(rctx):
    rctx.file("BUILD.bazel", "")
    rctx.file("setting.bzl", "ALL_AARCH64 = %s\n" % (rctx.getenv("RATTLE_AARCH64_TESTS") == "1"))

aarch64_tests = repository_rule(implementation = _aarch64_tests_impl)
