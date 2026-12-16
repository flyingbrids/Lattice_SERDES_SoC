lappend auto_path "C:/lscc/radiant/2025.2/scripts/tcl/simulation"
package require simulation_generation
set ::bali::simulation::Para(DEVICEPM) {je5d00}
set ::bali::simulation::Para(DEVICEFAMILYNAME) {LIFCL}
set ::bali::simulation::Para(PROJECT) {SOC_simulation}
set ::bali::simulation::Para(MDOFILE) {}
set ::bali::simulation::Para(PROJECTPATH) {C:/Project/SoC_Dev/TPM_CPU/SOC_simulation}
set ::bali::simulation::Para(FILELIST) {"C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/cpu0/2.8.0/rtl/cpu0.sv" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/system0/2.4.0/rtl/system0.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart1/1.4.0/rtl/uart1.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/TPM_CPU.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl0/1.4.0/rtl/ahbl0.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart0/1.4.0/rtl/uart0.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/apb0/1.3.0/rtl/apb0.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/gpio0/1.8.0/rtl/gpio0.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl2apb0/1.2.0/rtl/ahbl2apb0.sv" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/pll0/1.9.1/rtl/pll0.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart_drive_en/1.8.0/rtl/uart_drive_en.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/sync_handshake/1.8.0/rtl/sync_handshake.v" "C:/Project/SoC_Dev/TPM_CPU/TPM_CPU/TPM_CPU_Top.v" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/ADC_IP/rtl/ADC_IP.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/timer/1.4.0/rtl/timer.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/ADC_rst/1.8.0/rtl/ADC_rst.v" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/aux_pll/rtl/aux_pll.v" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/DDR71_receiver.v" "C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/rapiscan/ip/APB2Fabric/1.0.3/rtl/APB2Fabric.v" "C:/Project/SoC_Dev/TPM_CPU/source/TPM_CPU_Top_sim.v" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/adc_receiver.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/true_dp_ram.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/spi_master_bram.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/spi_master_top.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/apb_to_bram_bridge.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/adc_ip_wrapper.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/GDDR_SYNC.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/APB_spiltter.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/apb_to_reg_bridge.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/impl_1/register_dispenser.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/adc3544_serial_2wire_tx.vhd" "C:/Project/SoC_Dev/TPM_CPU/source/adc3544_serial_2wire_tb.vhd" }
set ::bali::simulation::Para(GLBINCLIST) {"C:/Project/SoC_Dev/TPM_CPU"}
set ::bali::simulation::Para(INCLIST) {"none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none" "none"}
set ::bali::simulation::Para(WORKLIBLIST) {"work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" "work" }
set ::bali::simulation::Para(COMPLIST) {"VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VERILOG" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" "VHDL" }
set ::bali::simulation::Para(LANGSTDLIST) {"System Verilog" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "System Verilog" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "Verilog 2001" "" "" "" "" "" "" "" "" "" "" "" "" }
set ::bali::simulation::Para(SIMLIBLIST) {pmi_work ovi_lifcl}
set ::bali::simulation::Para(MACROLIST) {}
set ::bali::simulation::Para(SIMULATIONTOPMODULE) {adc3544_serial_2wire_tb}
set ::bali::simulation::Para(SIMULATIONINSTANCE) {}
set ::bali::simulation::Para(LANGUAGE) {VHDL}
set ::bali::simulation::Para(SDFPATH)  {}
set ::bali::simulation::Para(INSTALLATIONPATH) {C:/lscc/radiant/2025.2}
set ::bali::simulation::Para(MEMPATH) {C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/ADC_rst/1.8.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/cpu0/2.8.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/gpio0/1.8.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/sync_handshake/1.8.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/system0/2.4.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/timer/1.4.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart0/1.4.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart1/1.4.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/ip/uart_drive_en/1.8.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl0/1.4.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/ahbl2apb0/1.2.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/apb0/1.3.0;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/latticesemi.com/module/pll0/1.9.1;C:/Project/SoC_Dev/build/propel/TPM_CPU/TPM_CPU/lib/rapiscan/ip/APB2Fabric/1.0.3;C:/Project/SoC_Dev/TPM_CPU/source/impl_1/ADC_IP;C:/Project/SoC_Dev/TPM_CPU/source/impl_1/aux_pll;C:/Project/SoC_Dev/TPM_CPU/.}
set ::bali::simulation::Para(UDOLIST) {}
set ::bali::simulation::Para(ADDTOPLEVELSIGNALSTOWAVEFORM)  {1}
set ::bali::simulation::Para(RUNSIMULATION)  {1}
set ::bali::simulation::Para(SIMULATIONTIME)  {0}
set ::bali::simulation::Para(SIMULATIONTIMEUNIT)  {ns}
set ::bali::simulation::Para(SIMULATION_RESOLUTION)  {default}
set ::bali::simulation::Para(NOGUI) {0}
set ::bali::simulation::Para(ISRTL)  {1}
set ::bali::simulation::Para(ISQRUNCLEAN)  {1}
set ::bali::simulation::Para(HDLPARAMETERS) {}
set ::bali::simulation::Para(AUTOORDER)  {1}
set ::bali::simulation::Para(PERMISSIVE)  {0}
set ::bali::simulation::Para(OPTIMIZATION_DEBUG)  {1}
::bali::simulation::QuestaSim_Q_Run
