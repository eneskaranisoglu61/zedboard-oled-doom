# vivado -mode batch -source build.tcl     (herhangi bir klasorden)
set here [file normalize [file dirname [info script]]]
set out  [file normalize $here/../prebuilt]
set proj $here/vivado_proj
create_project -force zed_doom $proj -part xc7z020clg484-1
add_files $here/rtl/zed_doom_io.v
add_files -fileset constrs_1 $here/zed_doom.xdc
set_property used_in_synthesis false [get_files zed_doom.xdc]
update_compile_order -fileset sources_1

create_bd_design system
set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7 ps7]
set_property -dict [list CONFIG.preset {ZedBoard}] $ps
set_property -dict [list \
    CONFIG.PCW_USE_M_AXI_GP0 {1} \
    CONFIG.PCW_EN_CLK0_PORT {1} CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
    CONFIG.PCW_EN_CLK1_PORT {1} CONFIG.PCW_FPGA1_PERIPHERAL_FREQMHZ {25} \
    CONFIG.PCW_EN_RST0_PORT {1} \
    CONFIG.PCW_GPIO_MIO_GPIO_ENABLE {1} \
    CONFIG.PCW_USE_FABRIC_INTERRUPT {0} ] $ps
make_bd_intf_pins_external -name DDR      [get_bd_intf_pins ps7/DDR]
make_bd_intf_pins_external -name FIXED_IO [get_bd_intf_pins ps7/FIXED_IO]

set io  [create_bd_cell -type module -reference zed_doom_io io]
set rst [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset rst0]
set sc  [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect sc0]
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {1}] $sc

connect_bd_net [get_bd_pins ps7/FCLK_CLK0] [get_bd_pins ps7/M_AXI_GP0_ACLK] \
    [get_bd_pins rst0/slowest_sync_clk] [get_bd_pins sc0/aclk] [get_bd_pins io/s_axi_aclk]
connect_bd_net [get_bd_pins ps7/FCLK_RESET0_N] [get_bd_pins rst0/ext_reset_in]
connect_bd_net [get_bd_pins rst0/peripheral_aresetn] [get_bd_pins sc0/aresetn] [get_bd_pins io/s_axi_aresetn]
connect_bd_net [get_bd_pins ps7/FCLK_CLK1] [get_bd_pins io/pixel_clk]
connect_bd_intf_net [get_bd_intf_pins ps7/M_AXI_GP0] [get_bd_intf_pins sc0/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins sc0/M00_AXI]   [get_bd_intf_pins io/s_axi]

foreach {p dir l r} {
    btn I 4 0  sw I 7 0  led O 7 0
    vga_r O 3 0  vga_g O 3 0  vga_b O 3 0  vga_hs O {} {}  vga_vs O {} {}
    hd_clk O {} {}  hd_d O 15 0  hd_de O {} {}  hd_hsync O {} {}  hd_vsync O {} {}
    hd_scl IO {} {}  hd_sda IO {} {}
    oled_sclk O {} {}  oled_sdin O {} {}  oled_dc O {} {}
    oled_res O {} {}   oled_vbat O {} {}  oled_vdd O {} {}
} {
    if {$l eq ""} { create_bd_port -dir $dir $p } else { create_bd_port -dir $dir -from $l -to $r $p }
    connect_bd_net [get_bd_ports $p] [get_bd_pins io/$p]
}
# Yazilim (sw/port/hw.h) bu adresi bekler
set seg [get_bd_addr_segs -of_objects [get_bd_intf_pins io/s_axi]]
assign_bd_address -offset 0x43C00000 -range 256K -target_address_space [get_bd_addr_spaces ps7/Data] $seg -force
validate_bd_design
save_bd_design

set bd [get_files system.bd]
set_property synth_checkpoint_mode None $bd
generate_target all $bd
add_files -norecurse [make_wrapper -files $bd -top]
set_property top system_wrapper [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "Derleme basarisiz: $proj/zed_doom.runs icindeki runme.log dosyalarina bak" }
puts "WNS (negatif olmamali): [get_property STATS.WNS [get_runs impl_1]] ns"

file copy -force $proj/zed_doom.runs/impl_1/system_wrapper.bit $out/zed_doom.bit
# ps7_init.tcl'i bul: yeri Vivado surumune gore degisiyor
proc find {d n} {
    foreach f [glob -nocomplain -types f -directory $d $n] { return $f }
    foreach s [glob -nocomplain -types d -directory $d *] { set r [find $s $n]; if {$r ne ""} { return $r } }
    return ""
}
set f [find $proj ps7_init.tcl]
if {$f eq ""} { error "ps7_init.tcl bulunamadi" }
file copy -force $f $out/ps7_init.tcl
puts "TAMAM: $out/zed_doom.bit ve ps7_init.tcl hazir"
