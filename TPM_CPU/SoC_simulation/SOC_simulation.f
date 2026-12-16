-L work
-reflib pmi_work
-reflib ovi_lifcl

"+incdir+C:/Project/SoC_Dev/TPM_CPU"

"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/cpu0/2.8.0/rtl/cpu0.sv" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/system0/2.4.0/rtl/system0.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart1/1.4.0/rtl/uart1.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/TPM_CPU.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl0/1.4.0/rtl/ahbl0.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart0/1.4.0/rtl/uart0.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/apb0/1.3.0/rtl/apb0.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/gpio0/1.8.0/rtl/gpio0.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl2apb0/1.2.0/rtl/ahbl2apb0.sv" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/pll0/1.9.1/rtl/pll0.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart_drive_en/1.8.0/rtl/uart_drive_en.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/sync_handshake/1.8.0/rtl/sync_handshake.v" 
"C:/Project/SoC_Dev/TPM_CPU/TPM_CPU/TPM_CPU_Top.v" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/ADC_IP/rtl/ADC_IP.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/timer/1.4.0/rtl/timer.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/ADC_rst/1.8.0/rtl/ADC_rst.v" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/aux_pll/rtl/aux_pll.v" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/DDR71_receiver.v" 
"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/rapiscan/ip/APB2Fabric/1.0.3/rtl/APB2Fabric.v" 
"C:/Project/SoC_Dev/TPM_CPU/source/TPM_CPU_Top_sim.v" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/adc_receiver.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/true_dp_ram.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/spi_master_bram.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/spi_master_top.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/apb_to_bram_bridge.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/adc_ip_wrapper.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/GDDR_SYNC.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/APB_spiltter.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/apb_to_reg_bridge.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/impl_1/register_dispenser.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/adc3544_serial_2wire_tx.vhd" 
"C:/Project/SoC_Dev/TPM_CPU/source/adc3544_serial_2wire_tb.vhd" 
-sv

-vopt.options
  -O0
  -suppress vopt-7033
  +acc+adc3544_serial_2wire_tb
  +acc+adc3544_serial_2wire_tx
  +acc+adc_receiver
  +acc+DDR71_receiver
  +acc+gddr_sync
-end

-gui
-top adc3544_serial_2wire_tb
-vsim.options
  -suppress vsim-7033,vsim-8630,3009,3389
  -t 1ps
-end

-do "view wave"
-do "do C:/Project/SoC_Dev/TPM_CPU/SOC_simulation/wave.do"
-do "run -all"
