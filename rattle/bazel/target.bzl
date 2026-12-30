# SPDX-License-Identifier: Apache-2.0

"""The machine that a build is for.

A program's `target` holds for every crate below it, so each is compiled and proved for that machine. The
compiler that does so, and the logic, are the same for every target.
"""

X64_LINUX = "x86_64-linux"
A64_LINUX = "aarch64-linux"

# Also the suffix of a specs or proofs file that only one of them has, as in `Old.x86_64.antt`.
_ARCHITECTURES = {X64_LINUX: "x86_64", A64_LINUX: "aarch64"}

_TargetInfo = provider(doc = "The target of a build.", fields = ["name"])

def _target_impl(ctx):
    return _TargetInfo(name = ctx.build_setting_value or X64_LINUX)

target = rule(
    doc = "An empty value means x86-64 Linux.",
    implementation = _target_impl,
    build_setting = config.string(flag = True),
)

TARGET_ATTRIBUTES = {
    "_target": attr.label(default = "//bazel:target"),
}

_SETTING = str(Label("//bazel:target"))

def _for_program_impl(settings, attributes):
    # x86-64 is spelled one way only, or Bazel would do its work twice.
    name = attributes.target or settings[_SETTING]
    return {_SETTING: "" if name == X64_LINUX else name}

# A program without a `target` has that of the command line.
for_program = transition(implementation = _for_program_impl, inputs = [_SETTING], outputs = [_SETTING])

def _for_any_impl(_settings, _attributes):
    return {_SETTING: ""}

# For the compiler and the logic, which would otherwise be built and proved again for each target.
for_any = transition(implementation = _for_any_impl, inputs = [], outputs = [_SETTING])

def target_of(ctx):
    return ctx.attr._target[_TargetInfo].name if hasattr(ctx.attr, "_target") else X64_LINUX

def target_words(ctx):
    return [] if target_of(ctx) == X64_LINUX else ["--target", target_of(ctx)]

def _architecture_of(file):
    """The one that a file's name ends with, or None."""
    suffix = file.basename.removesuffix(".antt").rpartition(".")[2]
    return suffix if "." in file.basename.removesuffix(".antt") and suffix in _ARCHITECTURES.values() else None

def files_for(ctx, files):
    """The files without those that are for another target."""
    return [file for file in files if _architecture_of(file) in [None, _ARCHITECTURES[target_of(ctx)]]]

def without_architecture(path):
    """`Old.x86_64.antt` is the module `Old`."""
    for architecture in _ARCHITECTURES.values():
        path = path.removesuffix(".%s.antt" % architecture) + ".antt" if path.endswith(".%s.antt" % architecture) else path
    return path
