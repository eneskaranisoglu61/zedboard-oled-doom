/* ADV7511 HDMI vericisi: yazilimla I2C + kurulum tablosu */
#include <stdio.h>
#include "hw.h"
#define ADDR 0x39
static uint32_t lines;
static void set(uint32_t bit, int high) { if (high) lines &= ~bit; else lines |= bit; PL_I2C = lines; delay_us(4); }
#define SCL(h) set(1, h)
#define SDA(h) set(2, h)
static void start(void) { SDA(1); SCL(1); SDA(0); SCL(0); }
static void stop(void)  { SDA(0); SCL(1); SDA(1); }
static int put(uint8_t v)
{
    for (int i = 7; i >= 0; i--) { SDA((v >> i) & 1); SCL(1); SCL(0); }
    SDA(1); SCL(1); int ack = !(PL_I2C & 2); SCL(0); return ack;
}
static int wr(uint8_t r, uint8_t v)
{
    start(); int ok = put(ADDR << 1) && put(r) && put(v); stop(); return ok;
}
static int rd(uint8_t r)
{
    int v = 0;
    start(); if (!(put(ADDR << 1) && put(r))) { stop(); return -1; }
    start(); if (!put(ADDR << 1 | 1)) { stop(); return -1; }
    for (int i = 0; i < 8; i++) { SCL(1); v = v << 1 | ((PL_I2C >> 1) & 1); SCL(0); }
    SDA(1); SCL(1); SCL(0); stop(); return v;
}
static const uint8_t tab[][2] = {
    {0xD6,0xC0},                                     /* HPD'yi hep var say */
    {0x41,0x10},                                     /* guc acik */
    {0x98,0x03},{0x9A,0xE0},{0x9C,0x30},{0x9D,0x61}, /* uretici sabitleri */
    {0xA2,0xA4},{0xA3,0xA4},{0xE0,0xD0},{0xF9,0x00},
    {0x15,0x01},                                     /* 16 bit YCbCr 4:2:2, ayri senkron */
    {0x16,0x38},                                     /* cikis 4:4:4, 8 bit, stil 1 */
    {0x48,0x08},                                     /* saga yasli */
    {0x17,0x00},
    /* YCbCr (BT.709, sinirli) -> RGB (tam) */
    {0x18,0xE7},{0x19,0x34},{0x1A,0x04},{0x1B,0xAD},{0x1C,0x00},{0x1D,0x00},{0x1E,0x1C},{0x1F,0x1B},
    {0x20,0x1D},{0x21,0xDC},{0x22,0x04},{0x23,0xAD},{0x24,0x1F},{0x25,0x24},{0x26,0x01},{0x27,0x35},
    {0x28,0x00},{0x29,0x00},{0x2A,0x04},{0x2B,0xAD},{0x2C,0x08},{0x2D,0x7C},{0x2E,0x1B},{0x2F,0x77},
    {0xAF,0x04},                                     /* DVI kipi: ses/infoframe yok */
};
static int present;
static int setup(void)
{
    for (unsigned i = 0; i < sizeof tab / sizeof *tab; i++)
        if (!wr(tab[i][0], tab[i][1])) return 0;
    return 1;
}
void hdmi_init(void)
{
#ifndef QEMU_TEST
    for (int i = 0; i < 9; i++) { SCL(0); SCL(1); }  /* takili kalmis hatti coz */
    stop();
    delay_us(200000);
    present = setup();
    printf("HDMI: %s\n", present ? "ADV7511 hazir" : "ADV7511 cevap vermiyor (VGA yine calisir)");
#endif
}
void hdmi_poll(void)     /* kablo cikip takilinca cip kapanir: yeniden kur */
{
    static uint64_t last; uint64_t t = timer_us();
    if (!present || t - last < 2000000) return;
    last = t;
    int v = rd(0x41);
    if (v >= 0 && (v & 0x40)) setup();
}
