// SPDX-License-Identifier: Apache-2.0

// refuse ERROR PROGRAM ARGUMENT...: runs PROGRAM where `statx` fails with ERROR, as in a sandbox or on
// an old kernel.

#include <errno.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <unistd.h>

int main(int count, char **words) {
  if (count < 3) return 125;
  int error = atoi(words[1]);
  struct sock_filter filter[] = {
      BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
      BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_statx, 0, 1),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | error),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
  };
  struct sock_fprog program = {sizeof filter / sizeof *filter, filter};
  if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) || prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program)) {
    perror("refuse");
    return 125;
  }
  if (syscall(SYS_statx, 0, NULL, 0, 0, NULL) != -1 || errno != error) {
    fputs("refuse: the filter does not work\n", stderr);
    return 125;
  }
  execv(words[2], words + 2);
  perror("refuse");
  return 125;
}
