# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

"""The model of AArch64 in arm64-model, as the antt library AArch64."""

_MODEL = "../../../../../arm64-model/antt/AArch64"

_BUILD = """load("{rules}", "antt_library")

antt_library(name = "model", deps = ["{x86}"], folder = "{folder}", jobs = 8, project = "project.json")
"""

def _a64_model_impl(rctx):
    file = Label(":antt-project.json")
    project = json.decode(rctx.read(file))
    rctx.symlink(rctx.path(file).realpath.dirname.get_child(*_MODEL.split("/")), "src")

    # Under its usual name, antt would prefer it to the file that an editor reads.
    project.pop("src")
    rctx.file("project.json", json.encode(project), executable = False)
    rctx.file("BUILD.bazel", _BUILD.format(
        rules = Label("//bazel:antt.bzl"),
        x86 = Label("//compiler/backend/refinement/model/source:x86"),
        folder = file.package,
    ), executable = False)

a64_model = repository_rule(implementation = _a64_model_impl, local = True)
