#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# compile-exprc.sh COMPILER FOLDER, from the repository's rattle folder.
# It builds the standard library and the exprc example's CLI with COMPILER,
# as the bootstrap builds the compiler, so that two compilers' outputs can
# be compared file by file.
set -euo pipefail
source "$(dirname "$0")/crates.sh"
mkdir -p "$2"
compile "$1" "$2" examples/exprc/cli > /dev/null
link "$1" "$2" cli
