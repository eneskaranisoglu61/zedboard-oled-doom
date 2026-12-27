#!/usr/bin/env bash
# Bir kez: eksikleri kontrol eder, USB kablo suruculerini kurar (sudo sorar)
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/ortak.sh"
uyum
V="$(arac_bul vivado)"; X="$(arac_bul xsdb)"
echo "Vivado : ${V:-BULUNAMADI}"
echo "xsdb   : ${X:-BULUNAMADI}"
[[ -n "$V" ]] || hata "Vivado yok. Baska yere kurduysan: XILINX_KOK=/yol ./0_kur.sh"
[[ -n "$X" ]] || echo "UYARI: xsdb yok. Derleme olur ama oyunu yukleyemezsin; kuruluma Vitis'i de ekle."
S="$("$V" -version)" || hata "Vivado acilmiyor (yukaridaki mesaja bak)"
echo "${S%%$'\n'*}"

D="$(dirname "$(dirname "$V")")/data/xicom/cable_drivers/lin64/install_script/install_drivers"
if ls /etc/udev/rules.d/*digilent* >/dev/null 2>&1; then
    echo "Kablo suruculeri zaten kurulu."
elif [[ -x "$D/install_drivers" ]]; then
    echo "Kablo suruculeri kuruluyor (sudo parolani isteyecek)..."
    (cd "$D" && sudo ./install_drivers)
    sudo udevadm control --reload-rules && sudo udevadm trigger
    echo "Kartin USB kablosunu cikarip tak."
else
    echo "UYARI: surucu betigi bulunamadi: $D"
fi
id -nG | grep -qw dialout || echo "Istege bagli (UART mesajlari icin): sudo usermod -aG dialout $(id -un)  ve oturumu yeniden ac"
echo "Tamam. Sira: ./1_derle.sh"
