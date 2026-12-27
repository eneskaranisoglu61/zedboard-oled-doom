/* 128x32 tek renk OLED icin ayri goruntu:
 *   oyun  : solda 104x32 gorus, sagda can ve mermi
 *   menu  : secili satirin cevresi, siyah zeminde 2:1
 *   diger : butun ekran kucultulmus
 * SW3 = gorusun tamamini sigdir, SW4 = goruntuyu 180 derece cevir */
#include <string.h>
#include <stdio.h>
#include "hw.h"
#include "doomgeneric.h"
#include "doomstat.h"
#include "i_video.h"
#include "am_map.h"
#include "d_items.h"
extern int messageToPrint;
extern boolean messageNeedsInput, inhelpscreens;
void M_Drawer(void);
void M_WriteText(int x, int y, char *s);
void M_OledItem(int *x, int *y, int *line);

#define W 128
#define H 32
static uint8_t px[H][W];                    /* 0/1 */

static void send(uint32_t v)
{
#ifndef QEMU_TEST
    while (PL_OLED & 1) ;
    PL_OLED = v;
#else
    extern void ssd1306_model(uint32_t v); ssd1306_model(v);
#endif
}
static void flush(int flip);
void oled_init(void)
{
    static const uint8_t a[] = { 0x8D,0x14, 0xD9,0xF1 };
    static const uint8_t b[] = { 0x81,0x8F, 0xA0, 0xC0, 0xDA,0x00, 0x20,0x00, 0xA4, 0xA6 };
#ifndef QEMU_TEST
    while (PL_OLED & 1) ;
#endif
    PL_OLEDPW = 5; delay_us(2000);          /* VDD acik */
    send(0xAE);
    delay_us(10);
    PL_OLEDPW = 1; delay_us(1000);          /* RES# */
    PL_OLEDPW = 5; delay_us(1000);
    for (unsigned i = 0; i < sizeof a; i++) send(a[i]);
    delay_us(10);
    PL_OLEDPW = 7; delay_us(100000);        /* VBAT acik */
    for (unsigned i = 0; i < sizeof b; i++) send(b[i]);
    memset(px, 0, sizeof px);
    flush(0);                               /* acilistaki rastgele icerigi sil */
    send(0xAF);                               /* ekrani yak */
}
static void flush(int flip)
{
    static const uint8_t win[] = { 0x21,0,127, 0x22,0,3 };
    for (unsigned i = 0; i < sizeof win; i++) send(win[i]);
    for (int p = 0; p < 4; p++)
        for (int x = 0; x < W; x++) {
            int v = 0;
            for (int k = 0; k < 8; k++) {
                int y = p * 8 + k;
                v |= (flip ? px[H - 1 - y][W - 1 - x] : px[y][x]) << k;
            }
            send(0x100 | v);
        }
}

static uint8_t lum[256];
extern byte oled_mask[];
void *W_CacheLumpName(char *name, int tag);
/* kaynak dikdortgeni ow x H'ye kucult, kontrast + kenar + Bayer tarama */
static void shrink(int sy, int sh, int ow, int peak, int view)
{
    static const uint8_t bayer[4][4] = { {0,8,2,10}, {12,4,14,6}, {3,11,1,9}, {15,7,13,5} };
    static int lo = 0, hi = 128;
    static uint8_t g[H][W], mon[H][W];
    int hist[256] = { 0 };
    for (int y = 0; y < H; y++) {
        int y0 = sy + y * sh / H, y1 = sy + (y + 1) * sh / H;
        for (int x = 0; x < ow; x++) {
            int x0 = x * 320 / ow, x1 = (x + 1) * 320 / ow, s = 0, m = 0, mk = 0;
            for (int j = y0; j < y1; j++)
                for (int i = x0; i < x1; i++) {
                    int v = lum[((uint8_t *)DG_ScreenBuffer)[j * 320 + i]];
                    s += v; if (v > m) m = v;
                    mk += oled_mask[j * 320 + i];
                }
            g[y][x] = peak ? m : s / ((y1 - y0) * (x1 - x0));
            mon[y][x] = view && mk * 3 >= (y1 - y0) * (x1 - x0);
            hist[g[y][x]]++;
        }
    }
    int n = ow * H, c = 0, l = 0, h = 255;
    while (l < 255 && (c += hist[l]) < n * 5 / 100) l++;
    c = 0;
    while (h > 0 && (c += hist[h]) < n * 3 / 100) h--;
    if (h < l + 24) h = l + 24;
    lo += (l - lo) / 4; hi += (h - hi) / 4;         /* titremesin diye yumusat */
    int span = hi - lo < 24 ? 24 : hi - lo;
    for (int y = 0; y < H; y++)
        for (int x = 0; x < ow; x++) {
            int s = 0, k = 0;
            for (int j = y - 1; j <= y + 1; j++)
                for (int i = x - 1; i <= x + 1; i++)
                    if (j >= 0 && j < H && i >= 0 && i < ow) { s += g[j][i]; k++; }
            int v = g[y][x] + 3 * (g[y][x] - s / k) / 2;
            v = (v - lo) * 256 / span;
            if (view) {                             /* arka plan koyu, dusman beyaz + siyah kontur */
                int near = 0;
                for (int j = y - 1; j <= y + 1; j++)
                    for (int i = x - 1; i <= x + 1; i++)
                        if (j >= 0 && j < H && i >= 0 && i < ow) near |= mon[j][i];
                if (mon[y][x]) { px[y][x] = 1; continue; }
                if (near) { px[y][x] = 0; continue; }
                v = v * 9 / 16;
            }
            px[y][x] = peak ? v > 110 : v > bayer[y & 3][x & 3] * 15 + 16;
        }
}
/* Doom'un kendi cizim islevlerini bos sayfada kullan */
static uint8_t keep[64000];
static void page_begin(void) { memcpy(keep, I_VideoBuffer, 64000); memset(I_VideoBuffer, 0, 64000); }
static void page_end(void)   { memcpy(I_VideoBuffer, keep, 64000); }
static int  ink(int x, int y, int t)
{ return x >= 0 && y >= 0 && x < 320 && y < 200 && lum[I_VideoBuffer[y * 320 + x]] > t; }

void oled_frame(uint32_t sw)
{
    static int ready;
    if (!ready) {                                   /* temel palet: hasar parlamasi OLED'i bozmasin */
        const uint8_t *c = W_CacheLumpName("PLAYPAL", 8 /* PU_CACHE */);
        for (int i = 0; i < 256; i++) lum[i] = (c[i*3] * 77 + c[i*3+1] * 150 + c[i*3+2] * 29) >> 8;
        ready = 1;
    }

    if (messageToPrint) {
        page_begin();
        M_WriteText(0, 4, messageNeedsInput ? "ARE YOU SURE?" : "NOT AVAILABLE");
        M_WriteText(0, 20, messageNeedsInput ? "C:YES  PB1:NO" : "PRESS C");
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) px[y][x] = ink(x, y, 25);
        page_end();
    } else if (menuactive && !inhelpscreens) {
        int mx, my, lh;
        M_OledItem(&mx, &my, &lh);
        page_begin();
        M_Drawer();
        int y0 = my - 24;                           /* secili satir ortada */
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++) {
                int a = mx + x * 2, b = y0 + y * 2;
                px[y][x] = ink(a, b, 25) + ink(a + 1, b, 25) + ink(a, b + 1, 25) + ink(a + 1, b + 1, 25) >= 2;
            }
        page_end();
    } else if (gamestate == GS_LEVEL && !inhelpscreens) {
        player_t *p = &players[consoleplayer];
        if (automapactive) shrink(0, 168, 104, 1, 0);
        else if (sw & 8)   shrink(0, 168, 104, 0, 1);
        else               shrink(42, 96, 104, 0, 1);  /* ufuk + silah; oran korunur */
        char s[8]; int a = weaponinfo[p->readyweapon].ammo;
        page_begin();
        M_WriteText(0, 0, "HP");
        snprintf(s, sizeof s, "%d", p->health > 0 ? p->health : 0); M_WriteText(0, 8, s);
        M_WriteText(0, 16, "AM");
        if (a == am_noammo) strcpy(s, "-"); else snprintf(s, sizeof s, "%d", p->ammo[a]);
        M_WriteText(0, 24, s);
        for (int y = 0; y < H; y++)
            for (int x = 0; x < 24; x++) px[y][104 + x] = x > 0 && ink(x - 1, y, 25);
        page_end();
    } else if (gamestate == GS_DEMOSCREEN && !inhelpscreens) {
        page_begin();
        M_WriteText(0, 4, "DOOM / ZEDBOARD");
        M_WriteText(0, 20, "PRESS C");
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) px[y][x] = ink(x, y, 25);
        page_end();
    } else
        shrink(0, 200, W, 0, 0);
    flush(sw >> 4 & 1);
}
