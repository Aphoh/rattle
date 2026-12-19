# SPDX-License-Identifier: Apache-2.0
# Sourced from the rattle folder: bootstrap/steps.sh, with logic libraries,
# which have no root, left out of `crates` and `dependencies`.
source bootstrap/steps.sh
eval "all_$(declare -f dependencies)"
dependencies() {
    local dep
    for dep in $(all_dependencies "$1"); do
        [[ -z $(root "$dep") ]] || echo "$dep"
    done
}
eval "all_$(declare -f crates)"
crates() {
    local crate
    for crate in $(all_crates "$1"); do
        [[ -z $(root "$crate") ]] || echo "$crate"
    done
}
