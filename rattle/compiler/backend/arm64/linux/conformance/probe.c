// SPDX-License-Identifier: Apache-2.0

// Makes system calls on a real kernel and records what each one did. `probe OUTPUT` writes one JSON
// line for each call. It works only in a new folder under /tmp.
//
// All pointers go to one arena at a fixed address. Each case runs two times, with a different fill
// byte in the arena. A byte that the kernel did not write keeps its fill in both runs. Each case runs
// in a child process.
//
// A case writes a call as a program does, with the arguments of x86-64. On AArch64 this arranges
// them as the runtime does (`runtime/specs/Processor.antt`) and uses the number of AArch64.

#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/capability.h>
#include <linux/futex.h>
#include <linux/landlock.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/eventfd.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/ipc.h>
#include <sys/mman.h>
#include <sys/msg.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/sem.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/timerfd.h>
#include <sys/uio.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include "gen.h"

typedef unsigned long U;

#define ARENA 0x20000000UL
#define ARENA_SIZE 0x40000UL
#define READ_ONLY 0x20100000UL
#define READ_ONLY_SIZE 0x10000UL
// A place for new mappings, below 2^47.
#define SPARE 0x30000000UL
// Nothing is mapped here.
#define BAD 8UL

// The four flags that have other bits on AArch64, as a program writes them.
#define X_O_DIRECT 040000
#define X_O_LARGEFILE 0100000
#define X_O_DIRECTORY 0200000
#define X_O_NOFOLLOW 0400000

#define AT ((U)-100)

static unsigned char *const arena = (unsigned char *)ARENA;
static unsigned char shadow[ARENA_SIZE];
static char line[8 << 20];
static const char *case_name;
static int run_number, sequence, fill_byte, natural;
static U next_offset;

/* ---- Buffers in the arena ---- */

static U buf(size_t size) {
  next_offset = (next_offset + 127) & ~63UL;
  U at = ARENA + next_offset;
  next_offset += size + 64;
  if (next_offset >= ARENA_SIZE) _exit(99);
  return at;
}

static U put(const void *data, size_t size) {
  U at = buf(size);
  memcpy((void *)at, data, size);
  return at;
}

static U str(const char *s) { return put(s, strlen(s) + 1); }
static U zeros(size_t size) {
  U at = buf(size);
  memset((void *)at, 0, size);
  return at;
}
static U word32(uint32_t v) { return put(&v, 4); }
static U word64(uint64_t v) { return put(&v, 8); }
static uint64_t peek64(U at) { return *(volatile uint64_t *)at; }
static uint32_t peek32(U at) { return *(volatile uint32_t *)at; }

/* ---- System calls ---- */

static long raw(long n, const U a[6]) {
#if defined(__aarch64__)
  register long x8 __asm__("x8") = n;
  register U x0 __asm__("x0") = a[0];
  register U x1 __asm__("x1") = a[1];
  register U x2 __asm__("x2") = a[2];
  register U x3 __asm__("x3") = a[3];
  register U x4 __asm__("x4") = a[4];
  register U x5 __asm__("x5") = a[5];
  __asm__ volatile("svc 0"
                   : "+r"(x0)
                   : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5)
                   : "memory", "cc");
  return (long)x0;
#else
  long result;
  register U r10 __asm__("r10") = a[3];
  register U r8 __asm__("r8") = a[4];
  register U r9 __asm__("r9") = a[5];
  __asm__ volatile("syscall"
                   : "=a"(result)
                   : "a"(n), "D"(a[0]), "S"(a[1]), "d"(a[2]), "r"(r10), "r"(r8), "r"(r9)
                   : "rcx", "r11", "memory", "cc");
  return result;
#endif
}

// A new thread that ends at once. It uses no stack.
static long raw_thread(long n, U flags, U stack) {
#if defined(__aarch64__)
  register long x8 __asm__("x8") = n;
  register U x0 __asm__("x0") = flags;
  register U x1 __asm__("x1") = stack;
  register U x2 __asm__("x2") = 0;
  register U x3 __asm__("x3") = 0;
  register U x4 __asm__("x4") = 0;
  __asm__ volatile("svc 0\n"
                   "cbnz x0, 1f\n"
                   "mov x8, #93\n"
                   "svc 0\n"
                   "1:\n"
                   : "+r"(x0), "+r"(x8)
                   : "r"(x1), "r"(x2), "r"(x3), "r"(x4)
                   : "memory", "cc");
  return (long)x0;
#else
  long result;
  register U r10 __asm__("r10") = 0;
  register U r8 __asm__("r8") = 0;
  __asm__ volatile("syscall\n"
                   "test %%rax, %%rax\n"
                   "jnz 1f\n"
                   "mov $60, %%eax\n"
                   "xor %%edi, %%edi\n"
                   "syscall\n"
                   "1:\n"
                   : "=a"(result)
                   : "a"(n), "D"(flags), "S"(stack), "d"(0), "r"(r10), "r"(r8)
                   : "rcx", "r11", "memory", "cc");
  return result;
#endif
}

#if defined(__aarch64__)
// `swapped` and `arranged` of `runtime/specs/Processor.antt`.
static U swapped(U f) {
  return (f % (1UL << 14)) + ((f >> 16 & 3) << 14) + ((f >> 14 & 3) << 16) + ((f >> 18) << 18);
}

static void arrange(const struct entry *e, const U w[6], U out[6]) {
  const U cwd = (U)-100, mark = 1UL << 32;
  U a = w[0], b = w[1], c = w[2], d = w[3], f = w[5], x = w[4];
#define SET(p, q, r, s, t, u)                                                                      \
  do {                                                                                             \
    U v[6] = {p, q, r, s, t, u};                                                                   \
    memcpy(out, v, sizeof v);                                                                      \
  } while (0)
  switch (e->how) {
  case H_AsIs: SET(a, b, c, d, x, f); break;
  case H_Opens: SET(cwd, a, swapped(b & 0xffffffff), c, x, f); break;
  case H_BehindDirectory: SET(cwd, a, b, c, x, f); break;
  case H_BothBehindDirectory: SET(cwd, a, cwd, b, 0, f); break;
  case H_LinksInDirectory: SET(a, cwd, b, d, x, f); break;
  case H_Removes: SET(cwd, a, (U)e->flags, d, x, f); break;
  case H_Owns: SET(cwd, a, b, c, (U)e->flags, f); break;
  case H_Describes: SET(cwd, a, b, (U)e->flags, x, f); break;
  case H_AddsFirst: SET(mark, b, c, d, x, f); break;
  case H_AddsSecond: SET(a, mark, c, d, x, f); break;
  case H_AddsThird: SET(a, b, mark, d, x, f); break;
  case H_SwapsSecond: SET(a, swapped(b & 0xffffffff), c, d, x, f); break;
  case H_SwapsThird: SET(a, b, swapped(c & 0xffffffff), d, x, f); break;
  }
#undef SET
}
#endif

/* ---- Records ---- */

static size_t add_runs(size_t n, const unsigned char *now, const unsigned char *old, int fill) {
  int first_run = 1;
  for (size_t i = 0; i < ARENA_SIZE;) {
    int differs = old ? now[i] != old[i] : now[i] != fill;
    if (!differs) {
      i++;
      continue;
    }
    n += sprintf(line + n, "%s[%lu,[", first_run ? "" : ",", ARENA + i);
    first_run = 0;
    for (int first = 1; i < ARENA_SIZE && (old ? now[i] != old[i] : now[i] != fill); i++) {
      n += sprintf(line + n, "%s%u", first ? "" : ",", now[i]);
      first = 0;
    }
    n += sprintf(line + n, "]]");
  }
  return n;
}

static void write_line(size_t n) {
  line[n++] = '\n';
  for (size_t done = 0; done < n;) {
    ssize_t k = write(1000, line + done, n - done);
    if (k <= 0) _exit(98);
    done += (size_t)k;
  }
}

static void emit(int e, long nr, const U arg[6], long result) {
  size_t n = 0;
  n += sprintf(line + n,
               "{\"case\":\"%s\",\"run\":%d,\"seq\":%d,\"entry\":\"%s\",\"x86\":%ld,\"nr\":%ld,"
               "\"natural\":%d,\"pid\":%d,\"fill\":%d,\"result\":%lu,\"args\":[%lu,%lu,%lu,%lu,"
               "%lu,%lu],\"pre\":[",
               case_name, run_number, sequence, entries[e].name, entries[e].x86, nr, natural,
               (int)getpid(), fill_byte, (U)result, arg[0], arg[1], arg[2], arg[3], arg[4], arg[5]);
  n = add_runs(n, shadow, NULL, fill_byte);
  n += sprintf(line + n, "],\"post\":[");
  n = add_runs(n, arena, shadow, fill_byte);
  n += sprintf(line + n, "]}");
  write_line(n);
  sequence++;
  natural = 0;
}

static long call_(int e, const U program[6]) {
  U arg[6];
  long nr;
#if defined(__aarch64__)
  if (entries[e].only_x86) return -ENOSYS;
  nr = entries[e].a64;
  arrange(&entries[e], program, arg);
#else
  if (entries[e].only_a64) return -ENOSYS;
  nr = entries[e].x86;
  memcpy(arg, program, sizeof arg);
#endif
  memcpy(shadow, arena, ARENA_SIZE);
  long result = raw(nr, arg);
  emit(e, nr, arg, result);
  return result;
}

#define CALL(name, ...) call_(E_##name, (const U[6]){__VA_ARGS__})
// A case for which EPERM or ENOSYS is what Linux itself says, so it is not a refusal by a filter.
#define NATURAL (natural = 1)

/* ---- Set-up, by calls that are recorded too ---- */

static long sys_open(const char *path, U flags, U mode) {
  return CALL(openat, AT, str(path), flags, mode);
}

static long make_file(const char *name, const char *text) {
  long fd = sys_open(name, O_CREAT | O_RDWR | O_TRUNC, 0644);
  if (fd >= 0 && text) {
    CALL(write, fd, str(text), strlen(text));
    CALL(lseek, fd, 0, SEEK_SET);
  }
  return fd;
}

static void make_pipe(long *in, long *out) {
  U fds = buf(8);
  CALL(pipe2, fds, 0);
  *in = peek32(fds);
  *out = peek32(fds + 4);
}

static void make_pair(long *a, long *b, int type) {
  U fds = buf(8);
  CALL(socketpair, AF_UNIX, type, 0, fds);
  *a = peek32(fds);
  *b = peek32(fds + 4);
}

static U iov2(U base1, U len1, U base2, U len2) {
  struct iovec v[2] = {{(void *)base1, len1}, {(void *)base2, len2}};
  return put(v, sizeof v);
}

static U timespec_(long sec, long nsec) {
  struct timespec t = {sec, nsec};
  return put(&t, sizeof t);
}

static U loopback(int port) {
  struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(port)};
  a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  return put(&a, sizeof a);
}

#include "cases.h"

/* ---- Running ---- */

static void in_child(const struct kase *k, const char *root, int output) {
  int null = open("/dev/null", O_RDWR);
  dup2(output, 1000);
  dup2(null, 0);
  dup2(null, 1);
  dup2(null, 2);
  syscall(SYS_close_range, 3, 999, 0);
  syscall(SYS_close_range, 1001, ~0U, 0);
  if (mmap(arena, ARENA_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE,
           -1, 0) != arena)
    _exit(97);
  void *ro = (void *)READ_ONLY;
  if (mmap(ro, READ_ONLY_SIZE, PROT_READ | PROT_WRITE,
           MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0) != ro)
    _exit(96);
  memset(arena, fill_byte, ARENA_SIZE);
  memset(ro, fill_byte, READ_ONLY_SIZE);
  mprotect(ro, READ_ONLY_SIZE, PROT_READ);
  char dir[256];
  snprintf(dir, sizeof dir, "%s/%s-%d", root, k->name, run_number);
  if (mkdir(dir, 0755) || chdir(dir)) _exit(95);
  umask(022);
  next_offset = 0x100;
  k->fn();
  _exit(0);
}

int main(int argc, char **argv) {
  if (argc < 2) return 2;
  int output = open(argv[1], O_WRONLY | O_CREAT | O_TRUNC | O_APPEND, 0644);
  if (output < 0) return 2;
  char root[] = "/tmp/conform-XXXXXX";
  if (!mkdtemp(root)) return 2;
  for (size_t i = 0; i < sizeof cases / sizeof *cases; i++) {
    if (argc > 2 && strcmp(argv[2], cases[i].name)) continue;
    for (run_number = 0; run_number < 2; run_number++) {
      fill_byte = run_number ? 0x5a : 0xa5;
      case_name = cases[i].name;
      pid_t child = fork();
      if (child == 0) in_child(&cases[i], root, output);
      int status = 0, waited = 0;
      while (waitpid(child, &status, WNOHANG) == 0) {
        usleep(2000);
        if (++waited > 3000) kill(child, SIGKILL);
      }
      if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        char note[256];
        int n = snprintf(note, sizeof note, "{\"case\":\"%s\",\"run\":%d,\"ended\":%d}\n",
                         case_name, run_number, status);
        if (write(output, note, (size_t)n) != n) return 2;
      }
    }
  }
  char command[300];
  snprintf(command, sizeof command, "rm -rf '%s'", root);
  if (system(command)) fprintf(stderr, "could not remove %s\n", root);
  return 0;
}
