#!/bin/bash
set -eu
(cd "$(dirname "$0")"; find . -type f ! -name SHA256SUMS -print0 | LC_ALL=C sort -z | xargs -0 sha256sum >SHA256SUMS)
