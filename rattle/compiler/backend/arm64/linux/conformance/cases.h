// SPDX-License-Identifier: Apache-2.0

// The cases of `probe.c`, by the calls that they test. `gen.h` names the calls. Those on files are
// here, and the others are in `cases_events.h` and `cases_system.h`.

/* ---- Reading and writing ---- */

static void c_read(void) {
  long fd = make_file("f", "hello, world");
  U b = buf(100);
  CALL(read, fd, b, 100);
  CALL(read, fd, b, 100);
  CALL(lseek, fd, 0, SEEK_SET);
  CALL(read, fd, buf(64), 5);
  CALL(read, fd, buf(64), 0);
  CALL(read, fd, 0, 0);
  CALL(read, fd, BAD, 5);
  CALL(read, fd, READ_ONLY, 5);
  CALL(read, fd, 0xffff800000000000UL, 5);
  CALL(read, 99, buf(8), 8);
  CALL(read, (U)-1, buf(8), 8);
  CALL(read, fd | (1UL << 32), buf(8), 2);
  long d = sys_open(".", X_O_DIRECTORY, 0);
  CALL(read, d, buf(8), 8);
}

static void c_write(void) {
  long fd = make_file("f", 0);
  CALL(write, fd, str("abc"), 3);
  CALL(write, fd, str("abc"), 0);
  CALL(write, fd, BAD, 3);
  CALL(write, fd, 0, 0);
  CALL(write, 99, str("abc"), 3);
  long r = sys_open("f", O_RDONLY, 0);
  CALL(write, r, str("abc"), 3);
  CALL(write, fd, zeros(8192), 8192);
}

static void c_pipe_io(void) {
  long in, out;
  make_pipe(&in, &out);
  CALL(write, out, str("abcdef"), 6);
  CALL(read, in, buf(64), 4);
  CALL(read, in, buf(64), 64);
  CALL(lseek, in, 0, SEEK_CUR);
  CALL(pread64, in, buf(8), 4, 0);
  CALL(close, out);
  CALL(read, in, buf(8), 8);
  make_pipe(&in, &out);
  CALL(rt_rt_sigaction, SIGPIPE, put((U[4]){1, 0, 0, 0}, 32), 0, 8);
  CALL(close, in);
  CALL(write, out, str("x"), 1);
}

static void c_positions(void) {
  long fd = make_file("f", "0123456789");
  CALL(pread64, fd, buf(32), 4, 2);
  CALL(pread64, fd, buf(32), 32, 8);
  CALL(pread64, fd, buf(32), 4, 100);
  CALL(pread64, fd, buf(32), 4, (U)-1);
  CALL(pread64, fd, BAD, 4, 0);
  CALL(pread64, 99, buf(8), 4, 0);
  CALL(pwrite64, fd, str("XY"), 2, 3);
  CALL(pwrite64, fd, str("XY"), 2, (U)-5);
  CALL(pwrite64, 99, str("XY"), 2, 0);
  CALL(lseek, fd, 3, SEEK_SET);
  CALL(lseek, fd, 3, SEEK_CUR);
  CALL(lseek, fd, (U)-1, SEEK_END);
  CALL(lseek, fd, (U)-100, SEEK_SET);
  CALL(lseek, fd, 0, SEEK_DATA);
  CALL(lseek, fd, 0, SEEK_HOLE);
  CALL(lseek, fd, 0, 99);
  CALL(lseek, 99, 0, SEEK_SET);
}

static void c_vectors(void) {
  long fd = make_file("f", "0123456789");
  U a = buf(32), b = buf(32);
  CALL(readv, fd, iov2(a, 3, b, 4), 2);
  CALL(readv, fd, iov2(a, 16, b, 16), 2);
  CALL(readv, fd, iov2(a, 0, b, 0), 2);
  CALL(readv, fd, iov2(a, 4, b, 4), 0);
  CALL(readv, fd, iov2(a, 4, b, 4), (U)-1);
  CALL(readv, fd, iov2(a, 4, b, 4), 1025);
  CALL(readv, fd, BAD, 2);
  CALL(readv, fd, iov2(BAD, 4, b, 4), 2);
  CALL(writev, fd, iov2(str("ab"), 2, str("cd"), 2), 2);
  CALL(writev, fd, iov2(a, 2, b, 2), 1025);
  CALL(writev, 99, iov2(a, 2, b, 2), 2);
  CALL(preadv, fd, iov2(a, 3, b, 4), 2, 1, 0);
  CALL(preadv, fd, iov2(a, 3, b, 4), 2, (U)-1, (U)-1);
  CALL(pwritev, fd, iov2(str("ab"), 2, str("cd"), 2), 2, 1, 0);
  CALL(preadv2, fd, iov2(a, 3, b, 4), 2, 1, 0, 0);
  CALL(preadv2, fd, iov2(a, 3, b, 4), 2, (U)-1, 0, 0);
  CALL(preadv2, fd, iov2(a, 3, b, 4), 2, 0, 0, 0x8000);
  CALL(pwritev2, fd, iov2(str("ab"), 2, str("cd"), 2), 2, 0, 0, 0);
  CALL(pwritev2, fd, iov2(str("ab"), 2, str("cd"), 2), 2, 0, 0, 0x8000);
}

static void c_transfer(void) {
  long a = make_file("a", "0123456789"), b = make_file("b", 0);
  long in, out, in2, out2;
  U off = word64(2);
  CALL(sendfile, b, a, off, 4);
  CALL(sendfile, b, a, 0, 100);
  CALL(sendfile, b, a, BAD, 4);
  CALL(sendfile, b, 99, 0, 4);
  CALL(copy_file_range, a, word64(0), b, word64(0), 5, 0);
  CALL(copy_file_range, a, 0, b, 0, 100, 0);
  CALL(copy_file_range, a, 0, b, 0, 4, 1);
  make_pipe(&in, &out);
  make_pipe(&in2, &out2);
  CALL(splice, a, word64(1), out, 0, 4, 0);
  CALL(splice, a, 0, b, 0, 4, 0);
  CALL(splice, in, 0, out2, 0, 0, 0);
  CALL(tee, in, out2, 2, 0);
  CALL(tee, in, out2, 100, SPLICE_F_NONBLOCK);
  CALL(tee, a, out2, 2, 0);
  CALL(splice, in, 0, b, word64(0), 100, 0);
}

static void c_descriptors(void) {
  long fd = make_file("f", "x");
  CALL(dup, fd);
  CALL(dup, 99);
  CALL(dup2, fd, 20);
  CALL(dup2, fd, fd);
  CALL(dup2, 99, 99);
  CALL(dup2, 99, 21);
  CALL(dup2, fd, (U)-1);
  CALL(dup3, fd, 22, 0);
  CALL(dup3, fd, 23, O_CLOEXEC);
  CALL(dup3, fd, fd, 0);
  CALL(dup3, fd, 24, 1);
  CALL(close, 22);
  CALL(close, 22);
  CALL(close, (U)-1);
  CALL(close_range_cloexec, 20, 30, 4);
  CALL(close_range_cloexec, 30, 20, 4);
  CALL(close_range_cloexec, 20, 30, 0x100);
}

static void c_sync(void) {
  long fd = make_file("f", "0123456789"), in, out;
  make_pipe(&in, &out);
  CALL(fsync, fd);
  CALL(fsync, in);
  CALL(fsync, 99);
  CALL(fdatasync, fd);
  CALL(sync_file_range, fd, 0, 0, 2);
  CALL(sync_file_range, fd, 0, 0, 0x100);
  CALL(fadvise64, fd, 0, 0, 2);
  CALL(fadvise64, fd, 0, 0, 99);
  CALL(fadvise64, in, 0, 0, 0);
  CALL(readahead, fd, 0, 4096);
  CALL(readahead, in, 0, 4096);
  CALL(ftruncate, fd, 4);
  CALL(ftruncate, fd, (U)-1);
  CALL(truncate, str("f"), 20);
  CALL(truncate, str("none"), 20);
  CALL(truncate, str("."), 20);
  CALL(fallocate, fd, 0, 0, 100);
  CALL(fallocate, fd, 0, (U)-1, 100);
  CALL(fallocate, fd, 0x1000, 0, 100);
  CALL(flock, fd, 2);
  CALL(flock, fd, 8);
  CALL(flock, fd, 0);
  CALL(flock, 99, 2);
}

/* ---- What files are ---- */

static void c_stat(void) {
  make_file("f", "0123456789");
  CALL(symlink, str("f"), str("l"));
  CALL(stat, str("f"), buf(256));
  CALL(stat, str("l"), buf(256));
  CALL(stat, str("none"), buf(256));
  CALL(stat, str("f/x"), buf(256));
  CALL(stat, str("f"), BAD);
  CALL(stat, BAD, buf(256));
  CALL(stat, str(""), buf(256));
  CALL(lstat, str("l"), buf(256));
  CALL(lstat, str("none"), buf(256));
  long fd = sys_open("f", O_RDONLY, 0), in, out;
  make_pipe(&in, &out);
  CALL(fstat, fd, buf(256));
  CALL(fstat, in, buf(256));
  CALL(fstat, 99, buf(256));
  CALL(fstat, fd, BAD);
  CALL(newfstatat, AT, str("f"), buf(256), 0);
  CALL(newfstatat, fd, str(""), buf(256), 0x1000);
  CALL(newfstatat, fd, 0, buf(256), 0x1000);
  CALL(newfstatat, AT, str("l"), buf(256), 0x100);
  CALL(newfstatat, AT, str("f"), buf(256), 0x40000000);
  // A buffer that ends after the 128 bytes of AArch64. The model has 144.
  CALL(fstat, fd, ARENA + ARENA_SIZE - 128);
  CALL(fstat, fd, ARENA + ARENA_SIZE - 64);
}

static void c_statx(void) {
  make_file("f", "0123456789");
  CALL(statx, AT, str("f"), 0, 0x7ff, buf(512));
  CALL(statx, AT, str("f"), 0, 0, buf(512));
  CALL(statx, AT, str("none"), 0, 0x7ff, buf(512));
  CALL(statx, AT, str("f"), 0x40000000, 0x7ff, buf(512));
  CALL(statx, AT, str("f"), 0, 0x80000000, buf(512));
  CALL(statx, AT, str("f"), 0, 0x7ff, BAD);
  CALL(statfs, str("."), buf(256));
  CALL(statfs, str("/proc"), buf(256));
  CALL(statfs, str("none"), buf(256));
  CALL(statfs, str("."), BAD);
  long fd = sys_open("f", O_RDONLY, 0);
  CALL(fstatfs, fd, buf(256));
  CALL(fstatfs, 99, buf(256));
  CALL(cachestat, fd, put((U[2]){0, 0}, 16), buf(128), 0);
  CALL(cachestat, fd, put((U[2]){0, 0}, 16), buf(128), 1);
  U handle = buf(160), id = buf(16);
  *(uint32_t *)handle = 128;
  CALL(name_to_handle_at, AT, str("f"), handle, id, 0);
  U small = buf(160);
  *(uint32_t *)small = 0;
  CALL(name_to_handle_at, AT, str("f"), small, id, 0);
  CALL(file_getattr, AT, str("f"), buf(64), 24, 0);
  CALL(file_getattr, AT, str("f"), buf(64), 8, 0);
  CALL(file_setattr, AT, str("f"), zeros(24), 24, 0);
}

static void c_access(void) {
  make_file("f", "x");
  CALL(chmod, str("f"), 0444);
  CALL(access, str("f"), 4);
  CALL(access, str("f"), 1);
  CALL(access, str("none"), 0);
  CALL(access, str("f"), 8);
  CALL(faccessat, AT, str("f"), 4);
  CALL(faccessat, 99, str("f"), 4);
  CALL(faccessat2, AT, str("f"), 4, 0);
  CALL(faccessat2, AT, str("f"), 4, 0x200);
  CALL(faccessat2, AT, str("f"), 4, 0x40000000);
}

static void c_links(void) {
  CALL(symlink, str("target/of/link"), str("l"));
  CALL(readlink, str("l"), buf(64), 64);
  CALL(readlink, str("l"), buf(64), 5);
  CALL(readlink, str("l"), buf(64), 0);
  CALL(readlink, str("."), buf(64), 64);
  CALL(readlink, str("none"), buf(64), 64);
  CALL(readlink, str("l"), BAD, 64);
  CALL(readlinkat, AT, str("l"), buf(64), 64);
  CALL(readlinkat, AT, str("l"), buf(64), 3);
}

static void c_cwd(void) {
  U b = buf(512);
  CALL(getcwd, b, 512);
  CALL(getcwd, b, 2);
  CALL(getcwd, b, 0);
  CALL(getcwd, BAD, 512);
  CALL(mkdir, str("d"), 0755);
  CALL(chdir, str("d"));
  CALL(chdir, str("none"));
  long fd = make_file("../f", "x"), d = sys_open("..", X_O_DIRECTORY, 0);
  CALL(fchdir, d);
  CALL(fchdir, fd);
  CALL(fchdir, 99);
  CALL(chroot, str("."));
  CALL(umask, 027);
  CALL(umask, 01022);
}

/* ---- Folders ---- */

static void c_getdents(void) {
  make_file("one", "x");
  make_file("a_rather_longer_name_for_an_entry", "x");
  long d = sys_open(".", X_O_DIRECTORY, 0);
  CALL(getdents64, d, buf(1024), 1024);
  CALL(getdents64, d, buf(1024), 1024);
  CALL(lseek, d, 0, SEEK_SET);
  CALL(getdents64, d, buf(1024), 8);
  CALL(getdents64, d, buf(1024), 48);
  CALL(getdents64, 99, buf(64), 64);
  long f = sys_open("one", O_RDONLY, 0);
  CALL(getdents64, f, buf(64), 64);
  CALL(getdents64, d, BAD, 64);
}

static void c_names(void) {
  make_file("a", "x");
  CALL(rename, str("a"), str("b"));
  CALL(rename, str("a"), str("b"));
  CALL(renameat, AT, str("b"), AT, str("a"));
  CALL(renameat2, AT, str("a"), AT, str("b"), 1);
  make_file("a", "x");
  CALL(renameat2, AT, str("a"), AT, str("b"), 1);
  CALL(renameat2, AT, str("a"), AT, str("b"), 2);
  CALL(renameat2, AT, str("a"), AT, str("b"), 8);
  CALL(link, str("a"), str("h"));
  CALL(link, str("a"), str("h"));
  CALL(linkat, AT, str("a"), AT, str("h2"), 0);
  CALL(linkat, AT, str("a"), AT, str("h3"), 0x8000);
  CALL(unlink, str("h"));
  CALL(unlink, str("h"));
  CALL(unlinkat, AT, str("h2"), 0);
  CALL(unlinkat, AT, str("a"), 0x200);
  CALL(unlinkat, AT, str("a"), 1);
  CALL(mkdir, str("d"), 0755);
  CALL(mkdir, str("d"), 0755);
  CALL(mkdirat, AT, str("e"), 0755);
  CALL(rmdir, str("d"));
  CALL(rmdir, str("d"));
  CALL(rmdir, str("a"));
  CALL(unlink, str("e"));
  CALL(symlink, str("a"), str("s"));
  CALL(symlink, str("a"), str("s"));
  CALL(symlinkat, str("a"), AT, str("s2"));
  CALL(symlinkat, str(""), AT, str("s3"));
  CALL(mknod, str("fifo"), 0010644, 0);
  CALL(mknod, str("fifo"), 0010644, 0);
  CALL(mknodat, AT, str("fifo2"), 0010644, 0);
  NATURAL;
  CALL(mknodat, AT, str("chr"), 0020644, 0x0103);
}

static void c_modes(void) {
  long fd = make_file("f", "x");
  U uid = (U)getuid(), gid = (U)getgid();
  CALL(chmod, str("f"), 0600);
  CALL(chmod, str("none"), 0600);
  CALL(fchmod, fd, 0640);
  CALL(fchmod, 99, 0640);
  CALL(fchmodat, AT, str("f"), 0644);
  CALL(fchmodat2, AT, str("f"), 0644, 0);
  CALL(fchmodat2, AT, str("f"), 0644, 0x40000000);
  CALL(chown, str("f"), uid, gid);
  CALL(chown, str("f"), (U)-1, (U)-1);
  CALL(fchown, fd, uid, gid);
  CALL(lchown, str("f"), uid, gid);
  CALL(fchownat, AT, str("f"), uid, gid, 0);
  CALL(fchownat, AT, str("f"), uid, gid, 0x40000000);
  NATURAL;
  CALL(chown, str("f"), 0, 0);
  struct timespec t[2] = {{1000, 0}, {2000, 0}};
  CALL(utimensat, AT, str("f"), put(t, sizeof t), 0);
  CALL(utimensat, fd, 0, 0, 0);
  CALL(utimensat, AT, str("none"), 0, 0);
  t[0].tv_nsec = 2000000000;
  CALL(utimensat, AT, str("f"), put(t, sizeof t), 0);
  CALL(utimensat, AT, str("f"), BAD, 0);
}

/* ---- Extended attributes ---- */

static void c_xattr(void) {
  long fd = make_file("f", "x");
  CALL(setxattr, str("f"), str("user.a"), str("value"), 5, 0);
  CALL(setxattr, str("f"), str("user.a"), str("value"), 5, 1);
  CALL(setxattr, str("f"), str("user.b"), str("v"), 1, 2);
  CALL(setxattr, str("f"), str("bad.a"), str("v"), 1, 0);
  CALL(lsetxattr, str("f"), str("user.c"), str("v"), 1, 0);
  CALL(fsetxattr, fd, str("user.d"), str("v"), 1, 0);
  CALL(getxattr, str("f"), str("user.a"), buf(64), 64);
  CALL(getxattr, str("f"), str("user.a"), buf(64), 0);
  CALL(getxattr, str("f"), str("user.a"), buf(64), 2);
  CALL(getxattr, str("f"), str("user.none"), buf(64), 64);
  CALL(getxattr, str("f"), str("user.a"), BAD, 64);
  CALL(lgetxattr, str("f"), str("user.a"), buf(64), 64);
  CALL(fgetxattr, fd, str("user.a"), buf(64), 64);
  CALL(fgetxattr, 99, str("user.a"), buf(64), 64);
  CALL(listxattr, str("f"), buf(256), 256);
  CALL(listxattr, str("f"), buf(256), 0);
  CALL(listxattr, str("f"), buf(256), 2);
  CALL(llistxattr, str("f"), buf(256), 256);
  CALL(flistxattr, fd, buf(256), 256);
  U args = buf(16);
  *(uint64_t *)args = str("value2");
  *(uint32_t *)(args + 8) = 6;
  *(uint32_t *)(args + 12) = 0;
  CALL(setxattrat, AT, str("f"), 0, str("user.e"), args, 16);
  U out = buf(16);
  *(uint64_t *)out = buf(64);
  *(uint32_t *)(out + 8) = 64;
  *(uint32_t *)(out + 12) = 0;
  CALL(getxattrat, AT, str("f"), 0, str("user.e"), out, 16);
  CALL(getxattrat, AT, str("f"), 0, str("user.e"), out, 8);
  CALL(listxattrat, AT, str("f"), 0, buf(256), 256);
  CALL(removexattrat, AT, str("f"), 0, str("user.e"));
  CALL(removexattr, str("f"), str("user.a"));
  CALL(removexattr, str("f"), str("user.a"));
  CALL(lremovexattr, str("f"), str("user.c"));
  CALL(fremovexattr, fd, str("user.d"));
}

/* ---- Opening ---- */

static void c_open(void) {
  make_file("f", "0123");
  CALL(mkdir, str("d"), 0755);
  CALL(symlink, str("f"), str("l"));
  CALL(open, str("f"), O_RDONLY, 0);
  CALL(open, str("none"), O_RDONLY, 0);
  CALL(open, str("f"), O_CREAT | O_EXCL, 0600);
  CALL(open, str("new"), O_CREAT | O_WRONLY, 0600);
  CALL(open, BAD, O_RDONLY, 0);
  CALL(open, str("d"), O_RDONLY | X_O_DIRECTORY, 0);
  CALL(open, str("f"), O_RDONLY | X_O_DIRECTORY, 0);
  CALL(open, str("l"), O_RDONLY | X_O_NOFOLLOW, 0);
  CALL(open, str("f"), O_RDONLY | X_O_LARGEFILE, 0);
  long fd = CALL(open, str("f"), O_RDONLY | X_O_DIRECT, 0);
  CALL(fcntl_getfl, fd, F_GETFL);
  fd = CALL(open, str("d"), O_RDONLY | X_O_DIRECTORY | X_O_NOFOLLOW, 0);
  CALL(fcntl_getfl, fd, F_GETFL);
  CALL(open, str("d"), O_WRONLY, 0);
  CALL(open, str("."), O_TMPFILE | X_O_DIRECTORY | O_RDWR, 0600);
  CALL(openat, AT, str("f"), O_RDONLY, 0);
  CALL(openat, AT, str("d"), O_RDONLY | X_O_DIRECTORY, 0);
  CALL(openat, AT, str("l"), O_RDONLY | X_O_NOFOLLOW, 0);
  long d = sys_open("d", X_O_DIRECTORY, 0);
  CALL(openat, d, str("../f"), O_RDONLY, 0);
  CALL(openat, d, str("../f"), O_RDONLY | X_O_DIRECTORY, 0);
  CALL(openat, 99, str("f"), O_RDONLY, 0);
  CALL(openat, AT, str("f"), O_RDONLY | O_CLOEXEC | O_NONBLOCK, 0);
}

static void c_openat2(void) {
  make_file("f", "0123");
  CALL(mkdir, str("d"), 0755);
  CALL(symlink, str("f"), str("l"));
  // `struct open_how`, with the flags of AArch64.
  U how = put((U[3]){O_RDONLY, 0, 0}, 24);
  CALL(a64_openat2, AT, str("f"), how, 24);
  CALL(a64_openat2, AT, str("none"), how, 24);
  CALL(a64_openat2, AT, str("f"), how, 8);
  CALL(a64_openat2, AT, str("f"), how, 0);
  CALL(a64_openat2, AT, str("f"), BAD, 24);
  CALL(a64_openat2, AT, str("f"), put((U[4]){O_RDONLY, 0, 0, 1}, 32), 32);
  CALL(a64_openat2, AT, str("f"), put((U[3]){1UL << 40, 0, 0}, 24), 24);
  CALL(a64_openat2, AT, str("f"), put((U[3]){O_RDONLY, 0600, 0}, 24), 24);
  CALL(a64_openat2, AT, str("f"), put((U[3]){040000 /* O_DIRECTORY */, 0, 0}, 24), 24);
  CALL(a64_openat2, AT, str("l"), put((U[3]){0100000 /* O_NOFOLLOW */, 0, 0}, 24), 24);
  CALL(a64_openat2, AT, str("l"), put((U[3]){O_RDONLY, 0, 4 /* RESOLVE_NO_SYMLINKS */}, 24), 24);
  CALL(openat2, AT, str("f"), how, 24);
  CALL(openat2, AT, str("f"), put((U[3]){X_O_DIRECTORY, 0, 0}, 24), 24);
}

#include "cases_events.h"
#include "cases_system.h"

struct kase {
  const char *name;
  void (*fn)(void);
};

#define K(name) {#name, c_##name}
static const struct kase cases[] = {
    K(read),       K(write),      K(pipe_io),    K(positions),   K(vectors),     K(transfer),
    K(descriptors), K(sync),      K(stat),       K(statx),       K(access),      K(links),
    K(cwd),        K(getdents),   K(names),      K(modes),       K(xattr),       K(open),
    K(openat2),    K(pipes),      K(events),     K(inotify),     K(timerfd),     K(signalfd),
    K(epoll),      K(polls),      K(sleep),      K(sockets),     K(connections), K(datagrams),
    K(messages),   K(socket_options),            K(fcntl),       K(ioctl),       K(prctl),
    K(identity),   K(priority),   K(system),     K(mounts),      K(landlock),    K(keys),
    K(limits),     K(semaphores), K(semaphore_end),              K(queues),      K(mqueue),
    K(mmap),       K(mmap_pages),
    K(munmap),     K(mremap),     K(madvise),    K(clone),       K(futex),       K(signals),
    K(exit),       K(exit_group),
};
