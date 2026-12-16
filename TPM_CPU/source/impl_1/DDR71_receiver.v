/*******************************************************************************
    Custom DDR 7:1 Receiver Module for CrossLink-NX (LIFCL-17)
    Wraps aux_pll (with Internal Feedback), ECLKDIV, and IDDR71 primitives
*******************************************************************************/

module DDR71_receiver (
    input  wire        sync_clk_i,
    input  wire        sync_rst_i,
    input  wire [2:0]  data_i,       // data_i[0]=fclk, data_i[1]=da0, data_i[2]=da1
    input  wire        clk_i,        // dclk_i
    output wire [2:0]  data_cflag_o,
    output wire        clk_cflag_o,
    output wire [20:0] data_o,       // 21-bit raw packed parallel output vector
    output wire        ready_o,
    output wire        rx_clk_o,
    input  wire        rst_i,
    input  wire        update_i,     // Connected to ALIGNWD of IDDR71
    input  wire        pll_rstn_i,
    
    // Auxiliary PLL clock and lock status outputs
    output wire        clkos4_o,
    output wire        lock_o
);

    // Internal clock and control wires
    wire        clkop_sig;
    wire        clkos_sig;
    wire        clkos4_sig;
    wire        lock_sig;
    
    wire        eclk_sig;
    wire        sclk_sig;

    // Generic 7-bit parallel outputs from IDDR71 primitives (CH0, CH1, CH2)
    wire [6:0]  da0_par;
    wire [6:0]  da1_par;
    wire [6:0]  da2_par;

    // Tie-offs for unused flag outputs
    assign data_cflag_o = 3'b000;
    assign clk_cflag_o  = 1'b0;
    
    // Recovered parallel clock output (SCLK divided by 3.5)
    assign rx_clk_o     = sclk_sig;

    // Drive top-level auxiliary clock, lock status, and ready output
    assign clkos4_o     = clkos4_sig;
    assign lock_o       = lock_sig;

    // Pack raw parallel channels into 21-bit data_o vector matching alias slicing in adc_receiver
    assign data_o       = {da2_par, da1_par, da0_par};

    // =========================================================================
    // 1. Auxiliary PLL Instantiation (`aux_pll` with Internal Feedback)
    // =========================================================================
    aux_pll u_aux_pll (
        .clki_i      (clk_i),
        .rstn_i      (pll_rstn_i),
        .clkop_o     (clkop_sig),
        .clkos_o     (clkos_sig),
        .clkos4_o    (clkos4_sig),
        .lock_o      (lock_sig)
    );

    // =========================================================================
    // 2. ECLKSYNC Primitive for High-Speed Edge Clock Only
    // =========================================================================
    ECLKSYNC u_eclksync_hs (
        .ECLKIN  (clkos_sig),
        .STOP    (stop_sig),
        .ECLKOUT (eclk_sig)
    );

    // =========================================================================
    // 3. ECLKDIV Primitive ($\div 3.5$ for 7:1 DDR)
    // =========================================================================
    ECLKDIV #(.ECLK_DIV("3P5"))
	u_eclkdiv (
        .ECLKIN (eclk_sig),
        .DIVOUT (sclk_sig),
        .DIVRST (rst_i)
    );

    // =========================================================================
    // 4. Three Generic IDDR71 Primitives (CH0, CH1, CH2)
    // =========================================================================
    IDDR71 u_iddr_ch0 (
        .D       (data_i[0]),
        .ECLK    (eclk_sig),
        .SCLK    (sclk_sig),
        .RST     (ddr_reset_sig),
        .ALIGNWD (update_i),
        .Q0      (da0_par[0]),
        .Q1      (da0_par[1]),
        .Q2      (da0_par[2]),
        .Q3      (da0_par[3]),
        .Q4      (da0_par[4]),
        .Q5      (da0_par[5]),
        .Q6      (da0_par[6])
    );

    IDDR71 u_iddr_ch1 (
        .D       (data_i[1]),
        .ECLK    (eclk_sig),
        .SCLK    (sclk_sig),
        .RST     (ddr_reset_sig),
        .ALIGNWD (update_i),
        .Q0      (da1_par[0]),
        .Q1      (da1_par[1]),
        .Q2      (da1_par[2]),
        .Q3      (da1_par[3]),
        .Q4      (da1_par[4]),
        .Q5      (da1_par[5]),
        .Q6      (da1_par[6])
    );

    IDDR71 u_iddr_ch2 (
        .D       (data_i[2]),
        .ECLK    (eclk_sig),
        .SCLK    (sclk_sig),
        .RST     (ddr_reset_sig),
        .ALIGNWD (update_i),
        .Q0      (da2_par[0]),
        .Q1      (da2_par[1]),
        .Q2      (da2_par[2]),
        .Q3      (da2_par[3]),
        .Q4      (da2_par[4]),
        .Q5      (da2_par[5]),
        .Q6      (da2_par[6])
    );

    // =========================================================================
    // 5. GDDR_SYNC Controller Primitive
    // =========================================================================
    gddr_sync u_gddr_sync (
        .sync_clk_i  (sync_clk_i),
        .sync_rst_i  (sync_rst_i),
        .lock_i      (lock_sig),
        .ddr_reset_o (ddr_reset_sig),
        .stop_o      (stop_sig),
        .ready_o     (ready_o)
    );

endmodule