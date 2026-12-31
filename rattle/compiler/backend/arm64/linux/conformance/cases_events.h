// SPDX-License-Identifier: Apache-2.0

// The cases of `cases.h` for pipes, events and sockets.

/* ---- Objects behind descriptors ---- */

static void c_pipes(void) {
  U fds = buf(8);
  CALL(pipe, fds);
  CALL(pipe, BAD);
  CALL(pipe, READ_ONLY);
  CALL(pipe2, buf(8), 0);
  CALL(pipe2, buf(8), O_CLOEXEC | O_NONBLOCK);
  U d = buf(8);
  CALL(pipe2, d, X_O_DIRECT);
  CALL(fcntl_getfl, peek32(d), F_GETFL);
  CALL(pipe2, buf(8), 1);
  CALL(pipe2, BAD, 0);
}

static void c_events(void) {
  long e = CALL(eventfd, 3);
  CALL(read, e, buf(8), 8);
  CALL(write, e, word64(5), 8);
  CALL(read, e, buf(8), 4);
  CALL(read, e, buf(16), 16);
  CALL(write, e, word64((U)-1), 8);
  long e2 = CALL(eventfd2, 0, O_NONBLOCK | 1);
  CALL(read, e2, buf(8), 8);
  CALL(eventfd2, 0, 2);
  CALL(memfd_create, str("m"), 0);
  CALL(memfd_create, str("m"), 1 | 2);
  CALL(memfd_create, str("m"), 0x80000000);
  CALL(memfd_create, BAD, 0);
  CALL(pidfd_open, getpid(), 0);
  CALL(pidfd_open, getpid(), 1);
  CALL(pidfd_open, 0x7fffffff, 0);
}

static void c_inotify(void) {
  long n = CALL(inotify_init);
  CALL(inotify_init1, O_NONBLOCK | O_CLOEXEC);
  CALL(inotify_init1, 1);
  long w = CALL(inotify_add_watch, n, str("."), IN_CREATE);
  CALL(inotify_add_watch, n, str("none"), IN_CREATE);
  CALL(inotify_add_watch, n, str("."), 0);
  CALL(inotify_add_watch, 99, str("."), IN_CREATE);
  make_file("new_file", "x");
  CALL(read, n, buf(512), 8);
  CALL(read, n, buf(512), 512);
  CALL(inotify_rm_watch, n, w);
  CALL(inotify_rm_watch, n, w);
}

static void c_timerfd(void) {
  long t = CALL(timerfd_create, CLOCK_MONOTONIC, 0);
  CALL(timerfd_create, 999, 0);
  CALL(timerfd_create, CLOCK_MONOTONIC, 1);
  CALL(timerfd_gettime, t, buf(64));
  struct itimerspec s = {{0, 0}, {0, 1000}};
  CALL(timerfd_settime, t, 0, put(&s, sizeof s), buf(64));
  CALL(read, t, buf(8), 8);
  CALL(timerfd_settime, t, 0, put(&s, sizeof s), 0);
  CALL(timerfd_settime, t, 8, put(&s, sizeof s), 0);
  CALL(timerfd_settime, t, 0, BAD, 0);
  s.it_value.tv_nsec = 2000000000;
  CALL(timerfd_settime, t, 0, put(&s, sizeof s), 0);
  CALL(timerfd_gettime, 99, buf(64));
  CALL(timerfd_gettime, t, BAD);
}

static void c_signalfd(void) {
  CALL(rt_sigprocmask_block, SIG_BLOCK, word64(1UL << (SIGUSR1 - 1)), buf(8), 8);
  U mask = word64(1UL << (SIGUSR1 - 1));
  long s = CALL(signalfd4, (U)-1, mask, 8, O_NONBLOCK);
  CALL(signalfd4, (U)-1, mask, 4, 0);
  CALL(signalfd4, (U)-1, mask, 8, 1);
  CALL(signalfd4, s, mask, 8, 0);
  CALL(read, s, buf(256), 128);
}

static void c_epoll(void) {
  long p = CALL(epoll_create1, 0), in, out;
  CALL(epoll_create1, O_CLOEXEC);
  CALL(epoll_create1, 1);
  make_pipe(&in, &out);
  // `struct epoll_event` of AArch64 has 16 bytes, with the data at 8.
  U want = put((U[2]){EPOLLIN, 0x1122334455667788UL}, 16);
  CALL(a64_epoll_ctl_add, p, EPOLL_CTL_ADD, in, want);
  CALL(a64_epoll_ctl_add, p, EPOLL_CTL_ADD, in, want);
  CALL(a64_epoll_ctl_add, p, EPOLL_CTL_ADD, out, BAD);
  CALL(a64_epoll_ctl_mod, p, EPOLL_CTL_MOD, in, want);
  CALL(a64_epoll_ctl_mod, p, EPOLL_CTL_MOD, out, want);
  U ev = buf(256);
  CALL(a64_epoll_pwait, p, ev, 4, 0, 0, 8);
  CALL(write, out, str("x"), 1);
  CALL(a64_epoll_pwait, p, buf(256), 4, 0, 0, 8);
  CALL(a64_epoll_pwait, p, buf(256), 4, 1000, word64(0), 8);
  CALL(a64_epoll_pwait, p, buf(256), 0, 0, 0, 8);
  CALL(a64_epoll_pwait, p, BAD, 4, 0, 0, 8);
  CALL(a64_epoll_pwait, p, buf(256), 4, 0, word64(0), 4);
  CALL(a64_epoll_pwait, 99, buf(256), 4, 0, 0, 8);
  CALL(a64_epoll_pwait2, p, buf(256), 4, timespec_(0, 0), 0, 8);
  CALL(a64_epoll_pwait2, p, buf(256), 4, timespec_(0, 2000000000), 0, 8);
  CALL(a64_epoll_ctl_del, p, EPOLL_CTL_DEL, in, 0);
  CALL(a64_epoll_ctl_del, p, EPOLL_CTL_DEL, in, 0);
}

static void c_polls(void) {
  long in, out;
  make_pipe(&in, &out);
  CALL(write, out, str("x"), 1);
  struct pollfd f[3] = {{(int)in, POLLIN, 0x7fff}, {(int)out, POLLOUT, 0x7fff}, {99, POLLIN, 0}};
  CALL(ppoll, put(f, sizeof f), 3, timespec_(0, 0), 0, 8);
  CALL(ppoll, put(f, sizeof f), 3, 0, 0, 8);
  CALL(ppoll, put(f, sizeof f), 0, timespec_(0, 1000), 0, 8);
  CALL(ppoll, BAD, 1, timespec_(0, 0), 0, 8);
  CALL(ppoll, put(f, sizeof f), 1, timespec_(0, 2000000000), 0, 8);
  CALL(ppoll, put(f, sizeof f), 1, timespec_(0, 0), word64(0), 4);
  U r = word64(1UL << in), w = word64(1UL << out);
  CALL(pselect6, 64, r, w, 0, timespec_(0, 0), 0);
  CALL(pselect6, 64, word64(1UL << 40), 0, 0, timespec_(0, 0), 0);
  CALL(pselect6, (U)-1, 0, 0, 0, timespec_(0, 0), 0);
  CALL(pselect6, 0, 0, 0, 0, timespec_(0, 1000), 0);
  U time = timespec_(1, 0);
  CALL(pselect6, 64, word64(1UL << in), 0, 0, time, 0);
}

static void c_sleep(void) {
  CALL(nanosleep, timespec_(0, 1000), buf(16));
  CALL(nanosleep, timespec_(0, 1000), 0);
  CALL(nanosleep, timespec_(0, 2000000000), 0);
  CALL(nanosleep, timespec_(-1, 0), 0);
  CALL(nanosleep, BAD, 0);
  CALL(clock_nanosleep, CLOCK_MONOTONIC, 0, timespec_(0, 1000), buf(16));
  CALL(clock_nanosleep, CLOCK_MONOTONIC, 1, timespec_(0, 0), buf(16));
  CALL(clock_nanosleep, 999, 0, timespec_(0, 0), 0);
  CALL(clock_nanosleep, CLOCK_THREAD_CPUTIME_ID, 0, timespec_(0, 0), 0);
  CALL(clock_nanosleep, CLOCK_MONOTONIC, 0, BAD, 0);
}

/* ---- Sockets ---- */

static void c_sockets(void) {
  CALL(socket, AF_UNIX, SOCK_STREAM, 0);
  CALL(socket, AF_INET, SOCK_DGRAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
  CALL(socket, AF_INET, 99, 0);
  CALL(socket, 999, SOCK_STREAM, 0);
  NATURAL;
  CALL(socket, AF_INET, SOCK_RAW, 1);
  CALL(socketpair, AF_UNIX, SOCK_STREAM, 0, buf(8));
  CALL(socketpair, AF_INET, SOCK_STREAM, 0, buf(8));
  CALL(socketpair, AF_UNIX, SOCK_STREAM, 0, BAD);
}

static void c_connections(void) {
  long s = CALL(socket, AF_INET, SOCK_STREAM, 0);
  long c = CALL(socket, AF_INET, SOCK_STREAM, 0);
  CALL(bind, s, loopback(0), 16);
  CALL(bind, s, loopback(0), 16);
  CALL(bind, c, loopback(0), 4);
  CALL(bind, c, BAD, 16);
  CALL(listen, s, 4);
  CALL(listen, 99, 4);
  U name = buf(64), len = word32(64);
  CALL(getsockname, s, name, len);
  CALL(getsockname, s, buf(64), word32(4));
  CALL(getsockname, s, BAD, word32(16));
  CALL(getpeername, s, buf(64), word32(64));
  CALL(connect, c, name, 16);
  CALL(connect, c, name, 16);
  CALL(connect, 99, name, 16);
  U peer = buf(64), size = word32(64);
  long a = CALL(accept4, s, peer, size, O_CLOEXEC);
  CALL(getpeername, a, buf(64), word32(64));
  long c2 = CALL(socket, AF_INET, SOCK_STREAM, 0);
  CALL(connect, c2, name, 16);
  CALL(accept, s, buf(64), word32(8));
  long c3 = CALL(socket, AF_INET, SOCK_STREAM, 0);
  CALL(connect, c3, name, 16);
  CALL(accept4_no_address, s, 0, 0, 0);
  CALL(accept4, s, peer, size, 1);
  CALL(accept, c, 0, 0);
  CALL(sendto, c, str("hello"), 5, 0, 0, 0);
  CALL(recvfrom_no_address, a, buf(64), 64, 0, 0, 0);
  CALL(sendto, c, str("hello"), 5, 0, 0, 0);
  CALL(recvfrom, a, buf(64), 3, 0, buf(64), word32(64));
  CALL(recvfrom_no_address, a, buf(64), 64, MSG_DONTWAIT, 0, 0);
  CALL(recvfrom_no_address, a, buf(64), 64, MSG_DONTWAIT, 0, 0);
  CALL(shutdown, c, SHUT_WR);
  CALL(recvfrom_no_address, a, buf(64), 64, 0, 0, 0);
  CALL(shutdown, c, 99);
  CALL(shutdown, 99, SHUT_RD);
}

static void c_datagrams(void) {
  long s = CALL(socket, AF_INET, SOCK_DGRAM, 0);
  long c = CALL(socket, AF_INET, SOCK_DGRAM, 0);
  CALL(bind, s, loopback(0), 16);
  U name = buf(64);
  CALL(getsockname, s, name, word32(16));
  CALL(sendto, c, str("hello"), 5, 0, name, 16);
  CALL(recvfrom, s, buf(64), 64, 0, buf(64), word32(64));
  CALL(sendto, c, str("hello"), 5, 0, name, 16);
  CALL(recvfrom, s, buf(64), 2, MSG_TRUNC, buf(64), word32(2));
  CALL(sendto, c, str("hello"), 5, 0, name, 4);
  CALL(sendto, c, BAD, 5, 0, name, 16);
  CALL(recvfrom_no_address, s, buf(64), 64, MSG_DONTWAIT, 0, 0);
}

static U message(U name, uint32_t namelen, U iov, U iovlen, U control, U controllen) {
  struct msghdr m = {0};
  m.msg_name = (void *)name;
  m.msg_namelen = namelen;
  m.msg_iov = (struct iovec *)iov;
  m.msg_iovlen = iovlen;
  m.msg_control = (void *)control;
  m.msg_controllen = controllen;
  return put(&m, sizeof m);
}

static void c_messages(void) {
  long a, b, in, out;
  make_pair(&a, &b, SOCK_STREAM);
  make_pipe(&in, &out);
  U control = zeros(64);
  struct cmsghdr *h = (struct cmsghdr *)control;
  h->cmsg_len = CMSG_LEN(4);
  h->cmsg_level = SOL_SOCKET;
  h->cmsg_type = SCM_RIGHTS;
  *(int *)CMSG_DATA(h) = (int)in;
  CALL(sendmsg, a, message(0, 0, iov2(str("abc"), 3, str("de"), 2), 2, control, CMSG_SPACE(4)), 0);
  U x = buf(16), y = buf(16);
  CALL(recvmsg, b, message(0, 0, iov2(x, 2, y, 16), 2, buf(64), 64), 0);
  CALL(sendmsg, a, message(0, 0, iov2(str("abc"), 3, str("de"), 2), 2, 0, 0), 0);
  CALL(recvmsg, b, message(buf(64), 64, iov2(buf(16), 16, buf(16), 16), 2, 0, 0), 0);
  CALL(recvmsg, b, message(0, 0, iov2(buf(16), 16, buf(16), 16), 2, 0, 0), MSG_DONTWAIT);
  CALL(sendmsg, a, BAD, 0);
  CALL(recvmsg, b, BAD, 0);
  CALL(sendmsg, 99, message(0, 0, 0, 0, 0, 0), 0);
}

#define OPTION_OF(name, level, option, size, kind) {E_setsockopt_##name, E_getsockopt_##name, level, option, size, kind}
struct option {
  int set, get, level, option, size, kind;
};
enum { TCP, UDP, TCP6, UDP6, PAIR };

static long socket_of(int kind) {
  long a, b;
  switch (kind) {
  case TCP: return CALL(socket, AF_INET, SOCK_STREAM, 0);
  case UDP: return CALL(socket, AF_INET, SOCK_DGRAM, 0);
  case TCP6: return CALL(socket, AF_INET6, SOCK_STREAM, 0);
  case UDP6: return CALL(socket, AF_INET6, SOCK_DGRAM, 0);
  default: make_pair(&a, &b, SOCK_STREAM); return a;
  }
}

static void gets(int entry, long fd, int level, int option, int size) {
  call_(entry, (const U[6]){fd, level, option, buf(size + 8), word32(size)});
  call_(entry, (const U[6]){fd, level, option, buf(512), word32(512)});
  call_(entry, (const U[6]){fd, level, option, buf(64), word32(2)});
  call_(entry, (const U[6]){fd, level, option, buf(64), word32(0)});
  call_(entry, (const U[6]){fd, level, option, BAD, word32(size)});
  call_(entry, (const U[6]){99, level, option, buf(64), word32(size)});
}

static void c_socket_options(void) {
  static const struct option table[] = {
      OPTION_OF(reuseaddr, SOL_SOCKET, SO_REUSEADDR, 4, TCP),
      OPTION_OF(broadcast, SOL_SOCKET, SO_BROADCAST, 4, UDP),
      OPTION_OF(keepalive, SOL_SOCKET, SO_KEEPALIVE, 4, TCP),
      OPTION_OF(rcvtimeo, SOL_SOCKET, SO_RCVTIMEO, 16, TCP),
      OPTION_OF(sndtimeo, SOL_SOCKET, SO_SNDTIMEO, 16, TCP),
      OPTION_OF(nodelay, IPPROTO_TCP, TCP_NODELAY, 4, TCP),
      OPTION_OF(sndbuf, SOL_SOCKET, SO_SNDBUF, 4, TCP),
      OPTION_OF(rcvbuf, SOL_SOCKET, SO_RCVBUF, 4, TCP),
      OPTION_OF(reuseport, SOL_SOCKET, SO_REUSEPORT, 4, TCP),
      OPTION_OF(keepidle, IPPROTO_TCP, TCP_KEEPIDLE, 4, TCP),
      OPTION_OF(keepintvl, IPPROTO_TCP, TCP_KEEPINTVL, 4, TCP),
      OPTION_OF(keepcnt, IPPROTO_TCP, TCP_KEEPCNT, 4, TCP),
      OPTION_OF(quickack, IPPROTO_TCP, TCP_QUICKACK, 4, TCP),
      OPTION_OF(user_timeout, IPPROTO_TCP, TCP_USER_TIMEOUT, 4, TCP),
      OPTION_OF(rto_max_ms, IPPROTO_TCP, 44, 4, TCP),
      OPTION_OF(rto_min_us, IPPROTO_TCP, 45, 4, TCP),
      OPTION_OF(ip_ttl, IPPROTO_IP, IP_TTL, 4, UDP),
      OPTION_OF(ip_multicast_ttl, IPPROTO_IP, IP_MULTICAST_TTL, 4, UDP),
      OPTION_OF(ip_multicast_loop, IPPROTO_IP, IP_MULTICAST_LOOP, 4, UDP),
      OPTION_OF(ipv6_unicast_hops, IPPROTO_IPV6, IPV6_UNICAST_HOPS, 4, UDP6),
      OPTION_OF(ipv6_multicast_hops, IPPROTO_IPV6, IPV6_MULTICAST_HOPS, 4, UDP6),
      OPTION_OF(ipv6_multicast_loop, IPPROTO_IPV6, IPV6_MULTICAST_LOOP, 4, UDP6),
      OPTION_OF(ipv6_v6only, IPPROTO_IPV6, IPV6_V6ONLY, 4, TCP6),
      OPTION_OF(linger, SOL_SOCKET, SO_LINGER, 8, TCP),
  };
  for (size_t i = 0; i < sizeof table / sizeof *table; i++) {
    const struct option *o = &table[i];
    long fd = socket_of(o->kind);
    U value = o->option == SO_LINGER && o->level == SOL_SOCKET ? put((int[2]){1, 0}, 8)
              : o->size == 16                                 ? put((long[2]){1, 0}, 16)
                                                              : word32(1);
    call_(o->set, (const U[6]){fd, o->level, o->option, value, o->size});
    call_(o->set, (const U[6]){fd, o->level, o->option, value, 1});
    call_(o->set, (const U[6]){fd, o->level, o->option, BAD, o->size});
    call_(o->set, (const U[6]){99, o->level, o->option, value, o->size});
    gets(o->get, fd, o->level, o->option, o->size);
    CALL(close, fd);
  }
  long u = socket_of(PAIR), t = socket_of(TCP), d = socket_of(UDP), d6 = socket_of(UDP6);
  gets(E_getsockopt_type, t, SOL_SOCKET, SO_TYPE, 4);
  gets(E_getsockopt_error, t, SOL_SOCKET, SO_ERROR, 4);
  gets(E_getsockopt_peercred, u, SOL_SOCKET, SO_PEERCRED, 12);
  gets(E_getsockopt_tcp_info, t, IPPROTO_TCP, TCP_INFO, 248);
  U mreq = put((uint32_t[3]){htonl(0xe0000001), htonl(INADDR_LOOPBACK), 0}, 12);
  CALL(setsockopt_ip_add_membership, d, IPPROTO_IP, IP_ADD_MEMBERSHIP, mreq, 12);
  CALL(setsockopt_ip_add_membership, d, IPPROTO_IP, IP_ADD_MEMBERSHIP, mreq, 4);
  CALL(setsockopt_ip_drop_membership, d, IPPROTO_IP, IP_DROP_MEMBERSHIP, mreq, 12);
  CALL(setsockopt_ip_drop_membership, d, IPPROTO_IP, IP_DROP_MEMBERSHIP, mreq, 12);
  U mreq6 = zeros(20);
  *(unsigned char *)mreq6 = 0xff;
  *(unsigned char *)(mreq6 + 1) = 0x02;
  *(unsigned char *)(mreq6 + 15) = 1;
  *(uint32_t *)(mreq6 + 16) = 1;
  CALL(setsockopt_ipv6_add_membership, d6, IPPROTO_IPV6, IPV6_ADD_MEMBERSHIP, mreq6, 20);
  CALL(setsockopt_ipv6_drop_membership, d6, IPPROTO_IPV6, IPV6_DROP_MEMBERSHIP, mreq6, 20);
  CALL(setsockopt_ipv6_add_membership, d6, IPPROTO_IPV6, IPV6_ADD_MEMBERSHIP, mreq6, 4);
}
