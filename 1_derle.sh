#!/usr/bin/env bash
# Bir kez: FPGA tasarimini derler -> prebuilt/zed_doom.bit + ps7_init.tcl
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/ortak.sh"
uyum
V="$(arac_bul vivado)"
[[ -n "$V" ]] || hata "Vivado bulunamadi. Once ./0_kur.sh"
cd "$KOK"
echo "Kullanilan: $V"
if "$V" -mode batch -nojournal -nolog -source hw/build.tcl 2>&1 | tee derleme.log; then
    echo; echo "Tamam. Sira: ./2_oyna.sh"
else
    hata "Derleme basarisiz. Kayit: $KOK/derleme.log (son 30 satiri gonder: tail -30 derleme.log)"
fi
