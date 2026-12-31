#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
#
# Runs the probe in an emulated AArch64 machine with pages of 4 KiB. All the work is on this machine.
#
# Use: BUSYBOX=FILE sh emulate.sh KERNEL OUT
#
# KERNEL    an AArch64 Linux image with pages of 4 KiB, as `qemu -kernel` takes it
# OUT       a folder for `raw-a64.jsonl`, `guest.txt` and `console.log`
# BUSYBOX   a static busybox for AArch64
# A64_CC    the C compiler for AArch64 (default: aarch64-linux-gnu-gcc)
# QEMU      the emulator (default: qemu-system-aarch64)
# CPU       the emulated processor (default: max)
# USER_ID   the user of the probe (default: 10001, with no capabilities). 0 is root, with all of them.
#
# It also needs `python3` and `cpio`.
set -eu

kernel=$1
out=$2
: "${BUSYBOX:?}"
here=$(cd "$(dirname "$0")" && pwd)
cc=${A64_CC:-aarch64-linux-gnu-gcc}
build=$out/build
root=$build/root

rm -rf "$build"
mkdir -p "$root/bin" "$root/proc" "$root/dev" "$root/tmp"
python3 -B "$here/gen.py" "$build" > /dev/null
$cc -O1 -static -Wall -Wno-unused-function -I"$build" -o "$root/probe" "$here/probe.c"
$cc -O1 -static -Wall -o "$root/guest" "$here/guest.c"
cp "$BUSYBOX" "$root/bin/busybox"
chmod 755 "$root/bin/busybox"
echo "${USER_ID:-10001}" > "$root/user"

# The first process of the emulated machine. It sends its files as text on the serial line.
cat > "$root/init" <<'EOF'
#!/bin/busybox sh
/bin/busybox --install -s /bin
export PATH=/bin
dmesg -n 1
mount -t proc proc /proc
mount -t devtmpfs dev /dev
mkdir /dev/pts
mount -t devpts devpts /dev/pts
mount -t tmpfs -o mode=1777 tmp /tmp
ip link set lo up
user=$(cat /user)
{
  echo "kernel: $(uname -r) $(uname -m)"
  grep -m1 KernelPageSize /proc/self/smaps
  grep -m1 Features /proc/cpuinfo
  echo "processors: $(nproc)"
  echo "mmap_min_addr: $(cat /proc/sys/vm/mmap_min_addr)"
  echo "with address randomization:"
  /guest as $user /guest top
  echo "without it, by personality(ADDR_NO_RANDOMIZE):"
  /guest as $user /guest noaslr /guest top
  echo 0 > /proc/sys/kernel/randomize_va_space
  echo "without it, by randomize_va_space = 0:"
  /guest as $user /guest top
  echo 2 > /proc/sys/kernel/randomize_va_space
  echo "ordinary starts:"
  /guest as $user /guest starts 10000
  echo "all the address space taken but the last page:"
  /guest as $user /guest full
} > /tmp/guest.txt 2>&1
cd /tmp
/guest as $user /probe /tmp/raw-a64.jsonl
echo "probe: status $? as user $user" >> /tmp/guest.txt
for f in guest.txt raw-a64.jsonl; do
  echo "=== BEGIN $f"
  gzip -c /tmp/$f | base64
  echo "=== END $f"
done
poweroff -f
EOF
chmod 755 "$root/init"
(cd "$root" && find . | cpio -o -H newc -R 0:0 --quiet) | gzip > "$build/initramfs.gz"

# There is no network device, so only the loopback interface exists.
timeout 1800 ${QEMU:-qemu-system-aarch64} -M virt -cpu "${CPU:-max}" -smp 4 -m 4G -nographic -no-reboot \
  -nic none -kernel "$kernel" -initrd "$build/initramfs.gz" -append "console=ttyAMA0 panic=-1 quiet" \
  < /dev/null > "$out/console.log"

for f in guest.txt raw-a64.jsonl; do
  grep -q "^=== END $f" "$out/console.log" || { tail -30 "$out/console.log" >&2; exit 1; }
  sed -n "/^=== BEGIN $f/,/^=== END $f/p" "$out/console.log" | sed '1d;$d' | tr -d '\r' | base64 -d |
    gzip -d > "$out/$f"
done
cat "$out/guest.txt"
grep -q "^probe: status 0 " "$out/guest.txt"
