# ZedBoard OLED Doom

> **Durum:** Gerçek ZedBoard'da (Rev F) çalışıyor: OLED, menü ve oyun görüldü. VGA ve HDMI çıkışı kartta henüz denenmedi.

![Doom'un tanıtım oynanışı: solda renkli görüntü, sağda aynı anın OLED hali](docs/oyun.gif)

Solda VGA/HDMI görüntüsü, sağda aynı anın 128x32 OLED hali. Emülatörden alındı; oynayan Doom'un kendi tanıtım kaydı.

## Gerçek kartta

![ZedBoard'un OLED ekranında Doom oynanırken](docs/zedboard-doom-oyun.jpg)

| Açılış | Menü |
|---|---|
| ![OLED'de DOOM / ZEDBOARD, PRESS C yazısı](docs/kart-acilis.jpg) | ![OLED'de New Game menüsü](docs/kart-menu.jpg) |

Doom, ZedBoard'un üstündeki 128x32 OLED ekranda, kart üstündeki tuşlarla. Aynı anda VGA ve HDMI'dan renkli görüntü de çıkar (640x480).

## Emülatör karşılaştırması

![Solda Doom'un kendi görüntüsü, sağda OLED'de görünecek hali](docs/oled-onizleme.png)

## Gerekenler (Ubuntu 26.04)
- **Vivado 2019.2 ve sonrası**, Zynq-7000 desteğiyle. `xsdb` gerekir: Vivado 2024.1'in içinde var, başka sürümlerde Vitis'i de kurmak gerekebilir. AMD, Ubuntu 26.04'ü resmen desteklemiyor; scriptler eksik eski kütüphaneler için köprü kurar.
- ZedBoard, 12 V adaptör, veri taşıyan mikro USB kablo

Vivado kurulumu takılırsa neden büyük ihtimalle eksik `libtinfo.so.5` / `libncurses.so.5`. Kurulumu proje köprüsüyle başlat:

```bash
cd ~/zedboard-oled-doom && source ortak.sh && uyum && /indirdiğin/yer/xsetup
```

## Çalıştırma
1. Beş mavi boot jumper'ının (MIO2-MIO6) hepsini **GND** tarafına al: JTAG kipi. SD kart ayarındayken SD kartı çıkarmak da yetti.
2. Mikro USB'yi **PROG** portuna tak, kartı aç.
3. Terminalde:

```bash
cd ~/zedboard-oled-doom
./0_kur.sh      # bir kez: kontrol + USB kablo sürücüsü
./1_derle.sh    # bir kez: FPGA derlemesi
./2_oyna.sh     # kartı her açtığında
```

Vivado `/tools/Xilinx`, `/opt/Xilinx`, `~/Xilinx` ve `~/vivadoo` altında aranır. Başka yerdeyse: `XILINX_KOK=/yol ./1_derle.sh`.
"İzin yok" derse: `chmod +x *.sh`.

## Tuşlar
| Tuş | Oyunda | Menüde |
|---|---|---|
| BTNU / BTND | ileri / geri | yukarı / aşağı |
| BTNL / BTNR | sola / sağa dön | ayarı değiştir |
| BTNC (orta) | ateş | seç / evet |
| PB1 (BTN8) | kapı aç, düğmeye bas | kapat / hayır |
| PB2 (BTN9) | sonraki silah | - |
| SW0 yukarıda | hep koş | |
| SW1 yukarıda | BTNL/BTNR yana kayar | |
| SW2 çevir | harita aç/kapat | |
| SW3 yukarıda | OLED: görüşün tamamını sığdır | |
| SW4 yukarıda | OLED: görüntüyü 180° çevir | |
| SW7 çevir | menü aç/kapat | menü aç/kapat |

Kırmızı tuşlara oyun sırasında basma: PROG FPGA'yı siler, PS-RST işlemciyi resetler. Basarsan `./2_oyna.sh` ile yeniden yükle.
LED'ler can çubuğudur. OLED'de düşmanlar dolu beyaz siluettir; HP can, AM mermidir.

## Sorun olursa
| Belirti | Bak |
|---|---|
| Derleme hatası | `tail -30 derleme.log` |
| Kart bulunamıyor | `lsusb` çıktısında `0403:` satırı olmalı; `./0_kur.sh`, sonra kabloyu çıkarıp tak |
| LED'ler sırayla yanıp sönüyor (AA/55) | "UART" portuna ikinci USB kablo, `screen /dev/ttyACM0 115200`: sebep yazıyor |
| OLED boş, LED'ler normal | VGA/HDMI tak: orada oyun varsa sorun yalnız OLED'de |
| OLED ters | SW4 |

## Sınırlar
Ses yok, oyun kaydı yok. Kart kapanınca oyun silinir (JTAG ile RAM'e yükleniyor).

## Klasörler
`hw/` FPGA tasarımı, `hw/sim/` testi (`iverilog -g2005-sv`), `sw/port/` ZedBoard kodu, `sw/doom/` doomgeneric (değişenler: `m_menu.c`, `r_things.c`), `sw/Makefile` doom.elf'i yeniden derler (`sudo apt install gcc-arm-none-eabi libnewlib-arm-none-eabi make`).
Doom kodu: [doomgeneric](https://github.com/ozkl/doomgeneric). Pin listesi ve OLED açılış sırası için Digilent'in ZedBoard dosyalarından yararlanıldı.

Lisans: kod GPL-2.0; `doom1.wad` id Software'in ücretsiz dağıtılabilen shareware sürümü (`licenses/`).
