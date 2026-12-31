// SPDX-License-Identifier: Apache-2.0

// The cases of `cases.h` for the other calls: commands, identity, queues, memory and threads.

/* ---- Commands of fcntl, ioctl and prctl ---- */

static void c_fcntl(void) {
  long fd = make_file("f", "0123456789"), in, out;
  make_pipe(&in, &out);
  CALL(fcntl_dupfd, fd, F_DUPFD, 30);
  CALL(fcntl_dupfd, fd, F_DUPFD, (U)-1);
  CALL(fcntl_dupfd_cloexec, fd, F_DUPFD_CLOEXEC, 40);
  CALL(fcntl_getfd, 40, F_GETFD);
  CALL(fcntl_getfd, 99, F_GETFD);
  CALL(fcntl_setfd, fd, F_SETFD, 1);
  CALL(fcntl_getfd, fd, F_GETFD);
  CALL(fcntl_getfl, fd, F_GETFL);
  CALL(fcntl_getfl, in, F_GETFL);
  struct flock l = {.l_type = F_WRLCK, .l_whence = SEEK_SET, .l_start = 0, .l_len = 4};
  U lock = put(&l, sizeof l);
  CALL(fcntl_getlk, fd, F_GETLK, lock);
  CALL(fcntl_setlk, fd, F_SETLK, lock);
  CALL(fcntl_setlkw, fd, F_SETLKW, lock);
  CALL(fcntl_getlk, fd, F_GETLK, BAD);
  CALL(fcntl_setlk, fd, F_SETLK, BAD);
  CALL(fcntl_ofd_getlk, fd, F_OFD_GETLK, put(&l, sizeof l));
  CALL(fcntl_ofd_setlk, fd, F_OFD_SETLK, put(&l, sizeof l));
  CALL(fcntl_ofd_setlkw, fd, F_OFD_SETLKW, put(&l, sizeof l));
  l.l_whence = 9;
  CALL(fcntl_setlk, fd, F_SETLK, put(&l, sizeof l));
  CALL(fcntl_getpipe_sz, in, F_GETPIPE_SZ);
  CALL(fcntl_setpipe_sz, in, F_SETPIPE_SZ, 4096);
  CALL(fcntl_setpipe_sz, in, F_SETPIPE_SZ, 100000);
  CALL(fcntl_getpipe_sz, fd, F_GETPIPE_SZ);
  long m = CALL(memfd_create, str("m"), 2 /* MFD_ALLOW_SEALING */);
  CALL(fcntl_get_seals, m, F_GET_SEALS);
  CALL(fcntl_add_seals, m, F_ADD_SEALS, F_SEAL_GROW);
  CALL(fcntl_get_seals, m, F_GET_SEALS);
  CALL(fcntl_add_seals, m, F_ADD_SEALS, 0x1000);
  CALL(fcntl_get_seals, fd, F_GET_SEALS);
}

static void c_ioctl(void) {
  long fd = make_file("f", "0123456789"), in, out, a, b;
  make_pipe(&in, &out);
  make_pair(&a, &b, SOCK_STREAM);
  CALL(write, out, str("abc"), 3);
  CALL(write, a, str("abcd"), 4);
  long pty = sys_open("/dev/ptmx", O_RDWR | O_NOCTTY, 0);
  CALL(ioctl_tcgets, pty, TCGETS, buf(64));
  CALL(ioctl_tcgets, fd, TCGETS, buf(64));
  CALL(ioctl_tcgets, pty, TCGETS, BAD);
  CALL(ioctl_tiocgwinsz, pty, TIOCGWINSZ, buf(8));
  CALL(ioctl_tiocgwinsz, fd, TIOCGWINSZ, buf(8));
  CALL(ioctl_fionread, in, FIONREAD, buf(4));
  CALL(ioctl_fionread, fd, FIONREAD, buf(4));
  CALL(ioctl_fionread, b, FIONREAD, buf(4));
  CALL(ioctl_fionread, in, FIONREAD, BAD);
  CALL(ioctl_tiocoutq, a, TIOCOUTQ, buf(4));
  CALL(ioctl_tiocoutq, fd, TIOCOUTQ, buf(4));
  CALL(ioctl_fionbio, in, FIONBIO, word32(1));
  CALL(ioctl_fionbio, in, FIONBIO, BAD);
  CALL(ioctl_fionbio, 99, FIONBIO, word32(1));
  long g = make_file("g", 0);
  CALL(ioctl_ficlone, g, 0x40049409 /* FICLONE */, fd);
  CALL(ioctl_ficlone, g, 0x40049409, 99);
}

static void c_prctl(void) {
  CALL(prctl_get_dumpable, PR_GET_DUMPABLE);
  CALL(prctl_set_dumpable, PR_SET_DUMPABLE, 0);
  CALL(prctl_get_dumpable, PR_GET_DUMPABLE);
  CALL(prctl_set_dumpable, PR_SET_DUMPABLE, 5);
  CALL(prctl_get_name, PR_GET_NAME, buf(32));
  CALL(prctl_set_name, PR_SET_NAME, str("a_long_thread_name_here"));
  CALL(prctl_get_name, PR_GET_NAME, buf(32));
  CALL(prctl_get_name, PR_GET_NAME, BAD);
  CALL(prctl_set_name, PR_SET_NAME, BAD);
  CALL(prctl_get_no_new_privs, PR_GET_NO_NEW_PRIVS);
  CALL(prctl_get_no_new_privs, PR_GET_NO_NEW_PRIVS, 1);
  CALL(prctl_set_no_new_privs, PR_SET_NO_NEW_PRIVS, 1);
  CALL(prctl_set_no_new_privs, PR_SET_NO_NEW_PRIVS, 0);
}

/* ---- Who and what ---- */

static void c_identity(void) {
  CALL(getpid);
  CALL(gettid);
  CALL(getppid);
  CALL(getpgrp);
  CALL(getpgid, 0);
  CALL(getpgid, 0x7fffffff);
  CALL(getsid, 0);
  CALL(getsid, 0x7fffffff);
  CALL(getuid);
  CALL(geteuid);
  CALL(getgid);
  CALL(getegid);
  CALL(getresuid, buf(4), buf(4), buf(4));
  CALL(getresuid, buf(4), BAD, buf(4));
  CALL(getresgid, buf(4), buf(4), buf(4));
  CALL(getgroups, 0, buf(64));
  CALL(getgroups, 64, buf(256));
  CALL(setsid);
  NATURAL;
  CALL(setsid);
  U header = put((uint32_t[2]){0x20080522, 0}, 8), data = zeros(24);
  CALL(capget, header, data);
  CALL(capget, put((uint32_t[2]){0, 0}, 8), data);
  CALL(capget, put((uint32_t[2]){0x19980330, 0}, 8), buf(24));
  CALL(capget, put((uint32_t[2]){0x20080522, 0}, 8), 0);
  CALL(capset, put((uint32_t[2]){0x20080522, 0}, 8), zeros(24));
  CALL(capset, put((uint32_t[2]){0, 0}, 8), zeros(24));
}

static void c_priority(void) {
  CALL(getpriority, 0, 0);
  CALL(getpriority, 9, 0);
  CALL(setpriority, 0, 0, 5);
  CALL(getpriority, 0, 0);
  NATURAL;
  CALL(setpriority, 0, 0, (U)-5);
  CALL(setpriority, 9, 0, 0);
  CALL(ioprio_get, 1, 0);
  CALL(ioprio_get, 9, 0);
  CALL(sched_getscheduler, 0);
  CALL(sched_getscheduler, (U)-1);
  CALL(sched_getparam, 0, buf(8));
  CALL(sched_getparam, 0, BAD);
  CALL(sched_getattr, 0, buf(128), 56, 0);
  CALL(sched_getattr, 0, buf(128), 128, 0);
  CALL(sched_getattr, 0, buf(128), 8, 0);
  CALL(sched_getaffinity, 0, 1024, zeros(1024));
  CALL(sched_getaffinity, 0, 7, buf(64));
  CALL(sched_getaffinity, 0, 1024, BAD);
  CALL(sched_rr_get_interval, 0, buf(16));
  CALL(sched_rr_get_interval, 0, BAD);
  CALL(sched_get_priority_max, 1);
  CALL(sched_get_priority_max, 99);
  CALL(sched_get_priority_min, 1);
  CALL(kcmp_file, getpid(), getpid(), 0, 0, 1);
  CALL(kcmp_file, getpid(), getpid(), 0, 99, 0);
  CALL(getcpu, buf(4), buf(4), 0);
  CALL(getcpu, buf(4), 0, 0);
  CALL(getcpu, BAD, 0, 0);
}

static void c_system(void) {
  CALL(uname, buf(390));
  CALL(uname, BAD);
  CALL(rt_sysinfo, buf(128));
  CALL(rt_sysinfo, BAD);
  CALL(times, buf(32));
  CALL(times, 0);
  CALL(times, BAD);
  CALL(getrusage, 0, buf(144));
  CALL(getrusage, 1, buf(144));
  CALL(getrusage, 7, buf(144));
  CALL(getrusage, 0, BAD);
  CALL(gettimeofday, buf(16), buf(8));
  CALL(gettimeofday, 0, 0);
  CALL(gettimeofday, BAD, 0);
  CALL(clock_gettime, CLOCK_MONOTONIC, buf(16));
  CALL(clock_gettime, 999, buf(16));
  CALL(clock_gettime, CLOCK_REALTIME, BAD);
  CALL(clock_getres, CLOCK_MONOTONIC, buf(16));
  CALL(clock_getres, CLOCK_MONOTONIC, 0);
  CALL(clock_getres, 999, buf(16));
  CALL(getrandom, buf(64), 32, 0);
  CALL(getrandom, buf(64), 32, 1);
  CALL(getrandom, buf(64), 0, 0);
  CALL(getrandom, buf(64), 8, 0x100);
  CALL(getrandom, BAD, 8, 0);
  // Modes 0 only reads.
  CALL(adjtimex, zeros(256));
  CALL(clock_adjtime, CLOCK_REALTIME, zeros(256));
  CALL(syslog_read_all, 3, buf(256), 256);
  CALL(syslog_size_buffer, 10);
  CALL(quotactl_get_user, 0x80000700, str("/dev/null"), 0, buf(128));
  long fd = sys_open(".", X_O_DIRECTORY, 0);
  CALL(quotactl_fd_get_user, fd, 0x80000700, 0, buf(128));
  CALL(lsm_list_modules, buf(256), word32(256), 0);
  CALL(lsm_list_modules, buf(256), word32(0), 0);
  CALL(lsm_list_modules, buf(256), word32(256), 1);
  CALL(lsm_get_self_attr, 100, buf(512), word32(512), 0);
  CALL(lsm_get_self_attr, 100, 0, word32(0), 0);
}

static void c_mounts(void) {
  uint64_t id_request[3] = {0, 0, 0};
  *(uint32_t *)id_request = 24;
  id_request[1] = (uint64_t)-1;
  U list = put(id_request, 24);
  CALL(listmount, list, buf(512), 64, 0);
  CALL(listmount, list, buf(512), 0, 0);
  CALL(listmount, BAD, buf(512), 64, 0);
  U b = buf(512);
  long n = CALL(listmount, list, b, 64, 0);
  if (n > 0) {
    id_request[1] = peek64(b);
    id_request[2] = 1 | 2;
    U one = put(id_request, 24);
    CALL(statmount, one, buf(1024), 1024, 0);
    CALL(statmount, one, buf(1024), 8, 0);
    CALL(statmount, one, buf(1024), 1024, 2);
  }
}

static void c_landlock(void) {
  CALL(landlock_create_ruleset, 0, 0, 1);
  U attr = put((U[2]){4 /* READ_FILE */, 0}, 16);
  long r = CALL(landlock_create_ruleset, attr, 16, 0);
  CALL(landlock_create_ruleset, attr, 4, 0);
  CALL(landlock_create_ruleset, BAD, 16, 0);
  long d = sys_open(".", X_O_DIRECTORY, 0);
  U path = buf(16);
  *(uint64_t *)path = 4;
  *(int32_t *)(path + 8) = (int32_t)d;
  CALL(landlock_add_rule_path_beneath, r, 1, path, 0);
  CALL(landlock_add_rule_path_beneath, r, 9, path, 0);
  CALL(landlock_add_rule_net_port, r, 2, put((U[2]){0, 80}, 16), 0);
  CALL(prctl_set_no_new_privs, PR_SET_NO_NEW_PRIVS, 1);
  CALL(landlock_restrict_self, r, 0);
  CALL(landlock_restrict_self, 99, 0);
}

static void c_keys(void) {
  long k = CALL(keyctl_get_keyring_id, 0, (U)-3, 1);
  CALL(keyctl_read, 11, k, buf(64), 64);
  CALL(keyctl_read, 11, 0, buf(64), 64);
}

static void c_limits(void) {
  CALL(prlimit64, 0, RLIMIT_NOFILE, 0, buf(16));
  CALL(prlimit64, 0, RLIMIT_STACK, 0, buf(16));
  CALL(prlimit64, 0, 99, 0, buf(16));
  CALL(prlimit64, 0, RLIMIT_NOFILE, 0, BAD);
  CALL(prlimit64, 0, RLIMIT_CORE, put((U[2]){0, 0}, 16), buf(16));
  CALL(prlimit64, 0, RLIMIT_CORE, put((U[2]){1, 0}, 16), 0);
  CALL(rt_getrlimit, RLIMIT_STACK, buf(16));
  CALL(rt_getrlimit, RLIMIT_STACK, BAD);
  CALL(rt_getrlimit, 99, buf(16));
}

/* ---- System V and POSIX queues ---- */

static void c_semaphores(void) {
  // `semget` is not a call of the table.
  long id = syscall(SYS_semget, IPC_PRIVATE, 2, 0600);
  CALL(semctl_setval, id, 0, SETVAL, 3);
  CALL(semctl_getval, id, 0, GETVAL);
  CALL(semctl_getval, id, 9, GETVAL);
  CALL(semctl_stat, id, 0, IPC_STAT, buf(256));
  CALL(semctl_stat, id, 0, IPC_STAT, BAD);
  CALL(semop, id, put((struct sembuf[1]){{0, -1, 0}}, sizeof(struct sembuf)), 1);
  CALL(semop, id, put((struct sembuf[1]){{0, -100, IPC_NOWAIT}}, sizeof(struct sembuf)), 1);
  CALL(semop, id, put((struct sembuf[1]){{9, 1, 0}}, sizeof(struct sembuf)), 1);
  CALL(semop, id, BAD, 1);
  CALL(semtimedop, id, put((struct sembuf[1]){{0, -100, 0}}, sizeof(struct sembuf)), 1, timespec_(0, 1000));
  CALL(semtimedop, id, put((struct sembuf[1]){{0, 1, 0}}, sizeof(struct sembuf)), 1, 0);
  CALL(semctl_rmid, id, 0, IPC_RMID);
  CALL(semctl_rmid, id, 0, IPC_RMID);
}

static void c_semaphore_end(void) {
  // A buffer that ends after the 88 bytes of AArch64. The model has 104.
  long id = syscall(SYS_semget, IPC_PRIVATE, 1, 0600);
  CALL(semctl_stat, id, 0, IPC_STAT, ARENA + ARENA_SIZE - 88);
  CALL(semctl_rmid, id, 0, IPC_RMID);
}

static void c_queues(void) {
  long id = CALL(msgget, IPC_PRIVATE, 0600);
  CALL(msgget, 0x7a7a7a7a, 0);
  struct {
    long type;
    char text[8];
  } m = {7, "message"};
  CALL(msgsnd, id, put(&m, sizeof m), 8, 0);
  CALL(msgsnd, id, put(&m, sizeof m), 8, 0);
  CALL(msgsnd, id, BAD, 8, 0);
  CALL(msgctl_stat, id, IPC_STAT, buf(256));
  CALL(msgctl_stat, id, IPC_STAT, BAD);
  CALL(msgrcv, id, buf(64), 4, 0, 0);
  CALL(msgrcv, id, buf(64), 64, 0, 0);
  CALL(msgrcv, id, buf(64), 4, 0, 010000 /* MSG_NOERROR */ | IPC_NOWAIT);
  CALL(msgrcv, id, buf(64), 64, 99, IPC_NOWAIT);
  CALL(msgctl_rmid, id, IPC_RMID);
  CALL(msgctl_rmid, id, IPC_RMID);
}

static void c_mqueue(void) {
  char name[64];
  snprintf(name, sizeof name, "conform-%d", (int)getpid());
  struct {
    long flags, maxmsg, msgsize, curmsgs, rest[4];
  } attr = {0, 4, 64, 0, {0}};
  long q = CALL(mq_open, str(name), O_CREAT | O_RDWR | O_NONBLOCK, 0600, put(&attr, sizeof attr));
  CALL(mq_open, str(name), O_CREAT | O_EXCL | O_RDWR, 0600, 0);
  CALL(mq_open, str("conform-none"), O_RDONLY | X_O_DIRECTORY, 0, 0);
  CALL(mq_getsetattr, q, 0, buf(64));
  // The new flags keep the queue from blocking.
  attr.flags = O_NONBLOCK;
  CALL(mq_getsetattr, q, put(&attr, sizeof attr), buf(64));
  CALL(mq_getsetattr, q, 0, BAD);
  CALL(mq_timedreceive, q, buf(64), 64, buf(4), 0);
  CALL(mq_timedsend, q, str("hello"), 5, 3, 0);
  CALL(mq_timedsend, q, str("hello"), 100, 3, 0);
  CALL(mq_timedsend, q, str("hello"), 5, 40000, 0);
  CALL(mq_timedreceive, q, buf(64), 8, buf(4), 0);
  CALL(mq_timedreceive, q, buf(64), 64, buf(4), 0);
  CALL(mq_timedreceive, q, buf(64), 64, 0, timespec_(0, 0));
  CALL(mq_unlink, str(name));
  CALL(mq_unlink, str(name));
}

/* ---- The calls of the runtime ---- */

static void c_mmap(void) {
  const U rw = PROT_READ | PROT_WRITE, anon = MAP_PRIVATE | MAP_ANONYMOUS;
  CALL(rt_mmap, 0, 0x10000, rw, anon, (U)-1, 0);
  CALL(rt_mmap, 0, 0x10000, rw, anon | MAP_STACK, (U)-1, 0);
  CALL(rt_mmap, SPARE, 0x10000, rw, anon, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x100000, 0x20000, rw, anon | MAP_FIXED, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x100000, 0x20000, rw, anon | MAP_FIXED_NOREPLACE, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x200000, 0, rw, anon, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x200000, 0x10000, rw, MAP_ANONYMOUS, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x200000, 0x10000, rw, anon, (U)-1, 1);
  CALL(rt_mmap, SPARE + 0x200001, 0x10000, rw, anon | MAP_FIXED, (U)-1, 0);
  // Past the space of x86-64.
  CALL(rt_mmap, 1UL << 47, 0x10000, rw, anon | MAP_FIXED_NOREPLACE, (U)-1, 0);
  // On both sides of the end of user space on AArch64.
  CALL(rt_mmap, (1UL << 48) - 0x10000, 0x10000, rw, anon | MAP_FIXED_NOREPLACE, (U)-1, 0);
  CALL(rt_mmap, 1UL << 48, 0x10000, rw, anon | MAP_FIXED_NOREPLACE, (U)-1, 0);
  // Last, since it may take all the space.
  CALL(rt_mmap, SPARE + 0x200000, 1UL << 47, rw, anon, (U)-1, 0);
}

static void c_mmap_pages(void) {
  // Multiples of 4 KiB that are no multiples of 64 KiB.
  const U rw = PROT_READ | PROT_WRITE, anon = MAP_PRIVATE | MAP_ANONYMOUS;
  CALL(rt_mmap, SPARE, 0x10000, rw, anon | MAP_FIXED, (U)-1, 0);
  CALL(rt_munmap, SPARE + 0x1000, 0x1000);
  CALL(rt_mmap, SPARE + 0x101000, 0x1000, rw, anon | MAP_FIXED, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x200000, 0x1000, rw, anon, (U)-1, 0);
  CALL(rt_mmap, SPARE + 0x201000, 0x1000, rw, anon, (U)-1, 0);
  // Whether memory past the 4 KiB that were given up can still be read.
  long fd = make_file("f", 0);
  CALL(rt_mmap, SPARE + 0x300000, 0x10000, rw, anon | MAP_FIXED, (U)-1, 0);
  CALL(rt_munmap, SPARE + 0x300000, 0x1000);
  CALL(write, fd, SPARE + 0x301000, 1);
}

static void c_munmap(void) {
  const U rw = PROT_READ | PROT_WRITE, anon = MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED;
  CALL(rt_mmap, SPARE, 0x40000, rw, anon, (U)-1, 0);
  CALL(rt_munmap, SPARE, 0x10000);
  CALL(rt_munmap, SPARE, 0x10000);
  CALL(rt_munmap, SPARE + 1, 0x10000);
  CALL(rt_munmap, SPARE + 0x10000, 0);
  CALL(rt_munmap, SPARE + 0x10000, 1);
  CALL(rt_munmap, 1UL << 47, 0x10000);
  CALL(rt_munmap, (1UL << 48) - 0x10000, 0x10000);
  CALL(rt_munmap, 1UL << 48, 0x10000);
  CALL(rt_munmap, (U)-0x10000, 0x10000);
}

static void c_mremap(void) {
  const U rw = PROT_READ | PROT_WRITE, anon = MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED;
  CALL(rt_mmap, SPARE, 0x10000, rw, anon, (U)-1, 0);
  CALL(rt_mremap, SPARE, 0x10000, 0x20000, 1);
  CALL(rt_mremap, SPARE, 0x20000, 0x10000, 1);
  CALL(rt_mmap, SPARE + 0x10000, 0x10000, rw, anon, (U)-1, 0);
  CALL(rt_mremap, SPARE, 0x10000, 0x20000, 0);
  CALL(rt_mremap, SPARE, 0x10000, 0, 1);
  CALL(rt_mremap, SPARE + 1, 0x10000, 0x20000, 1);
  CALL(rt_mremap, SPARE + 0x100000, 0x10000, 0x20000, 1);
  CALL(rt_mremap, SPARE, 0x10000, 0x20000, 1);
}

static void c_madvise(void) {
  U page = (ARENA + 0x30000);
  *(U *)page = 0x1234;
  CALL(rt_madvise, page, 0x10000, MADV_DONTNEED);
  CALL(rt_madvise, page, 0x10000, MADV_HUGEPAGE);
  CALL(rt_madvise, page, 0x10000, MADV_NOHUGEPAGE);
  CALL(rt_madvise, page + 1, 0x10000, MADV_DONTNEED);
  CALL(rt_madvise, page, 0, MADV_DONTNEED);
  CALL(rt_madvise, SPARE, 0x10000, MADV_DONTNEED);
  CALL(rt_madvise, (1UL << 48) - 0x10000, 0x10000, MADV_DONTNEED);
  CALL(rt_madvise, 1UL << 48, 0x10000, MADV_DONTNEED);
  CALL(rt_madvise, page, 0x10000, 9999);
  *(U *)(page + 0x1000) = 0x5678;
  CALL(rt_madvise, page + 0x1000, 0x1000, MADV_DONTNEED);
  // A length of 4 KiB at the start of a page of 64 KiB, with data further on.
  *(U *)(page + 0x8000) = 0x9abc;
  CALL(rt_madvise, page, 0x1000, MADV_DONTNEED);
}

static void c_clone(void) {
  U stack = zeros(4096);
  memcpy(shadow, arena, ARENA_SIZE);
#if defined(__aarch64__)
  long nr = entries[E_rt_clone].a64;
#else
  long nr = entries[E_rt_clone].x86;
#endif
  // The flags of `thread.rt`.
  U arg[6] = {0x50f00, stack + 4096};
  long r = raw_thread(nr, arg[0], arg[1]);
  emit(E_rt_clone, nr, arg, r);
}

// The parent records how the child ended. Each must end with the status 7.
static void end_by(int e) {
  U arg[6] = {7};
#if defined(__aarch64__)
  raw(entries[e].a64, arg);
#else
  raw(entries[e].x86, arg);
#endif
}

static void c_exit(void) { end_by(E_rt_exit); }
static void c_exit_group(void) { end_by(E_exit_group); }

static void c_futex(void) {
  U word = word32(5);
  CALL(rt_futex, word, 128, 4, 0);
  CALL(rt_futex, word, 128, 5, timespec_(0, 1000));
  CALL(rt_futex, word, 128, 5, timespec_(0, 2000000000));
  CALL(rt_futex, word, 128, 5, BAD);
  CALL(rt_futex, word, 129, 1);
  CALL(rt_futex, word + 1, 129, 1);
  CALL(rt_futex, word + 1, 128, 5, 0);
  CALL(rt_futex, BAD, 128, 5, 0);
  CALL(rt_futex, word, 129, 0x7fffffff);
}

static void c_signals(void) {
  // `struct sigaction` of the kernel: handler, flags, restorer, mask.
  U ignore = put((U[4]){1, 0, 0, 0}, 32);
  CALL(rt_rt_sigaction, SIGPIPE, ignore, 0, 8);
  CALL(rt_rt_sigaction, SIGPIPE, 0, buf(64), 8);
  CALL(rt_rt_sigaction, SIGPIPE, put((U[4]){1, 0x04000000, 0x1234, 0xff}, 32), buf(64), 8);
  CALL(rt_rt_sigaction, SIGPIPE, 0, buf(64), 8);
  CALL(rt_rt_sigaction, SIGPIPE, ignore, 0, 4);
  CALL(rt_rt_sigaction, SIGKILL, ignore, 0, 8);
  CALL(rt_rt_sigaction, 99, 0, 0, 8);
  CALL(rt_rt_sigaction, SIGPIPE, BAD, 0, 8);
  U old = buf(8);
  CALL(rt_rt_sigprocmask, 3, buf(8), 0, 8);
  CALL(rt_rt_sigprocmask, 3, BAD, 0, 8);
  CALL(rt_rt_sigprocmask, 3, word64(0), old, 8);
  CALL(rt_sigprocmask_block, SIG_BLOCK, word64((U)-1), buf(8), 8);
  CALL(rt_sigprocmask_block, SIG_BLOCK, word64(0), buf(8), 8);
  CALL(rt_sigprocmask_block, SIG_BLOCK, 0, buf(8), 4);
  CALL(rt_sched_yield);
}
