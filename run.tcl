# xsdb run.tcl  -> karti ayarlar, Doom'u yukler ve baslatir
set d [file normalize [file dirname [info script]]]/prebuilt
foreach f {zed_doom.bit ps7_init.tcl doom.elf doom1.wad} {
    if {![file exists $d/$f]} { puts "EKSIK: $d/$f  (once ./1_derle.sh)"; exit 1 }
}
connect
after 1000
targets -set -nocase -filter {name =~ "APU*"}
rst -system
after 1000
targets -set -nocase -filter {name =~ "xc7z020*"}
fpga -file $d/zed_doom.bit
targets -set -nocase -filter {name =~ "APU*"}
source $d/ps7_init.tcl
ps7_init
ps7_post_config
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
puts "WAD yukleniyor (4 MB)..."
dow -data $d/doom1.wad 0x10000000
dow $d/doom.elf
con
puts "Doom calisiyor."
exit
