/* doomgeneric (GPL2) <-> ZedBoard: goruntu, tuslar, zaman */
#include <stdio.h>
#include <string.h>
#include "hw.h"
#include "doomgeneric.h"
#include "doomkeys.h"
#include "doomstat.h"
#include "i_video.h"
#include "m_controls.h"
extern int messageToPrint;
extern boolean messageNeedsInput;

/* ------------------------------------------------------------- goruntu */
static int back = 1;
static uint32_t sw_state;

static uint32_t ycc(int r, int g, int b)            /* BT.709, 16-235 */
{
    int y  = 16  + (( 11966 * r + 40254 * g +  4064 * b + 32768) >> 16);
    int cb = 128 + (( -6596 * r - 22189 * g + 28784 * b + 32768) >> 16);
    int cr = 128 + (( 28784 * r - 26145 * g -  2639 * b + 32768) >> 16);
    return y << 16 | cb << 8 | cr;
}
static void set_pal(int buf, int i, int r, int g, int b)
{
    PAL_RGB(buf)[i] = r << 16 | g << 8 | b;
    PAL_YCC(buf)[i] = ycc(r, g, b);
}
static void wait_swap(void)
{
#ifndef QEMU_TEST
    uint64_t t = timer_us(); uint32_t v;
    do v = PL_FRONT; while (((v ^ (v >> 1)) & 1) && timer_us() - t < 40000);
#endif
}
void screen_fill(uint8_t r, uint8_t g, uint8_t b)
{
    for (int n = 0; n < 2; n++) {
        for (int i = 0; i < 256; i++) set_pal(n, i, r, g, b);
        for (int i = 0; i < 16000; i++) FB(n)[i] = 0;
    }
}
static void boot_bars(void)                         /* Doom acilirken renk cubuklari */
{
    for (int n = 0; n < 2; n++) {
        for (int i = 0; i < 8; i++) set_pal(n, i, i & 4 ? 255 : 0, i & 2 ? 255 : 0, i & 1 ? 255 : 0);
        for (int i = 0; i < 16000; i++) FB(n)[i] = (uint32_t)((i % 80) / 10) * 0x01010101u;
    }
}
void DG_Init(void) {}
void DG_SetWindowTitle(const char *t) { (void)t; }
void DG_DrawFrame(void)
{
    static uint32_t frames; static uint64_t t0;
    wait_swap();
    const uint32_t *s = (const uint32_t *)DG_ScreenBuffer;
    volatile uint32_t *d = FB(back);
    for (int i = 0; i < 16000; i++) d[i] = s[i];
    for (int i = 0; i < 256; i++) set_pal(back, i, colors[i].r, colors[i].g, colors[i].b);
    __asm__ volatile("dsb");
    PL_FRONT = back;
    back ^= 1;

    int hp = gamestate == GS_LEVEL ? players[consoleplayer].health : 0;   /* LED = can */
    int n = hp <= 0 ? 0 : hp >= 100 ? 8 : (hp * 8 + 99) / 100;
    PL_LED = (1u << n) - 1;
    hdmi_poll();
    oled_frame(sw_state);

    uint64_t t = timer_us(); frames++;
    if (t - t0 >= 5000000) {
        if (t0) printf("%u kare/sn\n", (unsigned)((uint64_t)frames * 1000000 / (t - t0)));
        t0 = t; frames = 0;
    }
}

/* ------------------------------------------------------------- zaman */
uint32_t DG_GetTicksMs(void) { return timer_us() / 1000; }
void DG_SleepMs(uint32_t ms) { delay_us(ms * 1000); }

/* ------------------------------------------------------------- tuslar */
enum { B_U, B_D, B_L, B_R, B_C, B_PB1, B_PB2, B_SW0 = 8, B_SW1, B_SW2, B_SW7 = 15 };
#define KEY_NEXTWEAPON 0xF1

static uint32_t read_inputs(void)
{
#ifdef QEMU_TEST
    extern uint32_t test_inputs(void); return test_inputs();
#else
    uint32_t v = PL_INPUT & 0xFF1F;
    uint32_t mio = R32(0xE000A064);                 /* PS GPIO bank 1: MIO50, MIO51 */
    return v | ((mio >> 18) & 3) << 5;
#endif
}
static uint8_t key_for(int b)
{
    if (messageToPrint && messageNeedsInput) {      /* "press y or n" sorulari */
        if (b == B_C) return key_menu_confirm;
        if (b == B_PB1) return KEY_ESCAPE;
    } else if (menuactive || messageToPrint) {
        if (b == B_C) return KEY_ENTER;
        if (b == B_PB1) return KEY_ESCAPE;
    }
    switch (b) {
    case B_U: return KEY_UPARROW;
    case B_D: return KEY_DOWNARROW;
    case B_L: return KEY_LEFTARROW;
    case B_R: return KEY_RIGHTARROW;
    case B_C: return KEY_FIRE;
    case B_PB1: return KEY_USE;
    case B_PB2: return KEY_NEXTWEAPON;
    case B_SW0: return KEY_RSHIFT;                  /* yukarida = hep kos */
    case B_SW1: return KEY_RALT;                    /* yukarida = L/R yana kayar */
    }
    return 0;
}
static struct { uint8_t down, key; } q[64];
static unsigned qh, qt;
static void push(int down, int key) { if (key && qt - qh < 64) { q[qt & 63].down = down; q[qt & 63].key = key; qt++; } }

int DG_GetKey(int *pressed, unsigned char *key)
{
    static uint32_t prev, first = 1; static uint8_t sent[16];
    if (qh == qt) {
        uint32_t now = read_inputs(), ch;
        sw_state = now >> 8;
        key_nextweapon = KEY_NEXTWEAPON;
        if (first) { prev = now & 0xFC00; first = 0; } /* acilistaki SW2/SW7 konumu = notr */
        ch = now ^ prev; prev = now;
        for (int b = 0; b < 16; b++) {
            if (!(ch >> b & 1)) continue;
            if (b == B_SW2 || b == B_SW7) {         /* her cevirme = bir basis */
                int k = b == B_SW2 ? KEY_TAB : KEY_ESCAPE;
                push(1, k); push(0, k);
            } else if (now >> b & 1) {
                push(1, sent[b] = key_for(b));
            } else { push(0, sent[b]); sent[b] = 0; }
        }
    }
    if (qh == qt) return 0;
    *pressed = q[qh & 63].down; *key = q[qh & 63].key; qh++;
    return 1;
}

int main(void)
{
    static char *argv[] = { "doom", "-iwad", "doom1.wad", "-mb", "32", 0 };
    setvbuf(stdout, 0, _IONBF, 0);
    printf("\n\nZedBoard Doom - PL ID %08x\n", (unsigned)PL_ID);
    boot_bars();
    PL_LED = 0xFF;
    oled_init();
    hdmi_init();
    if (!wad_size()) { printf("WAD bellekte yok (0x%x)\n", WAD_BASE); _Exit(1); }
    doomgeneric_Create(5, argv);
    for (;;) doomgeneric_Tick();
}
