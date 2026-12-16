--------------------------------------------------------------------------------
-- File        : adc3544_serial_2wire_tx.vhd
-- Description : Behavioral VHDL model of the TI ADC3544 Serial CMOS 2-Wire
--               Transmitter (14-bit, default bit mapper, Figure 7-3, page 18
--               of SBASA45).
--
--               - Captures 14-bit parallel sample on rising edge of clk_p_i
--                 with 2-sampling-clock-cycle ADC latency (Table 6.8, page 10).
--               - Forwards dclkin_i (3.5 * Fs) to dclk_o with G_TPD_DCLK.
--               - Serializes MSB-first in 2-wire DDR format on both edges of
--                 DCLK with G_TCD output delay:
--                   * fclk_o    : Fs/2 frame clock ('1' on even frames starting
--                                 on DCLK falling edge, '0' on odd frames
--                                 starting on DCLK rising edge)
--                   * d12_da1_o : Lane 1 (D12 / da1_i) -> D13,D11,D9,D7,D5,D3,D1
--                   * d11_da0_o : Lane 0 (D11 / da0_i) -> D12,D10,D8,D6,D4,D2,D0
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adc3544_serial_2wire_tx is
    generic (
        -- Table 6.8 (Page 11): tPD internal path delay from DCLKIN to DCLK
        G_TPD_DCLK : time := 3.0 ns;
        -- Table 6.8 (Page 11): tCD (DCLK edge to output data delay, nom ~0.10 ns)
        G_TCD      : time := 0.10 ns
    );
    port (
        reset_i           : in  std_logic;
        clk_p_i           : in  std_logic; -- Sampling Clock (125 MHz)
        dclkin_i          : in  std_logic; -- DCLKIN (D3) = 3.5 * Fs (437.5 MHz)
        sample_i          : in  std_logic_vector(13 downto 0);

        dclk_o            : out std_logic; -- DCLK to FPGA dclk_in_i (437.5 MHz)
        fclk_o            : out std_logic; -- FCLK to FPGA fclk_i (Fs/2 = 62.5 MHz)
        d11_da0_o         : out std_logic; -- D11 (Lane 0 / da0_i): D12,D10,D8,D6,D4,D2,D0
        d12_da1_o         : out std_logic; -- D12 (Lane 1 / da1_i): D13,D11,D9,D7,D5,D3,D1

        -- Monitor outputs for testbench scoreboard
        sample_sent_o     : out std_logic_vector(13 downto 0);
        sample_sent_stb_o : out std_logic
    );
end entity adc3544_serial_2wire_tx;

architecture behavioral of adc3544_serial_2wire_tx is

    constant C_BUF_DEPTH : integer := 8;
    type t_sample_buf is array (0 to C_BUF_DEPTH - 1) of std_logic_vector(13 downto 0);

    signal ring_buf      : t_sample_buf := (others => (others => '0'));
    signal wr_ptr        : integer range 0 to C_BUF_DEPTH - 1 := 0;
    signal rd_ptr        : integer range 0 to C_BUF_DEPTH - 1 := 0;
    signal sample_count  : integer range 0 to C_BUF_DEPTH := 0;

    signal dclk_int      : std_logic := '0';
    signal tx_started    : std_logic := '0';
    signal bit_idx       : integer range 0 to 6 := 0;
    signal active_sample : std_logic_vector(13 downto 0) := (others => '0');

    signal fclk_reg      : std_logic := '0';
    signal d11_reg       : std_logic := '0';
    signal d12_reg       : std_logic := '0';

begin

    -- Forward DCLKIN to DCLK with propagation delay
    dclk_int <= transport dclkin_i after G_TPD_DCLK;
    dclk_o   <= dclk_int;

    -- Latch 14-bit parallel sample on each rising edge of Sampling Clock
    p_sample_capture : process(clk_p_i, reset_i)
    begin
        if reset_i = '1' then
            ring_buf     <= (others => (others => '0'));
            wr_ptr       <= 0;
            sample_count <= 0;
        elsif rising_edge(clk_p_i) then
            ring_buf(wr_ptr) <= sample_i;
            wr_ptr           <= (wr_ptr + 1) mod C_BUF_DEPTH;
            if sample_count < C_BUF_DEPTH then
                sample_count <= sample_count + 1;
            end if;
        end if;
    end process p_sample_capture;

    -- Serialize 14-bit sample in 2-wire DDR format on both edges of DCLK
    -- Figure 7-3 (Page 18):
    --   - 2-clock-cycle ADC latency (Sample N-2 appears while Sample N is sampled)
    --   - FCLK = '1' for even frames (starting on DCLK falling edge),
    --     FCLK = '0' for odd frames (starting on DCLK rising edge)
    --   - D12 (da1) carries odd bits  MSB-first: D13, D11, D9, D7, D5, D3, D1
    --   - D11 (da0) carries even bits MSB-first: D12, D10, D8, D6, D4, D2, D0
    p_ddr_serialize : process(dclk_int, reset_i)
        variable v_sample : std_logic_vector(13 downto 0);
    begin
        if reset_i = '1' then
            tx_started        <= '0';
            bit_idx           <= 0;
            rd_ptr            <= 0;
            active_sample     <= (others => '0');
            sample_sent_o     <= (others => '0');
            sample_sent_stb_o <= '0';
            fclk_reg          <= '0';
            d12_reg           <= '0';
            d11_reg           <= '0';
        elsif rising_edge(dclk_int) or falling_edge(dclk_int) then
            if tx_started = '0' then
                -- Wait for 2-clock-cycle pipeline latency and align frame 0 to DCLK falling edge
                if (sample_count >= 2) and falling_edge(dclk_int) then
                    v_sample          := ring_buf(rd_ptr);
                    tx_started        <= '1';
                    active_sample     <= v_sample;
                    sample_sent_o     <= v_sample;
                    sample_sent_stb_o <= '1';
                    fclk_reg          <= '1';
                    d12_reg           <= v_sample(13);
                    d11_reg           <= v_sample(12);
                    bit_idx           <= 1;
                    rd_ptr            <= (rd_ptr + 1) mod C_BUF_DEPTH;
                else
                    sample_sent_stb_o <= '0';
                end if;
            else
                case bit_idx is
                    when 0 =>
                        v_sample          := ring_buf(rd_ptr);
                        active_sample     <= v_sample;
                        sample_sent_o     <= v_sample;
                        sample_sent_stb_o <= '1';
                        fclk_reg          <= not fclk_reg;
                        d12_reg           <= v_sample(13);
                        d11_reg           <= v_sample(12);
                        bit_idx           <= 1;
                        rd_ptr            <= (rd_ptr + 1) mod C_BUF_DEPTH;

                    when 1 =>
                        sample_sent_stb_o <= '0';
                        d12_reg           <= active_sample(11);
                        d11_reg           <= active_sample(10);
                        bit_idx           <= 2;

                    when 2 =>
                        sample_sent_stb_o <= '0';
                        d12_reg           <= active_sample(9);
                        d11_reg           <= active_sample(8);
                        bit_idx           <= 3;

                    when 3 =>
                        sample_sent_stb_o <= '0';
                        d12_reg           <= active_sample(7);
                        d11_reg           <= active_sample(6);
                        bit_idx           <= 4;

                    when 4 =>
                        sample_sent_stb_o <= '0';
                        d12_reg           <= active_sample(5);
                        d11_reg           <= active_sample(4);
                        bit_idx           <= 5;

                    when 5 =>
                        sample_sent_stb_o <= '0';
                        d12_reg           <= active_sample(3);
                        d11_reg           <= active_sample(2);
                        bit_idx           <= 6;

                    when 6 =>
                        sample_sent_stb_o <= '0';
                        d12_reg           <= active_sample(1);
                        d11_reg           <= active_sample(0);
                        bit_idx           <= 0;
                end case;
            end if;
        end if;
    end process p_ddr_serialize;

    -- Apply tCD output delay relative to DCLK edges
    fclk_o    <= transport fclk_reg after G_TCD;
    d12_da1_o <= transport d12_reg  after G_TCD;
    d11_da0_o <= transport d11_reg  after G_TCD;

end architecture behavioral;
