# Waveform configuration for adc3544_serial_2wire_tb

add wave /*

add wave -divider "Clocks, Reset & Key State Machines"
add wave /adc3544_serial_2wire_tb/fpga_adc_clk_p
add wave /adc3544_serial_2wire_tb/fpga_dclk_out
add wave /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/sync_clk_i
add wave /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/pll_rstn_i
add wave /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/sync_rst_i
add wave /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/lock_o
add wave /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/u_ddr71_receiver/u_gddr_sync/state
add wave /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/align_state

add wave -group "SERDES TX (adc3544_serial_2wire_tx)" /adc3544_serial_2wire_tb/u_adc_tx/*
add wave -group "ADC Receiver (adc_receiver)" /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/*
add wave -group "DDR71 Receiver (DDR71_receiver)" /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/u_ddr71_receiver/*
add wave -group "GDDR Sync (gddr_sync)" /adc3544_serial_2wire_tb/u_dut_wrap/u_dut/u_adc_receiver/u_ddr71_receiver/u_gddr_sync/*
