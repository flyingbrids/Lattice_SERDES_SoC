/*******************************************************************************
    Simulation-Only Wrapper for TPM_CPU_Top
    Exposes internal ADC receiver signals (internal_data, internal_data_valid,
    internal_ready, internal_rx_clk) to VHDL testbenches without requiring
    simulator-specific packages (modelsim_lib) or modifying synthesis ports.
*******************************************************************************/
`timescale 1ns/1ps

module TPM_CPU_Top_sim (
    input  wire        sys_clki_i,
    input  wire        dclk_in_i,
    input  wire        fclk_i,
    input  wire        da0_i,
    input  wire        da1_i,

    output wire        adc_clk_p_o,
    output wire        dclk_o,

    output wire        adc_sen_o,
    output wire        dac_sen_o,
    output wire        adc_sclk_o,
    inout  wire        adc_sdio_io,

    output wire        F_sclk,
    output wire        F_CSn,
    output wire        F_MOSI,
    input  wire        F_MISO,

    input  wire        ADC_CP2,
    input  wire        ADC_CN2,
    input  wire        ADC_CP8,
    input  wire        ADC_CN8,

    output wire [0:0]  led_o,
    input  wire        uart_rxd_00_i,
    output wire        uart_txd_00_o,
    input  wire        uart_rxd_01_i,
    output wire        uart_txd_01_o,
    inout  wire [0:0]  uart_drive,
    inout  wire [0:0]  ADC_reset,

    // Internal ADC receiver probe outputs from TPM_CPU_Top
    output wire [13:0] internal_data_o,
    output wire        internal_data_valid_o,
    output wire        internal_ready_o,
    output wire        internal_rx_clk_o,

    // Testbench stop control
    input  wire        sim_done_i
);

    // Global Set/Reset primitive required by LIFCL simulation models (GSR_INST.GSROUT)
    GSR GSR_INST (
        .GSR_N (1'b1),
        .CLK   (sys_clki_i)
    );

    TPM_CPU_Top u_dut (
        .sys_clki_i    (sys_clki_i),
        .dclk_in_i     (dclk_in_i),
        .fclk_i        (fclk_i),
        .da0_i         (da0_i),
        .da1_i         (da1_i),
        .adc_clk_p_o   (adc_clk_p_o),
        .dclk_o        (dclk_o),
        .adc_sen_o     (adc_sen_o),
        .dac_sen_o     (dac_sen_o),
        .adc_sclk_o    (adc_sclk_o),
        .adc_sdio_io   (adc_sdio_io),
        .F_sclk        (F_sclk),
        .F_CSn         (F_CSn),
        .F_MOSI        (F_MOSI),
        .F_MISO        (F_MISO),
        .ADC_CP2       (ADC_CP2),
        .ADC_CN2       (ADC_CN2),
        .ADC_CP8       (ADC_CP8),
        .ADC_CN8       (ADC_CN8),
        .led_o         (led_o),
        .uart_rxd_00_i (uart_rxd_00_i),
        .uart_txd_00_o (uart_txd_00_o),
        .uart_rxd_01_i (uart_rxd_01_i),
        .uart_txd_01_o (uart_txd_01_o),
        .uart_drive    (uart_drive),
        .ADC_reset     (ADC_reset)
    );

    assign internal_data_o       = u_dut.internal_data;
    assign internal_data_valid_o = u_dut.internal_data_valid;
    assign internal_ready_o      = u_dut.internal_ready;
    assign internal_rx_clk_o     = u_dut.internal_rx_clk;

    // Stop simulator cleanly when testbench raises sim_done
    always @(posedge sim_done_i) begin
        if (sim_done_i === 1'b1) begin
            $display("Simulation stopped at %0t (sim_done = 1).", $time);
            $stop;
        end
    end

endmodule
