// SPDX-License-Identifier: Apache-2.0

//! What `cfg(target_arch)` says of the target that the program was built for.

fn main() {
    println!("{} {}", cfg!(target_arch = "aarch64"), cfg!(target_arch = "x86_64"));
}
