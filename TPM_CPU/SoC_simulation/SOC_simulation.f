-L work
-reflib pmi_work
-reflib ovi_lifcl

"+incdir+.."

"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/cpu0/2.8.0/rtl/cpu0.sv" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/system0/2.4.0/rtl/system0.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart1/1.4.0/rtl/uart1.v" 
"../../build/propel/TPM_CPU/TPM_CPU/TPM_CPU.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl0/1.4.0/rtl/ahbl0.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart0/1.4.0/rtl/uart0.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/apb0/1.3.0/rtl/apb0.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/gpio0/1.8.1/rtl/gpio0.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl2apb0/1.2.0/rtl/ahbl2apb0.sv" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/pll0/1.9.1/rtl/pll0.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart_drive_en/1.8.1/rtl/uart_drive_en.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/sync_handshake/1.8.1/rtl/sync_handshake.v" 
"../TPM_CPU/TPM_CPU_Top.v" 
"../source/impl_1/ADC_IP/rtl/ADC_IP.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/timer/1.4.0/rtl/timer.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/ADC_rst/1.8.1/rtl/ADC_rst.v" 
"../source/impl_1/aux_pll/rtl/aux_pll.v" 
"../source/impl_1/DDR71_receiver.v" 
"../../build/propel/TPM_CPU/TPM_CPU/lib/rapiscan/ip/APB2Fabric/1.0.3/rtl/APB2Fabric.v" 
"../source/TPM_CPU_Top_sim.v" 
"../source/impl_1/adc_receiver.vhd" 
"../source/impl_1/true_dp_ram.vhd" 
"../source/impl_1/spi_master_bram.vhd" 
"../source/impl_1/spi_master_top.vhd" 
"../source/impl_1/apb_to_bram_bridge.vhd" 
"../source/impl_1/adc_ip_wrapper.vhd" 
"../source/impl_1/GDDR_SYNC.vhd" 
"../source/impl_1/APB_spiltter.vhd" 
"../source/impl_1/apb_to_reg_bridge.vhd" 
"../source/impl_1/register_dispenser.vhd" 
"../source/adc3544_serial_2wire_tx.vhd" 
"../source/adc3544_serial_2wire_tb.vhd" 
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
-do "do wave.do"
-do "run -all"
