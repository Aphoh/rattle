// SPDX-License-Identifier: Apache-2.0
// The C side of abi.rt. c_check calls Rattle's exports and compares them with
// these functions, setting one bit for each that differs.

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct { float x, y, z; } F3;
typedef struct { double a, b, c, d; } D4;
typedef struct { int32_t a; int64_t b; } Pair;
typedef struct { uint8_t b[12]; } Bytes;
typedef struct { int64_t v[5]; } Big;
typedef int64_t (*Apply)(int64_t, double);

int64_t c_ints(int8_t a, int16_t b, int32_t c, int64_t d, uint8_t e, uint16_t f, uint32_t g, uint64_t h,
               int8_t i, int16_t j, bool k) {
  return a + b + c + d + e + f + (int64_t)g + (int64_t)h + i + j + k;
}

double c_floats(float a, double b, float c, double d, float e, double f, float g, double h, float i,
                double j) {
  return a + b + c + d + e + f + g + h + i + j;
}

F3 c_f3(F3 p, float k) { return (F3){p.x * k, p.y * k, p.z * k}; }
D4 c_d4(D4 p) { return (D4){p.d, p.c, p.b, p.a}; }
Pair c_pair(Pair p, int32_t k) { return (Pair){p.a + k, p.b * k}; }

Bytes c_bytes(Bytes p) {
  for (int i = 0; i < 12; i++) p.b[i] += i;
  return p;
}

Big c_big(Big p, int64_t k) {
  for (int i = 0; i < 5; i++) p.v[i] = p.v[i] * k + i;
  return p;
}

__int128 c_wide(int32_t pad, __int128 x) { return x * 3 + pad; }

uint64_t c_slice(const uint32_t *xs, size_t n, uint64_t m) {
  uint64_t total = 0;
  for (size_t i = 0; i < n; i++) total += xs[i];
  return total * m;
}

int8_t c_narrow(int8_t x) { return x * 3; }
uint16_t c_u16(void) { return 0xfffe; }

double c_spill(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e, int64_t f, int64_t g, Pair p, F3 q,
               D4 r, double s) {
  return (double)(a + b + c + d + e + f + g + p.a + p.b) + q.x + q.y + q.z + r.a + r.b + r.c + r.d + s;
}

int64_t c_apply(Apply f, int64_t x) { return f(x, 0.5); }

static int64_t twice_plus(int64_t x, double y) { return 2 * x + (int64_t)(y * 10); }
Apply c_give(void) { return twice_plus; }

int64_t rattle_ints(int8_t, int16_t, int32_t, int64_t, uint8_t, uint16_t, uint32_t, uint64_t, int8_t, int16_t,
                    bool);
double rattle_floats(float, double, float, double, float, double, float, double, float, double);
F3 rattle_f3(F3, float);
D4 rattle_d4(D4);
Pair rattle_pair(Pair, int32_t);
Bytes rattle_bytes(Bytes);
Big rattle_big(Big, int64_t);
__int128 rattle_wide(int32_t, __int128);
uint64_t rattle_slice(const uint32_t *, size_t, uint64_t);
int8_t rattle_narrow(int8_t);
double rattle_spill(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, Pair, F3, D4, double);

// Keeps gcc from folding the comparisons.
static volatile int64_t seed = 3;

uint32_t c_check(void) {
  uint32_t failed = 0;
  int64_t s = seed;
  if (rattle_ints(-5, -300, -70000, -5000000000LL, 250, 65000, 4000000000U, 1ULL << 40, -128, 32767, s == 3) !=
      c_ints(-5, -300, -70000, -5000000000LL, 250, 65000, 4000000000U, 1ULL << 40, -128, 32767, true))
    failed |= 1;
  if (rattle_floats(0.1f, 1e10, -3.25f, 2.5, 0.1f, -1e10, -3.25f, 1e-300, 7.0f, s * 0.1) !=
      c_floats(0.1f, 1e10, -3.25f, 2.5, 0.1f, -1e10, -3.25f, 1e-300, 7.0f, s * 0.1))
    failed |= 2;
  F3 p3 = {1.5f, -2.25f, 1e30f};
  F3 r3 = rattle_f3(p3, s), w3 = c_f3(p3, s);
  if (r3.x != w3.x || r3.y != w3.y || r3.z != w3.z) failed |= 4;
  D4 p4 = {1.0, 2.0, -3.5, 1e-310 * s};
  D4 r4 = rattle_d4(p4), w4 = c_d4(p4);
  if (memcmp(&r4, &w4, sizeof r4)) failed |= 8;
  Pair pp = {-7, 1LL << 40};
  Pair rp = rattle_pair(pp, -s), wp = c_pair(pp, -s);
  if (rp.a != wp.a || rp.b != wp.b) failed |= 16;
  Bytes pb = {{10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, (uint8_t)(40 * s)}};
  Bytes rb = rattle_bytes(pb), wb = c_bytes(pb);
  if (memcmp(&rb, &wb, sizeof rb)) failed |= 32;
  Big pg = {{1, -2, 3, -4, 1LL << 50}};
  Big rg = rattle_big(pg, -s), wg = c_big(pg, -s);
  if (memcmp(&rg, &wg, sizeof rg)) failed |= 64;
  __int128 w = -((__int128)1 << 100) + 12345 * s;
  if (rattle_wide(-9, w) != c_wide(-9, w)) failed |= 128;
  uint32_t xs[] = {4000000000U, 5, (uint32_t)s};
  if (rattle_slice(xs, 3, s) != c_slice(xs, 3, s)) failed |= 256;
  if (rattle_narrow(-5 * s) != c_narrow(-5 * s)) failed |= 512;
  if (rattle_spill(1, 2, 3, 4, 5, 6, s, pp, p3, p4, 0.5) != c_spill(1, 2, 3, 4, 5, 6, s, pp, p3, p4, 0.5))
    failed |= 1024;
  return failed;
}
