# ==========================================
# IR NEC DECODER - ARTY A7-35T
# Vivado 2022.2
# ==========================================

# IR Receiver - PMOD JA1
set_property -dict {PACKAGE_PIN G13 IOSTANDARD LVCMOS33} [get_ports {ir_rx}]

# FPGA Configuration Voltage
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]