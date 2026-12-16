/*******************************************************************************
    Top-Level Module: TPM_CPU_Top (Verilog)
    Target Device: LIFCL-1709SG72C
*******************************************************************************/
`include "TPM_CPU/build_timestamp.vh"

module TPM_CPU_Top (
    // System Clock Input (Pin 11)
    input  wire        sys_clki_i,     // Main reference clock input to the PLL (Pin 11)
    
    // ADC Serial Interface & Control Inputs (from ADC3544)
    input  wire        dclk_in_i,      // Bit clock from ADC dclk_out (Pin 36)
    input  wire        fclk_i,         // Frame clock serial input
    input  wire        da0_i,          // Data Channel 0 / D11 serial input (Pin 33)
    input  wire        da1_i,          // Data Channel 1 / D12 serial input (Pin 34)
    
    // Top-Level Outputs to ADC3544
    output wire        adc_clk_p_o,    // Differential ADC Sample Clock Positive (Pin 24)
    output wire        dclk_o,         // Mirrored dclk output to ADC (Pin 30) (driven by ddr_clk)		
            
    // Physical SPI Interface IOs (ADC, DAC, SPI Flash)
    output wire        adc_sen_o,      // ADC SPI Chip Select (Active Low) -> Pin 42
    output wire        dac_sen_o,      // DAC SPI Chip Select (Active Low) -> Pin 23
    output wire        adc_sclk_o,     // SPI Serial Clock -> Pin 44
    inout  wire        adc_sdio_io,    // SPI Serial Data I/O (ADC / Shared Bidirectional) -> Pin 31

    // Physical SPI Flash Memory IOs (4 separate lines)
    output wire        F_sclk,         // SPI Flash Clock -> Pin 59
    output wire        F_CSn,          // SPI Flash Chip Select (Active Low) -> Pin 56
    output wire        F_MOSI,         // SPI Flash Master Out Slave In -> Pin 57
    input  wire        F_MISO,         // SPI Flash Master In Slave Out -> Pin 51

    // Internal ADC Differential Inputs (ADC_Cx2 and ADC_Cx8)
    input  wire        ADC_CP2,
    input  wire        ADC_CN2,
    input  wire        ADC_CP8,
    input  wire        ADC_CN8,

    // CPU / System External IOs (LED, UART, UART Drive Control & ADC Reset)
    output wire [0:0]  led_o,          // LED output from CPU GPIO
    input  wire        uart_rxd_00_i,  // UART 0 RX
    output wire        uart_txd_00_o,  // UART 0 TX
    input  wire        uart_rxd_01_i,  // UART 1 RX
    output wire        uart_txd_01_o,  // UART 1 TX
    inout  wire [0:0]  uart_drive,     // UART Drive Enable / Control Interface
    inout  wire [0:0]  ADC_reset       // ADC Reset GPIO from CPU subsystem -> Pin 43
);

    // Internal clock & reset connections from TPM_CPU
    wire        sys_clk;
    wire        slow_clk;
    wire        ddr_clk;
    wire        rst_n;
    wire        sync_rst;
    wire        rst_i;

    // Internalized signals from adc_receiver
    (* synthesis, keep = 1 *) wire [13:0] internal_data;
    (* synthesis, keep = 1 *) wire        internal_data_valid;
    wire        internal_ready;
    wire        internal_rx_clk;
    wire        receiver_clkos;
    wire        receiver_lock;

    // -------------------------------------------------------------------------
    // Upstream APB Signals from TPM_CPU (APB2Fabric_inst_APB_M00) to apb_splitter
    // -------------------------------------------------------------------------
    wire        fab_apb_psel;
    wire        fab_apb_penable;
    wire        fab_apb_pwrite;
    wire [31:0] fab_apb_paddr;
    wire [31:0] fab_apb_pwdata;
    wire [31:0] fab_apb_prdata;
    wire        fab_apb_pready;
    wire        fab_apb_pslverr;

    // -------------------------------------------------------------------------
    // Downstream APB Interface 1: FPGA Register Interface (Wired to register_dispenser)
    // -------------------------------------------------------------------------
    wire        reg_apb_psel;
    wire        reg_apb_penable;
    wire        reg_apb_pwrite;
    wire [31:0] reg_apb_paddr;
    wire [31:0] reg_apb_pwdata;
    wire [31:0] reg_apb_prdata;
    wire        reg_apb_pready;
    wire        reg_apb_pslverr;

    // -------------------------------------------------------------------------
    // Downstream APB Interface 2: SPI BRAM Interface (Wired to spi_master_top)
    // -------------------------------------------------------------------------
    wire        spi_apb_psel;
    wire        spi_apb_penable;
    wire        spi_apb_pwrite;
    wire [31:0] spi_apb_paddr_full;
    wire [6:0]  spi_apb_paddr;      // 7-bit word address mapped to spi_master_top
    wire [31:0] spi_apb_pwdata;
    wire [31:0] spi_apb_prdata;
    wire        spi_apb_pready;
    wire        spi_apb_pslverr;

    // Truncate 32-bit APB byte address from splitter to 7-bit word address for SPI BRAM
    assign spi_apb_paddr = spi_apb_paddr_full[8:2];

    // -------------------------------------------------------------------------
    // Downstream APB Interface 3: Memory Stream Interface (Internal for now)
    // -------------------------------------------------------------------------
    (* synthesis, keep = 1 *) wire        stream_apb_psel;
    (* synthesis, keep = 1 *) wire        stream_apb_penable;
    (* synthesis, keep = 1 *) wire        stream_apb_pwrite;
    (* synthesis, keep = 1 *) wire [31:0] stream_apb_paddr;
    (* synthesis, keep = 1 *) wire [31:0] stream_apb_pwdata;
    (* synthesis, keep = 1 *) wire [31:0] stream_apb_prdata;
    (* synthesis, keep = 1 *) wire        stream_apb_pready;
    (* synthesis, keep = 1 *) wire        stream_apb_pslverr;

    // Tie-offs for internal Memory Stream APB interface
    assign stream_apb_prdata  = 32'h00000000;
    assign stream_apb_pready  = 1'b1;
    assign stream_apb_pslverr = 1'b0;

    // -------------------------------------------------------------------------
    // Internal Wires for SPI Master & ADC IP Wrapper
    // -------------------------------------------------------------------------
    wire [15:0] spi_byte_count_reg;
    wire [15:0] spi_control_reg_full;
    wire [15:0] spi_status_reg;
    wire [8:0]  spi_byte_count;
    wire [7:0]  spi_control_reg;
    wire        spi_start;
    wire        spi_busy;
    wire        spi_done;

    assign spi_byte_count  = spi_byte_count_reg[8:0];
    assign spi_control_reg = spi_control_reg_full[7:0];
    
    // Pack spi_busy (bit 0) and spi_done (bit 1) into 16-bit spi_status_reg
    assign spi_status_reg  = {14'b0, spi_done, spi_busy};

    (* synthesis, keep = 1 *) wire [15:0] adc_control_reg;
    (* synthesis, keep = 1 *) wire [15:0] adc_status_reg;
    (* synthesis, keep = 1 *) wire [15:0] adc0_result; // Wired to hv_feedback_i
    (* synthesis, keep = 1 *) wire [15:0] adc1_result; // Wired to temperature_i

    // -------------------------------------------------------------------------
    // Internal Wires for Remaining Register Dispenser Ports (Kept internal)
    // -------------------------------------------------------------------------
    (* synthesis, keep = 1 *) wire [15:0] reg_rst_hist;
    (* synthesis, keep = 1 *) wire [15:0] reg_start_hist;
    (* synthesis, keep = 1 *) wire [15:0] reg_stop_hist;
    (* synthesis, keep = 1 *) wire [15:0] reg_lld;
    (* synthesis, keep = 1 *) wire [15:0] reg_uld;
    (* synthesis, keep = 1 *) wire [15:0] reg_threshold;
    (* synthesis, keep = 1 *) wire [15:0] reg_hv;
    (* synthesis, keep = 1 *) wire [15:0] reg_gain;
    (* synthesis, keep = 1 *) wire [15:0] reg_hist;
    (* synthesis, keep = 1 *) wire [15:0] reg_mode;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone1;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone2;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone3;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone_set;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone4;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone5;
    (* synthesis, keep = 1 *) wire [15:0] reg_zone6;
    (* synthesis, keep = 1 *) wire [15:0] reg_pz;
    (* synthesis, keep = 1 *) wire [15:0] reg_a_low;
    (* synthesis, keep = 1 *) wire [15:0] reg_a_high;
    (* synthesis, keep = 1 *) wire [15:0] reg_b_low;
    (* synthesis, keep = 1 *) wire [15:0] reg_b_high;
    (* synthesis, keep = 1 *) wire [15:0] reg_c;
    (* synthesis, keep = 1 *) wire [15:0] reg_d;
    (* synthesis, keep = 1 *) wire [15:0] reg_initial_gain;
    (* synthesis, keep = 1 *) wire [15:0] reg_gain_stab;
    (* synthesis, keep = 1 *) wire [15:0] reg_gate_width;
    (* synthesis, keep = 1 *) wire        reg_rst_hist_stb;
    (* synthesis, keep = 1 *) wire        reg_start_hist_stb;
    (* synthesis, keep = 1 *) wire        reg_stop_hist_stb;

    // Tie sync_rst and rst_i together as inverted rst_n
    assign sync_rst = ~rst_n;
    assign rst_i    = ~rst_n;

    // =========================================================================
    // 1. Instantiate TPM_CPU (SoC Subsystem with single APB2Fabric interface)
    // =========================================================================
    TPM_CPU u_tpm_cpu (
        .LED                                           (led_o),
        .ADC_reset                                     (ADC_reset),
        .uart_drive                                    (uart_drive),
        .handshake                                     (),
        .clk_i                                         (sys_clki_i),
        .rst_n                                         (rst_n),
        .slow_clk                                      (slow_clk),
        .sys_clk                                       (sys_clk),
        .ddr_clk                                       (ddr_clk),
        .uart_rxd_00_i                                 (uart_rxd_00_i),
        .uart_rxd_01_i                                 (uart_rxd_01_i),
        .uart_txd_00_o                                 (uart_txd_00_o),
        .uart_txd_01_o                                 (uart_txd_01_o),

        // Single APB2Fabric Master Interface Connections
        .APB2Fabric_inst_APB_M00_paddr_slv_o_portbus   (fab_apb_paddr),
        .APB2Fabric_inst_APB_M00_pwdata_slv_o_portbus  (fab_apb_pwdata),
        .APB2Fabric_inst_APB_M00_prdata_slv_i_portbus  (fab_apb_prdata),
        .APB2Fabric_inst_APB_M00_penable_slv_o_port    (fab_apb_penable),
        .APB2Fabric_inst_APB_M00_pselx_slv_o_port      (fab_apb_psel),
        .APB2Fabric_inst_APB_M00_pwrite_slv_o_port     (fab_apb_pwrite),
        .APB2Fabric_inst_APB_M00_pready_slv_i_port     (fab_apb_pready),
        .APB2Fabric_inst_APB_M00_pslverr_slv_i_port    (fab_apb_pslverr)
    );

    // =========================================================================
    // 2. Instantiate APB Splitter Module (VHDL)
    // =========================================================================
    (* synthesis, keep = 1 *)
    apb_splitter u_apb_splitter (
        // Upstream APB from TPM_CPU (clocked by sys_clk, reset by rst_n)
        .pclk_i           (sys_clk),
        .presetn_i        (rst_n),
        .psel_i           (fab_apb_psel),
        .penable_i        (fab_apb_penable),
        .pwrite_i         (fab_apb_pwrite),
        .paddr_i          (fab_apb_paddr),
        .pwdata_i         (fab_apb_pwdata),
        .prdata_o         (fab_apb_prdata),
        .pready_o         (fab_apb_pready),
        .pslverr_o        (fab_apb_pslverr),

        // Downstream 1: FPGA Register Interface (Wired to u_register_dispenser)
        .reg_psel_o       (reg_apb_psel),
        .reg_penable_o    (reg_apb_penable),
        .reg_pwrite_o     (reg_apb_pwrite),
        .reg_paddr_o      (reg_apb_paddr),
        .reg_pwdata_o     (reg_apb_pwdata),
        .reg_prdata_i     (reg_apb_prdata),
        .reg_pready_i     (reg_apb_pready),
        .reg_pslverr_i    (reg_apb_pslverr),

        // Downstream 2: SPI BRAM Interface (Wired to u_spi_master_top)
        .spi_psel_o       (spi_apb_psel),
        .spi_penable_o    (spi_apb_penable),
        .spi_pwrite_o     (spi_apb_pwrite),
        .spi_paddr_o      (spi_apb_paddr_full),
        .spi_pwdata_o     (spi_apb_pwdata),
        .spi_prdata_i     (spi_apb_prdata),
        .spi_pready_i     (spi_apb_pready),
        .spi_pslverr_i    (spi_apb_pslverr),

        // Downstream 3: Memory Stream Interface (Internal)
        .stream_psel_o    (stream_apb_psel),
        .stream_penable_o (stream_apb_penable),
        .stream_pwrite_o  (stream_apb_pwrite),
        .stream_paddr_o   (stream_apb_paddr),
        .stream_pwdata_o  (stream_apb_pwdata),
        .stream_prdata_i  (stream_apb_prdata),
        .stream_pready_i  (stream_apb_pready),
        .stream_pslverr_i (stream_apb_pslverr)
    );

    // =========================================================================
    // 3. Instantiate Register Dispenser Module (VHDL)
    // =========================================================================
    (* synthesis, keep = 1 *)
    register_dispenser u_register_dispenser (
        // APB Slave Interface
        .pclk_i            (sys_clk),
        .presetn_i         (rst_n),
        .psel_i            (reg_apb_psel),
        .penable_i         (reg_apb_penable),
        .pwrite_i          (reg_apb_pwrite),
        .paddr_i           (reg_apb_paddr),
        .pwdata_i          (reg_apb_pwdata),
        .prdata_o          (reg_apb_prdata),
        .pready_o          (reg_apb_pready),
        .pslverr_o         (reg_apb_pslverr),

        // Read-Only (RO) Register Inputs
        .version_i         (`BUILD_TIMESTAMP),
        .serial_i          (16'h0000),
        .type_i            (16'h0000),
        .roi_i             (16'h0000),
        .dead_low_i        (16'h0000),
        .dead_high_i       (16'h0000),
        .live_low_i        (16'h0000),
        .live_high_i       (16'h0000),
        .real_low_i        (16'h0000),
        .real_high_i       (16'h0000),
        .hv_feedback_i     (adc0_result),       // Wired from adc0_result
        .sdi_low_i         (16'h0000),
        .sdi_high_i        (16'h0000),
        .adc_status_i      (adc_status_reg),    // Wired from adc_status_reg
        .temperature_i     (adc1_result),       // Wired from adc1_result
        .spi_status_i      (spi_status_reg),    // Wraps spi_busy (bit 0) and spi_done (bit 1)

        // Read/Write (R/W) & Command Register Outputs
        .rst_hist_o        (reg_rst_hist),
        .start_hist_o      (reg_start_hist),
        .stop_hist_o       (reg_stop_hist),
        .lld_o             (reg_lld),
        .uld_o             (reg_uld),
        .threshold_o       (reg_threshold),
        .hv_o              (reg_hv),
        .gain_o            (reg_gain),
        .hist_o            (reg_hist),
        .mode_o            (reg_mode),
        .zone1_o           (reg_zone1),
        .zone2_o           (reg_zone2),
        .zone3_o           (reg_zone3),
        .zone_set_o        (reg_zone_set),
        .zone4_o           (reg_zone4),
        .zone5_o           (reg_zone5),
        .zone6_o           (reg_zone6),
        .pz_o              (reg_pz),
        .a_low_o           (reg_a_low),
        .a_high_o          (reg_a_high),
        .b_low_o           (reg_b_low),
        .b_high_o          (reg_b_high),
        .c_o               (reg_c),
        .d_o               (reg_d),
        .initial_gain_o    (reg_initial_gain),
        .gain_stab_o       (reg_gain_stab),
        .gate_width_o      (reg_gate_width),
        .adc_control_o     (adc_control_reg),      // Drives adc_ip_wrapper control_reg_i
        .spi_byte_count_o  (spi_byte_count_reg),   // Drives spi_byte_count[8:0]
        .spi_control_reg_o (spi_control_reg_full), // Drives spi_control_reg[7:0]

        // Write Strobe Triggers
        .rst_hist_stb_o    (reg_rst_hist_stb),
        .start_hist_stb_o  (reg_start_hist_stb),
        .stop_hist_stb_o   (reg_stop_hist_stb),
        .spi_ctrl_wr_stb_o (spi_start)             // Pulses spi_start when SPI_CONTROL_REG is written
    );

    // Drive differential sample clock output for ADC3544 (Pin 24) using sys_clk
    assign adc_clk_p_o = sys_clk;

    // Drive dclk output to Pin 30 using ddr_clk from TPM_CPU PLL output
    assign dclk_o      = ddr_clk;

    // =========================================================================
    // 4. Instantiate SPI Master Top Module (VHDL)
    // =========================================================================
    (* synthesis, keep = 1 *)
    spi_master_top u_spi_master_top (
        .clk_i         (slow_clk),
        .rst_i         (sync_rst),
        .byte_count_i  (spi_byte_count),
        .control_reg_i (spi_control_reg),
        .start_i       (spi_start),
        .busy_o        (spi_busy),
        .done_o        (spi_done),
        .adc_sen_o     (adc_sen_o),
        .dac_sen_o     (dac_sen_o),
        .adc_sclk_o    (adc_sclk_o),
        .adc_sdio_io   (adc_sdio_io),
        .F_sclk        (F_sclk),
        .F_CSn         (F_CSn),
        .F_MOSI        (F_MOSI),
        .F_MISO        (F_MISO),
        .apb_pclk_i    (sys_clk),
        .apb_presetn_i (rst_n),
        .apb_psel_i    (spi_apb_psel),
        .apb_penable_i (spi_apb_penable),
        .apb_pwrite_i  (spi_apb_pwrite),
        .apb_paddr_i   (spi_apb_paddr),
        .apb_pwdata_i  (spi_apb_pwdata),
        .apb_prdata_o  (spi_apb_prdata),
        .apb_pready_o  (spi_apb_pready),
        .apb_pslverr_o (spi_apb_pslverr)
    );

    // =========================================================================
    // 5. Instantiate ADC IP Wrapper (VHDL)
    // =========================================================================
    (* synthesis, keep = 1 *)
    adc_ip_wrapper u_adc_ip_wrapper (
        .clk_i         (receiver_clkos),
        .fab_clk_i     (sys_clk),
        .adc_resetn_i  (receiver_lock),
        .control_reg_i (adc_control_reg),
        .status_reg_o  (adc_status_reg),
        .adc0_result_o (adc0_result),
        .adc1_result_o (adc1_result),
        .ADC_CP2       (ADC_CP2),
        .ADC_CN2       (ADC_CN2),
        .ADC_CP8       (ADC_CP8),
        .ADC_CN8       (ADC_CN8)
    );

    // =========================================================================
    // 6. Instantiate ADC Receiver Module (VHDL)
    // =========================================================================
    (* synthesis, keep = 1 *)
    adc_receiver u_adc_receiver (
        .sync_clk_i    (slow_clk),
        .sync_rst_i    (sync_rst),
        .rst_i         (rst_i),
        .pll_rstn_i    (rst_n),
        .dclk_i        (dclk_in_i),
        .fclk_i        (fclk_i),
        .da0_i         (da0_i),
        .da1_i         (da1_i),
        .data_o        (internal_data),
        .data_valid_o  (internal_data_valid),
        .ready_o       (internal_ready),
        .rx_clk_o      (internal_rx_clk),
        .clkos_o       (receiver_clkos),
        .lock_o        (receiver_lock)
    );

endmodule