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

/* SSD1306 modeli: goruntuyu yalniz "display on" (0xAF) geldiyse gosterir */
void ssd1306_model(uint32_t v)
{ static uint8_t ram[4][128], cmd, arg[2]; static int need, got, on, mode = 2, c, p, c0, c1 = 127, p0, p1 = 7;
  volatile uint8_t *o = (volatile uint8_t *)(PL_BASE + 0x21800);
  if (v & 0x100) { if (p < 4) { ram[p][c] = v; o[p*128+c] = on ? v : 0; }
    if (c++ == c1) { c = c0; if (mode == 0 && p++ == p1) p = p0; } return; }
  v &= 255;
  if (!need) { cmd = v; got = 0;
    need = v==0x21||v==0x22 ? 2 : v==0x20||v==0x81||v==0x8D||v==0xD9||v==0xDA||v==0xA8||v==0xD3||v==0xD5||v==0xDB;
    if (v==0xAF||v==0xAE) { on = v & 1; for (int i=0;i<512;i++) o[i] = on ? ram[i/128][i%128] : 0; } return; }
  arg[got++] = v; if (--need) return;
  if (cmd==0x20) mode = arg[0]; if (cmd==0x21) { c = c0 = arg[0]; c1 = arg[1]; } if (cmd==0x22) { p = p0 = arg[0]; p1 = arg[1]; } }
