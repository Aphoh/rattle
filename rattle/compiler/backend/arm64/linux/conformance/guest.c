// SPDX-License-Identifier: Apache-2.0

// The helpers of `emulate.sh` in the emulated machine. They assume pages of 4 KiB.
//
// guest as USER PROGRAM...  runs a program as this user. A user other than 0 has no capabilities.
// guest noaslr PROGRAM...   runs a program without address randomization, as `setarch -R` does.
// guest top                 shows where the stack, the vDSO and new memory are.
// guest starts N            starts N times, and shows how far below 2^48 each stack ends.
// guest full                takes all the address space but the last page, then asks for memory.

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <grp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/auxv.h>
#include <sys/mman.h>
#include <sys/personality.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <unistd.h>

#define PAGE 4096UL
#define END (1UL << 48)
#define LAST (END - PAGE)

static void check(int ok, const char *what) {
  if (ok) return;
  perror(what);
  exit(1);
}

// `/proc/self/maps`, read with no allocation.
static const char *maps(void) {
  static char text[1 << 16];
  int fd = open("/proc/self/maps", O_RDONLY);
  check(fd >= 0, "maps");
  size_t n = 0;
  ssize_t k;
  while ((k = read(fd, text + n, sizeof text - 1 - n)) > 0) n += (size_t)k;
  close(fd);
  text[n] = 0;
  return text;
}

static void stack(unsigned long *start, unsigned long *end) {
  const char *text = maps(), *at = strstr(text, "[stack]");
  check(at != NULL, "no stack");
  while (at > text && at[-1] != '\n') at--;
  check(sscanf(at, "%lx-%lx", start, end) == 2, "stack");
}

// Asks for a page, writes to it, and gives it back.
static void page(const char *what, unsigned long hint, int flags) {
  char *p = mmap((void *)hint, PAGE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | flags, -1, 0);
  if (p == MAP_FAILED) {
    printf("  %s: errno %d (%s)\n", what, errno, strerror(errno));
    return;
  }
  *(volatile char *)p = 1;
  printf("  %s: 0x%lx\n", what, (unsigned long)p);
  munmap(p, PAGE);
}

static void top(void) {
  unsigned long start, end;
  stack(&start, &end);
  printf("  stack: 0x%lx to 0x%lx\n", start, end);
  printf("  vDSO: 0x%lx\n", getauxval(AT_SYSINFO_EHDR));
  page("mmap with no hint", 0, 0);
  page("mmap with a hint at the last page", LAST, 0);
  page("mmap with MAP_FIXED_NOREPLACE of the last page", LAST, MAP_FIXED_NOREPLACE);
  page("mmap with MAP_FIXED_NOREPLACE at 2^48", END, MAP_FIXED_NOREPLACE);
}

static void starts(int count) {
  int channel[2], at_end = 0, done = 0;
  unsigned long least = ~0UL, most = 0;
  check(pipe(channel) == 0, "pipe");
  char number[16];
  snprintf(number, sizeof number, "%d", channel[1]);
  for (; done < count; done++) {
    pid_t child = fork();
    if (child == 0) {
      execl("/proc/self/exe", "guest", "end", number, (char *)NULL);
      _exit(1);
    }
    int status;
    unsigned long end;
    check(child > 0 && waitpid(child, &status, 0) == child && status == 0, "start");
    check(read(channel[0], &end, sizeof end) == sizeof end, "read");
    unsigned long pages = (END - end) / PAGE;
    if (pages < least) least = pages;
    if (pages > most) most = pages;
    at_end += pages == 0;
  }
  printf("  %d starts: the stack ends %lu to %lu pages below 2^48, and at 2^48 in %d\n", done, least,
         most, at_end);
}

static void reserve(unsigned long from, unsigned long to) {
  if (from >= to) return;
  void *p = mmap((void *)from, to - from, PROT_NONE,
                 MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE | MAP_FIXED_NOREPLACE, -1, 0);
  check(p == (void *)from, "reserve");
}

static void full(void) {
  unsigned long from, start, end;
  FILE *f = fopen("/proc/sys/vm/mmap_min_addr", "r");
  check(f && fscanf(f, "%lu", &from) == 1, "mmap_min_addr");
  fclose(f);
  stack(&start, &end);
  printf("  the stack ends %lu pages below 2^48\n", (END - end) / PAGE);
  for (const char *line = maps(); *line; line = strchr(line, '\n') + 1) {
    unsigned long a, b;
    check(sscanf(line, "%lx-%lx", &a, &b) == 2, "maps");
    reserve(from, a < LAST ? a : LAST);
    if (b > from) from = b;
  }
  reserve(from, LAST);
  for (int i = 0; i < 2; i++) {
    void *p = mmap(NULL, PAGE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED)
      printf("  mmap with no hint: errno %d (%s)\n", errno, strerror(errno));
    else
      printf("  mmap with no hint: 0x%lx\n", (unsigned long)p);
  }
}

int main(int argc, char **argv) {
  // No buffer on the heap, which `full` cannot grow.
  setvbuf(stdout, NULL, _IONBF, 0);
  check(argc > 1, "usage");
  if (!strcmp(argv[1], "as") && argc > 3) {
    uid_t user = (uid_t)atoi(argv[2]);
    if (user) {
      check(!setgroups(0, NULL) && !setresgid(user, user, user) && !setresuid(user, user, user), "user");
      check(!prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0), "no_new_privs");
    }
    execv(argv[3], argv + 3);
    check(0, argv[3]);
  } else if (!strcmp(argv[1], "noaslr") && argc > 2) {
    check(personality(ADDR_NO_RANDOMIZE) >= 0, "personality");
    execv(argv[2], argv + 2);
    check(0, argv[2]);
  } else if (!strcmp(argv[1], "end") && argc > 2) {
    unsigned long start, end;
    stack(&start, &end);
    check(write(atoi(argv[2]), &end, sizeof end) == sizeof end, "write");
  } else if (!strcmp(argv[1], "top")) {
    top();
  } else if (!strcmp(argv[1], "starts") && argc > 2) {
    starts(atoi(argv[2]));
  } else if (!strcmp(argv[1], "full")) {
    full();
  } else {
    check(0, "usage");
  }
  return 0;
}
