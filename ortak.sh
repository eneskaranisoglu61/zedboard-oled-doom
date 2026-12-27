# Diger scriptlerin kullandigi ortak ayarlar (dogrudan calistirma)
export LC_ALL=C.UTF-8 LANG=C.UTF-8      # Turkce yerel ayarda i/I donusumu Vivado'yu bozabilir
KOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
hata() { printf '\nHATA: %s\n' "$*" >&2; exit 1; }
if [[ "$KOK" =~ [^A-Za-z0-9_./+-] ]]; then
    hata "Proje yolu bosluk ya da Turkce karakter iceriyor: $KOK
Ornegin ~/zed-doom altina tasi."
fi

# Vivado eski libtinfo.so.5 / libncurses.so.5 ister, Ubuntu 26.04'te .6 var.
# Sisteme dokunmadan proje icinde kopru kur.
uyum() {
    local d="$KOK/.uyum" n p
    mkdir -p "$d"
    for n in libtinfo libncurses libncursesw; do
        p="$(ldconfig -p | awk -v n="$n.so.5" '$1==n && /x86-64/ {print $NF; exit}')"
        [[ -n "$p" ]] && { rm -f "$d/$n.so.5"; continue; }
        p="$(ldconfig -p | awk -v n="$n.so.6" '$1==n && /x86-64/ {print $NF; exit}')"
        [[ -n "$p" ]] || hata "$n.so.6 yok. Once: sudo apt install libtinfo6 libncurses6 libncursesw6"
        ln -sfn "$p" "$d/$n.so.5"
    done
    export LD_LIBRARY_PATH="$d${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
}

# arac_bul vivado|xsdb : PATH'te yoksa bilinen kurulum yerlerine bakar (iki klasor duzeni de)
arac_bul() {
    local a="$1" k
    if command -v "$a" >/dev/null; then command -v "$a"; return; fi
    for k in ${XILINX_KOK:-} "$HOME/vivadoo" /tools/Xilinx /opt/Xilinx "$HOME/Xilinx" "$HOME/tools/Xilinx" /opt/xilinx /tools/xilinx; do
        if [[ -d "$k" ]]; then find -L "$k" -maxdepth 4 -path "*/bin/$a" -type f 2>/dev/null || true; fi
    done | sort -V | tail -1
}
