# Arty A7-35T Rev. D / E, xc7a35ticsg324-1L.
# Pmod VGA Rev. C: J1 -> JB; J2 -> JC, pin-for-pin 12-wire cables.
# Sources:
# https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-35-Master.xdc
# https://digilent.com/reference/_media/reference/pmod/pmodvga/pmodvga_rm.pdf

set_property -dict { PACKAGE_PIN E3 IOSTANDARD LVCMOS33 } [get_ports CLK100MHZ]
create_clock -name clk100 -period 10.000 [get_ports CLK100MHZ]

# Four active-high buttons: left, right, up, down.
set_property -dict { PACKAGE_PIN D9 IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
set_property -dict { PACKAGE_PIN C9 IOSTANDARD LVCMOS33 } [get_ports {btn[1]}]
set_property -dict { PACKAGE_PIN B9 IOSTANDARD LVCMOS33 } [get_ports {btn[2]}]
set_property -dict { PACKAGE_PIN B8 IOSTANDARD LVCMOS33 } [get_ports {btn[3]}]
set_property -dict { PACKAGE_PIN A8 IOSTANDARD LVCMOS33 } [get_ports sw0]

set_property -dict { PACKAGE_PIN H5 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN J5 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN T9 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]

# JB physical pins 1,2,3,4 -> Pmod VGA J1 R0,R1,R2,R3.
set_property -dict { PACKAGE_PIN E15 IOSTANDARD LVCMOS33 } [get_ports {vga_r[0]}]
set_property -dict { PACKAGE_PIN E16 IOSTANDARD LVCMOS33 } [get_ports {vga_r[1]}]
set_property -dict { PACKAGE_PIN D15 IOSTANDARD LVCMOS33 } [get_ports {vga_r[2]}]
set_property -dict { PACKAGE_PIN C15 IOSTANDARD LVCMOS33 } [get_ports {vga_r[3]}]
# JB physical pins 7,8,9,10 -> Pmod VGA J1 B0,B1,B2,B3.
set_property -dict { PACKAGE_PIN J17 IOSTANDARD LVCMOS33 } [get_ports {vga_b[0]}]
set_property -dict { PACKAGE_PIN J18 IOSTANDARD LVCMOS33 } [get_ports {vga_b[1]}]
set_property -dict { PACKAGE_PIN K15 IOSTANDARD LVCMOS33 } [get_ports {vga_b[2]}]
set_property -dict { PACKAGE_PIN J15 IOSTANDARD LVCMOS33 } [get_ports {vga_b[3]}]

# JC physical pins 1,2,3,4 -> Pmod VGA J2 G0,G1,G2,G3.
set_property -dict { PACKAGE_PIN U12 IOSTANDARD LVCMOS33 } [get_ports {vga_g[0]}]
set_property -dict { PACKAGE_PIN V12 IOSTANDARD LVCMOS33 } [get_ports {vga_g[1]}]
set_property -dict { PACKAGE_PIN V10 IOSTANDARD LVCMOS33 } [get_ports {vga_g[2]}]
set_property -dict { PACKAGE_PIN V11 IOSTANDARD LVCMOS33 } [get_ports {vga_g[3]}]
# JC physical pins 7,8 -> Pmod VGA J2 HS,VS. JC9/JC10 are unused.
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports vga_hs]
set_property -dict { PACKAGE_PIN V14 IOSTANDARD LVCMOS33 } [get_ports vga_vs]

set_property DRIVE 8 [get_ports {vga_r[*] vga_g[*] vga_b[*] vga_hs vga_vs}]
set_property SLEW SLOW [get_ports {vga_r[*] vga_g[*] vga_b[*] vga_hs vga_vs}]

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

# The MMCM generates the pixel clock; Vivado derives its timing automatically.
# Buttons and SW0 have no fixed phase relationship to the pixel clock. End the
# exception at the D pin of each debounce first-stage synchronizer only. Timing
# from sync_meta to sync_value remains checked, as does all downstream logic.
set_false_path -from [get_ports {btn[*] sw0}] -to [get_pins -hierarchical -filter {REF_PIN_NAME == D && NAME =~ */sync_meta_reg/D}]

# VGA is an analog interface with no externally supplied sampling clock.
# No arbitrary output-delay value is claimed as a monitor timing specification.
