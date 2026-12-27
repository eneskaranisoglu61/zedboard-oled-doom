/* QEMU testi: zamanlanmis tus basislari (yalniz TEST=1) */
#include "hw.h"
#define U 1
#define D 2
#define L 4
#define R 8
#define C 16
#define P1 32
#define P2 64
#define SW2 (1<<10)
#define SW7 (1<<15)
static const struct { uint32_t ms, m; } s[] = {
 {0,0},{3000,C},{3200,0},   /* menuyu ac */
 {4000,C},{4200,0},{5000,C},{5200,0},{6000,C},{6200,0}, /* new game, bolum, zorluk */
 {8500,U},{9500,0},{10000,R},{10400,0},{11000,C},{11300,0},{12000,U},{12800,0},
 {13500,P2},{13600,0},{15000,SW2},{17000,0},{18000,SW7},{19500,0},
 {20500,SW7},{21500,SW7|U},{21700,SW7},{22300,SW7|C},{22500,SW7},{24000,SW7|C},{24200,SW7}}; /* quit, evet */
uint32_t test_inputs(void)
{ static uint64_t t0; if(!t0) t0=timer_us(); uint32_t t=(timer_us()-t0)/1000,m=0;
  for(unsigned i=0;i<sizeof s/sizeof*s;i++) if(t>=s[i].ms) m=s[i].m; return m; }
