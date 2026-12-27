/* MMU, L2, zamanlayici, UART ve newlib sistem cagrilari */
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/stat.h>
#include "hw.h"

uint32_t mmu_table[4096] __attribute__((section(".noinit"), aligned(16384)));

void mmu_table_init(void)
{
    for (uint32_t i = 0; i < 4096; i++) {
        uint32_t a = i << 20;
        if (i >= 1 && i < 0x200)            /* DDR: normal, WBWA */
            mmu_table[i] = a | 0x1C0E;
        else if ((i >= 0x400 && i < 0x800) || i >= 0xE00)  /* PL + cevre birimleri: device, XN */
            mmu_table[i] = a | 0x0C16;
        else
            mmu_table[i] = 0;
    }
}

void l2_enable(void)
{
#define L2C 0xF8F02000u
    R32(L2C + 0x100) = 0;
    R32(L2C + 0x104) = 0x72360000;          /* 512 KB 8 yol, prefetch */
    R32(L2C + 0x108) = 0x111;
    R32(L2C + 0x10C) = 0x121;
    R32(L2C + 0x77C) = 0xFFFF;
    while (R32(L2C + 0x77C) & 0xFFFF) ;
    R32(L2C + 0x730) = 0;
    R32(L2C + 0x220) = R32(L2C + 0x21C);
    R32(0xF8000008) = 0xDF0D;               /* SLCR ac: L2 RAM ayari (UG585 3.4.10) */
    R32(0xF8000A1C) = 0x020202;
#ifdef QEMU_TEST
    R32(0xF8000154) = 0x1403;               /* gercek kartta bunu ps7_init yapar */
    R32(0xF8000228) = 0;
#endif
    R32(0xF8000004) = 0x767B;
    __asm__ volatile("dsb");
    R32(L2C + 0x100) = 1;
    __asm__ volatile("dsb");
}

#define GT 0xF8F00200u
#ifdef QEMU_TEST
#define TICKS_PER_US 100u
#else
#define TICKS_PER_US 333u                   /* 666.67 MHz / 2 */
#endif
uint64_t timer_us(void)
{
    uint32_t h, l;
    if (!(R32(GT + 8) & 1)) R32(GT + 8) = 1;
    do { h = R32(GT + 4); l = R32(GT); } while (h != R32(GT + 4));
    return (((uint64_t)h << 32) | l) / TICKS_PER_US;
}
void delay_us(uint32_t us) { uint64_t t = timer_us(); while (timer_us() - t < us) ; }

/* UART1 = ZedBoard'un "UART" USB portu, 115200 8N1 (hizi ps7_init ayarlar) */
static void uart_putc(char c)
{
    int guard = 200000;
    R32(0xE0001000) = 0x14;                 /* TX, RX acik */
    while ((R32(0xE000102C) & 0x10) && --guard) ;
    R32(0xE0001030) = (uint8_t)c;
}
static void uart_puts(const char *s) { while (*s) { if (*s == '\n') uart_putc('\r'); uart_putc(*s++); } }

static void stop(void)
{
    for (;;) { PL_LED = 0xAA; delay_us(300000); PL_LED = 0x55; delay_us(300000); }
}

void fault(uint32_t kind, uint32_t pc)
{
    static const char *n[] = { "?", "UNDEF", "PREFETCH ABORT", "DATA ABORT" };
    uint32_t dfar; __asm__ volatile("mrc p15,0,%0,c6,c0,0" : "=r"(dfar));
    uart_puts("\n*** CPU HATASI: "); uart_puts(n[kind & 3]);
    for (int k = 0; k < 2; k++) {
        uint32_t v = k ? dfar : pc; uart_puts(k ? " adres=0x" : " pc=0x");
        for (int i = 28; i >= 0; i -= 4) uart_putc("0123456789ABCDEF"[(v >> i) & 15]);
    }
    uart_puts("\n");
    screen_fill(160, 0, 0);
    stop();
}

uint32_t wad_size(void)
{
    const uint32_t *w = (const uint32_t *)WAD_BASE;
    if (memcmp(w, "IWAD", 4)) return 0;
    return w[2] + w[1] * 16;
}

/* ---- newlib: tek dosya var, o da bellekteki doom1.wad ---- */
static uint32_t fpos[8]; static uint8_t fused[8];
int _open(const char *p, int fl, int mode)
{
    const char *b = strrchr(p, '/'); b = b ? b + 1 : p; (void)mode;
    if ((fl & O_ACCMODE) == O_RDONLY && !strcmp(b, "doom1.wad") && wad_size())
        for (int i = 3; i < 8; i++) if (!fused[i]) { fused[i] = 1; fpos[i] = 0; return i; }
    errno = ENOENT; return -1;
}
int _close(int f) { if (f > 2 && f < 8) fused[f] = 0; return 0; }
int _read(int f, char *b, int n)
{
    if (f < 3 || f > 7) return 0;
    uint32_t left = wad_size() - fpos[f];
    if ((uint32_t)n > left) n = left;
    memcpy(b, (const char *)WAD_BASE + fpos[f], n); fpos[f] += n; return n;
}
int _lseek(int f, int o, int w)
{
    if (f < 3 || f > 7) return 0;
    return fpos[f] = o + (w == 1 ? fpos[f] : w == 2 ? wad_size() : 0);
}
int _write(int f, const char *b, int n)
{
    (void)f; for (int i = 0; i < n; i++) { if (b[i] == '\n') uart_putc('\r'); uart_putc(b[i]); } return n;
}
int _fstat(int f, struct stat *s) { memset(s, 0, sizeof *s); s->st_mode = f < 3 ? S_IFCHR : S_IFREG; return 0; }
int _isatty(int f) { return f < 3; }
int _unlink(const char *p) { (void)p; errno = ENOENT; return -1; }
int _link(const char *a, const char *b) { (void)a; (void)b; errno = EPERM; return -1; }
int mkdir(const char *p, mode_t m) { (void)p; (void)m; return 0; }
int system(const char *c) { (void)c; return -1; }
int _getpid(void) { return 1; }
int _kill(int p, int s) { (void)p; (void)s; return -1; }
int _gettimeofday(void *t, void *z) { (void)t; (void)z; return -1; }
void *_sbrk(ptrdiff_t n)
{
    extern char __heap_start, __heap_end; static char *cur;
    if (!cur) cur = &__heap_start;
    if (cur + n > &__heap_end) { errno = ENOMEM; return (void *)-1; }
    char *r = cur; cur += n; return r;
}
void _exit(int code)
{
    extern void warm_start(void);
    if (code == 0) { uart_puts("\nCikis: Doom yeniden basliyor\n"); warm_start(); }
    uart_puts("\n*** Doom hata ile durdu, sebep yukarida\n");
    screen_fill(160, 0, 0);
    stop();
    for (;;) ;
}
