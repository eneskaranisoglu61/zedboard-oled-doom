#pragma once
#include <stdint.h>
#ifdef QEMU_TEST                    /* emulatorde PL yok: yazmaclar RAM'e yonlenir */
#define PL_BASE   0x18000000u
#else
#define PL_BASE   0x43C00000u
#endif
#define WAD_BASE  0x10000000u
#define R32(a)    (*(volatile uint32_t *)(a))
#define FB(n)     ((volatile uint32_t *)(PL_BASE + (n) * 0x10000u))
#define PAL_RGB(n) ((volatile uint32_t *)(PL_BASE + 0x20000u + (n) * 0x400u))
#define PAL_YCC(n) ((volatile uint32_t *)(PL_BASE + 0x20800u + (n) * 0x400u))
#define PL_ID     R32(PL_BASE + 0x21000u)
#define PL_FRONT  R32(PL_BASE + 0x21004u)
#define PL_INPUT  R32(PL_BASE + 0x21008u)
#define PL_LED    R32(PL_BASE + 0x2100Cu)
#define PL_I2C    R32(PL_BASE + 0x21010u)

#define PL_OLED   R32(PL_BASE + 0x21014u)
#define PL_OLEDPW R32(PL_BASE + 0x21018u)

void oled_init(void);
void oled_frame(uint32_t switches);
uint64_t timer_us(void);
void delay_us(uint32_t us);
void hdmi_init(void);
void hdmi_poll(void);
void screen_fill(uint8_t r, uint8_t g, uint8_t b);
uint32_t wad_size(void);
