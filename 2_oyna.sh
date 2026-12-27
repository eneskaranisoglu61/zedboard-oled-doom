#!/usr/bin/env bash
# Her acilista: FPGA'yi ayarlar, Doom'u karta yukler, baslatir
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/ortak.sh"
uyum
for f in zed_doom.bit ps7_init.tcl doom.elf doom1.wad; do
    [[ -f "$KOK/prebuilt/$f" ]] || hata "prebuilt/$f yok. Once ./1_derle.sh"
done
X="$(arac_bul xsdb)"
[[ -n "$X" ]] || hata "xsdb bulunamadi. Kuruluma Vitis'i ekle ya da XILINX_KOK=/yol ver."
if command -v lsusb >/dev/null && ! lsusb | grep -qi '0403:60'; then
    echo "UYARI: PROG portu USB'de gorunmuyor. Kart acik mi, kablo PROG'da mi, kablo veri tasiyor mu?"
fi
cd "$KOK"
"$X" run.tcl
