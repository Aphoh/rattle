# Conformance test of the Linux model on AArch64

The AArch64 theorem uses the x86-64 kernel model, which follows Linux 6.18. The theorem and the judge give that model the end of user space of AArch64, 2^48 (`Boot.taskPages` = 2^36, see `a64_boot` in [`Platform.antt`](../specs/Platform.antt)). This test compares that model with a real Linux kernel, call by call. It runs on AArch64 and, as a control, on x86-64.

The test is not a proof. It shows disagreements in the cases that it runs, and only in those.

## Parts

| File | Task |
|---|---|
| `gen.py` | Reads the list of calls from the sources of the model and the runtime, and writes `gen.h`. |
| `probe.c`, `cases.h`, `cases_events.h`, `cases_system.h` | Make the calls on a real kernel, and record the results and the changed bytes. |
| `Judge.lean` | Gives each observed call to the Lean twin of the model. |
| `compare.py` | Changes each AArch64 call into the form that the model reads, and writes the report. |
| `run.sh` | Runs all the steps. |
| `emulate.sh` | Runs the probe on a given kernel in an emulated AArch64 machine. |
| `guest.c` | Records facts about [the last page](#the-last-page-and-the-top-of-the-stack) in that machine. |

The probe makes each call two times, with two different fill bytes in the buffers. Thus a byte that the kernel wrote is different from a byte that it did not write. The AArch64 runtime arranges some calls in a different way, and the probe does the same.

The probe works only in `/tmp`. It does not call `sync`, `syncfs`, `clock_settime`, `settimeofday`, `sethostname` or `setdomainname`.

## How to run it on an AArch64 machine

You need two machines:

- an AArch64 Linux machine with `gcc`
- an x86-64 Linux machine with `gcc`, `python3`, `lake` and a copy of this repository

1. Set `ARM` to a command that starts `bash` on the AArch64 machine.
2. Set `X86` to the same command for the x86-64 machine.
3. Set `TREE` to the folder of the repository on the x86-64 machine.
4. Run `sh run.sh`.
5. Read the report file. The script prints its path.

```sh
ARM='ssh ARM_HOST bash' X86='ssh X86_HOST bash' TREE=/path/to/rattle sh run.sh
```

The script runs the probe with a stack limit of 8 MiB, because the judge gives the model that limit.

## How to run it on an emulated machine

This way needs no AArch64 machine and no root access on the x86-64 machine. The x86-64 machine needs these items:

- `gcc`, `python3`, `lake` and a copy of this repository
- `qemu-system-aarch64`, `aarch64-linux-gnu-gcc` with a static C library, and `cpio`
- a static AArch64 `busybox`
- an AArch64 Linux kernel with pages of 4 KiB

On Debian, the packages are `qemu-system-arm`, `gcc-aarch64-linux-gnu`, `libc6-dev-arm64-cross` and `cpio`. The `busybox` is in the package `busybox-static` for `arm64`. `dpkg-deb -x` unpacks a package into a folder, with no root access.

QEMU 7.2 does not start the kernel below. We used QEMU 10.0.2, which Debian 12 has in `bookworm-backports`.

The kernel of the results is in the netboot archive of Alpine Linux 3.23.8. Alpine signs the archive with the key `0482 D840 22F5 2DF1 C4E7 CD43 293A CD09 07D9 495A`.

1. On the x86-64 machine, download the archive and its signature into an empty folder.
2. Check the checksum and the signature.
3. Unpack the kernel.

```sh
url=https://dl-cdn.alpinelinux.org/alpine/v3.23/releases/aarch64/alpine-netboot-3.23.8-aarch64.tar.gz
curl -fO $url -fO $url.asc
echo '141cdd55e38ec2e7702577d43c46dab2b9078554433d77595062e590fd4d75ce  alpine-netboot-3.23.8-aarch64.tar.gz' | sha256sum -c
curl -f https://alpinelinux.org/keys/ncopa.asc | gpg --import
gpg --verify alpine-netboot-3.23.8-aarch64.tar.gz.asc
tar -xzf alpine-netboot-3.23.8-aarch64.tar.gz boot/vmlinuz-lts boot/config-6.18.60-0-lts
```

4. Set `KERNEL` and `BUSYBOX` to the paths of those files on the x86-64 machine.
5. Set `X86` and `TREE` as above.
6. Run `sh run.sh`. To use one machine for all steps, set `X86=bash`.

```sh
KERNEL=/path/to/boot/vmlinuz-lts BUSYBOX=/path/to/bin/busybox \
  X86='ssh X86_HOST bash' TREE=/path/to/rattle sh run.sh
```

The script also writes `guest.txt` beside the report, with facts about the emulated machine. The comment at the start of `emulate.sh` gives the other variables. For example, `USER_ID=0` runs the probe as root, and `CPU` sets the emulated processor.

## How to read the report

| Status | Meaning |
|---|---|
| agrees | The model permits what the kernel did. |
| forbids | The model does not permit what the kernel did. The theorem assumes something false. |
| imprecise | The model permits it, but promises bytes that no run wrote. |
| no claim | The model does not say what this call does. |
| not tested | The kernel refused the call with `EPERM` or `ENOSYS`, because of the sandbox or its build. |

A status of "agrees" does not show that the model is precise. The model permits many results for many calls.

## The machines of the results

| | Grace | Emulated | x86-64 control |
|---|---|---|---|
| Linux | 6.12.114+ | 6.18.60 (`linux-lts` of Alpine) | 6.12.114+ |
| Page size | 64 KiB | 4 KiB | 4 KiB |
| Address bits of user space | 48 | 48 | 47 |
| Processor | Grace | QEMU, `-cpu max` | x86-64 |
| User | no capabilities | user 10001, no capabilities | no capabilities |
| seccomp filter | yes | no | yes |

The Grace machine and the x86-64 machine ran the probe in a container.

The configuration of the emulated kernel is in `boot/config-6.18.60-0-lts`. It has these values:

- `CONFIG_ARM64_4K_PAGES=y` and `CONFIG_ARM64_VA_BITS=48`
- `CONFIG_TRANSPARENT_HUGEPAGE_ALWAYS=y`
- `CONFIG_SECURITY_LANDLOCK=y` and `CONFIG_SECURITY_DMESG_RESTRICT=y`
- no `CONFIG_FHANDLE`

The emulator was QEMU 10.0.2, with `-M virt`, 4 processors and 4 GiB of memory. The probe came from GCC 12.2, and the shell of the machine was BusyBox 1.35.

The emulated machine is not the same as a real one:

- The processor is emulated. The test says nothing about the memory order.
- `-cpu max` has the MOPS instructions, which Linux then uses to copy to a process. A run with `CPU=neoverse-n2`, which does not have them, gave the same status for each call.
- All files are in memory (`tmpfs`). Thus file system calls act as `tmpfs` does. For example, `fcntl` with `F_GET_SEALS` succeeds on a file.
- There is no network device. Only the loopback interface exists.
- There is no seccomp filter, so the calls that the filter refused on the other machines were made.
- The standard input and output of each case are `/dev/null`. The calls on a terminal use `/dev/ptmx`.

`linux-lts` 6.18.71 of Alpine 3.23 gave the same status for each call as 6.18.60. The model was read from 6.18.63 to 6.18.66.

## Results

| Calls, each made two times | Grace | Emulated | Emulated, as root | x86-64 |
|---|---|---|---|---|
| made | 1183 | 1183 | 1183 | 1158 |
| agrees | 1130 | 1153 | 1156 | 1123 |
| forbids | 5 | 1 | 1 | 3 |
| imprecise | 17 | 17 | 17 | 1 |
| no claim | 4 | 6 | 6 | 4 |
| not tested | 27 | 6 | 3 | 27 |

| AArch64 entries | Programs, Grace | Programs, emulated | Runtime, Grace | Runtime, emulated |
|---|---|---|---|---|
| all | 292 | 292 | 13 | 13 |
| agrees | 255 | 266 | 8 | 11 |
| forbids | 1 (`fstat`) | 1 (`fstat`) | 3 (`mmap`, `munmap`, `madvise`) | 0 |
| imprecise | 7 | 7 | 0 | 0 |
| no claim | 4 | 6 | 0 | 0 |
| not tested | 18 | 5 | 0 | 0 |
| not called, by rule | 6 | 6 | 0 | 0 |
| ends the process (status examined) | 1 | 1 | 2 | 2 |

An entry has the worst status of its calls. "Programs" is the table of the calls that programs can make. "Runtime" is the calls of the runtime.

## The model forbids what Linux does

Paths of the model start at `x86-model/x86-user/antt/X86User/`.

### Bad buffers

All machines show this disagreement:

| Call | Model | Linux |
|---|---|---|
| `fstat`, `semctl` with a buffer that goes past the end of a mapping | `EFAULT` writes nothing (`Linux/Mm/Pages.antt:292`) | `EFAULT` after a part of the bytes |

The model examines only the first byte to decide if a buffer must fault. Linux copies the result with `copy_to_user` (`fs/stat.c:506` in 6.18.60), which writes the bytes before the bad address. A program with a buffer of the correct size does not get there. `semctl` shows it only on x86-64, because the buffer of the test fits the AArch64 structure.

With pages of 4 KiB, this is the only "forbids" on AArch64.

### Pages of 64 KiB

The theorem does not include these pages. Only the Grace machine has them. On the emulated machine, the model permits what Linux does in these calls.

| Call | Model | Linux on the Grace machine |
|---|---|---|
| `munmap` of 4 KiB inside a 64 KiB page | 0 | `EINVAL` |
| `mmap` with `MAP_FIXED` at a multiple of 4 KiB only | Success | `EINVAL` |
| `madvise` at a multiple of 4 KiB only | 0 (`Linux/Mm/Madvise.antt:280`) | `EINVAL` |
| `madvise` with `MADV_DONTNEED` and a length of 4 KiB | Zeroes 4 KiB (`Linux/Mm/Madvise.antt:295`) | Zeroes 64 KiB |

A `munmap` of 4 KiB also removes the rest of its 64 KiB page. A `write` from the next 4 KiB then returned `EFAULT`. The report does not show this as "forbids", because the model permits that error.

## The model permits more than Linux does

Both AArch64 machines show these rows:

| Call | Model | Linux on AArch64 |
|---|---|---|
| `stat`, `lstat`, `fstat`, `newfstatat` | 144 bytes (`Linux/External/Rows.antt:415`) | 128 bytes |
| `semctl` with `IPC_STAT` | 104 bytes (`Linux/External/Rows.antt:997`) | 88 bytes |
| `a64_epoll_pwait`, `a64_epoll_pwait2` | 16 bytes for each event (`Linux/External/Rows.antt:528`) | 12 bytes, then 4 that stay |
| `getdents64` (also x86-64) | All bytes of each record (`Linux/External/Rows.antt:176`) | The padding stays |

The causes are in the source of 6.18.60:

- AArch64 uses the generic `struct stat` and `struct semid64_ds` (`include/uapi/asm-generic/`).
- `epoll_put_uevent` writes the two fields of an event, and not the padding (`include/linux/eventpoll.h:85`).
- `filldir64` writes the fields and the name of a record, and not the padding (`fs/readdir.c:378-382`).

The layout of `struct stat` is also different:

| Field | x86-64 offset (size) | AArch64 offset (size) |
|---|---|---|
| `st_mode` | 24 (4) | 16 (4) |
| `st_nlink` | 16 (8) | 20 (4) |
| `st_uid` | 28 (4) | 24 (4) |
| `st_gid` | 32 (4) | 28 (4) |
| `st_rdev` | 40 (8) | 32 (8) |
| `st_blksize` | 56 (8) | 56 (4) |

The model gives no meaning to these bytes. The standard library has the offsets of each processor, and uses them only if Linux refuses `statx`.

## Differences that a program can see

The model permits both results. The runtime does not correct these.

- `dup2` from a number to the same number returns `EINVAL` on AArch64. x86-64 returns the number, or `EBADF` if the descriptor is closed.
- `fcntl` with `F_GETFL` returns the AArch64 bits of `O_DIRECT`, `O_DIRECTORY`, `O_NOFOLLOW` and `O_LARGEFILE`. The runtime changes the bits only for `open`, `openat`, `pipe2` and `mq_open`.

## Calls with no claim

The model has no behavior for these calls, which return `EINVAL`:

- `close_range` with the flag `0x100`
- `memfd_create` with unknown flags
- `pidfd_open` with the flag 1
- `capset` with an unknown version
- `getxattrat` with an argument size of 8 (emulated machine only)
- `landlock_add_rule` with the rule type 9 (emulated machine only)

## The last page and the top of the stack

The theorems include the page from 2^48 - 4096 to 2^48 ([the last page](../../README.md#the-last-page)). `guest.c` recorded these facts on the emulated machine, with 6.18.60 and 6.18.71:

- User space ends at 2^48. `mmap` at 2^48 returns `ENOMEM`.
- Linux gives the last page to a process. `mmap` with `MAP_FIXED_NOREPLACE` gets it, and a write to it succeeds. x86-64 Linux ends user space one page lower (`arch/x86/include/asm/page_64.h:93`). AArch64 does not (`arch/arm64/include/asm/processor.h:56`).
- `mmap` with a hint at the last page also gets it, if the stack does not use it. The runtime gives no hint (`call_mmap` in [`pages.rt`](../../../runtime/src/pages.rt)).
- Without address randomization, the stack ends at 2^48. Both `ADDR_NO_RANDOMIZE` and `kernel.randomize_va_space = 0` cause this. A hint then gets another address, and `MAP_FIXED_NOREPLACE` returns `EEXIST`.
- In 10,000 ordinary starts, the stack never ended at 2^48. In one run, it ended 18 to 262,132 pages below.
- If all the address space below the last page is in use, `mmap` with no hint returns the last page.

The source of 6.18.60 gives these values:

- The stack ends a random number of pages below 2^48, from 0 to 262,143 (`arch/arm64/include/asm/elf.h:195`). Thus 1 in 262,144 ordinary starts has its stack in the last page.
- `mm/util.c:341` subtracts that number, and `fs/binfmt_elf.c:1028` uses the result.
- The vDSO gets an address from the usual search (`arch/arm64/kernel/vdso.c:116`). That search starts at least 128 MiB below 2^48 (`mm/util.c:431-461`).
- The second search of `mmap`, which can return the last page, is at `mm/mmap.c:778-784`.

## Not covered

- No real AArch64 machine with pages of 4 KiB was tested.
- The Grace sandbox or kernel build refused 18 entries: `chroot`, the `keyctl`, `syslog`, `quotactl` and Landlock entries, `kcmp_file`, the `*xattrat` calls, `file_getattr` and `file_setattr`. The emulated machine made all of them except `quotactl_fd_get_user`.
- `quotactl_fd_get_user` returns `ENOSYS` on `tmpfs` with no quotas.
- The emulated kernel has no `name_to_handle_at`. The Grace machine made that call.
- Six calls that can change the whole machine were not made.
- No kernel that gives 39, 42 or 52 bits of address was tested.
- The test does not use `OpenFiles`, because the loose launch of the theorem does not use it.
- Signals from other processes, calls that block for a long time, and calls that need threads are not tested.
- The test compares one result for each case. It does not show that the model permits each result that Linux can give.
- The values of some bytes (times, process numbers, sizes of machines) are not compared with the model, because the model permits all values.
- The x86-64 control has no `a64_*` calls, and it did not run Linux 6.18.
