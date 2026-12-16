--------------------------------------------------------------------------------
-- File        : adc3544_serial_2wire_tb.vhd
-- Description : Self-checking testbench instantiating TPM_CPU_Top
--               (C:\Project\SoC_Dev\TPM_CPU\TPM_CPU\TPM_CPU_Top.v) and
--               adc3544_serial_2wire_tx (adc3544_serial_2wire_tx.vhd).
--
--               Randomly generated 14-bit samples are serialized onto D11
--               (da0_i), D12 (da1_i), FCLK (fclk_i), and DCLK (dclk_in_i),
--               then read back from TPM_CPU_Top's internal `internal_data`
--               signal and verified.
--
-- Simulator   : Lattice Radiant / QuestaSim
--               (Compile TPM_CPU_Top_sim.v and adc3544_serial_2wire_tx.vhd
--               before this file. Uses standard IEEE VHDL-2002 libraries only;
--               TPM_CPU_Top_sim exposes TPM_CPU_Top's internal `internal_data`
--               signal without requiring modelsim_lib.)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity adc3544_serial_2wire_tb is
end entity adc3544_serial_2wire_tb;

architecture sim of adc3544_serial_2wire_tb is

    constant C_SYS_CLKI_PERIOD   : time    := 40.0 ns; -- 25.0 MHz reference clock to pll0
    constant C_NUM_SAMPLES_CHECK : integer := 64;
    constant C_HIST_DEPTH        : integer := 64;
    constant C_TIMEOUT           : time    := 1000 us;

    component TPM_CPU_Top_sim is
        port (
            sys_clki_i            : in    std_logic;
            dclk_in_i             : in    std_logic;
            fclk_i                : in    std_logic;
            da0_i                 : in    std_logic;
            da1_i                 : in    std_logic;
            adc_clk_p_o           : out   std_logic;
            dclk_o                : out   std_logic;
            adc_sen_o             : out   std_logic;
            dac_sen_o             : out   std_logic;
            adc_sclk_o            : out   std_logic;
            adc_sdio_io           : inout std_logic;
            F_sclk                : out   std_logic;
            F_CSn                 : out   std_logic;
            F_MOSI                : out   std_logic;
            F_MISO                : in    std_logic;
            ADC_CP2               : in    std_logic;
            ADC_CN2               : in    std_logic;
            ADC_CP8               : in    std_logic;
            ADC_CN8               : in    std_logic;
            led_o                 : out   std_logic_vector(0 downto 0);
            uart_rxd_00_i         : in    std_logic;
            uart_txd_00_o         : out   std_logic;
            uart_rxd_01_i         : in    std_logic;
            uart_txd_01_o         : out   std_logic;
            uart_drive            : inout std_logic_vector(0 downto 0);
            ADC_reset             : inout std_logic_vector(0 downto 0);
            internal_data_o       : out   std_logic_vector(13 downto 0);
            internal_data_valid_o : out   std_logic;
            internal_ready_o      : out   std_logic;
            internal_rx_clk_o     : out   std_logic;
            sim_done_i            : in    std_logic
        );
    end component TPM_CPU_Top_sim;

    component adc3544_serial_2wire_tx is
        generic (
            G_TPD_DCLK : time := 3.0 ns;
            G_TCD      : time := 0.10 ns
        );
        port (
            reset_i           : in  std_logic;
            clk_p_i           : in  std_logic;
            dclkin_i          : in  std_logic;
            sample_i          : in  std_logic_vector(13 downto 0);
            dclk_o            : out std_logic;
            fclk_o            : out std_logic;
            d11_da0_o         : out std_logic;
            d12_da1_o         : out std_logic;
            sample_sent_o     : out std_logic_vector(13 downto 0);
            sample_sent_stb_o : out std_logic
        );
    end component adc3544_serial_2wire_tx;

    -- Clocks and control
    signal sys_clki        : std_logic := '0';
    signal tb_adc_rst      : std_logic := '1';
    signal verify_done     : boolean   := false;
    signal timeout_done    : boolean   := false;
    signal sim_done        : boolean   := false;
    signal sim_done_sl     : std_logic := '0';

    -- Interconnect between TPM_CPU_Top and ADC3544 2-wire TX model
    signal fpga_adc_clk_p  : std_logic;
    signal fpga_dclk_out   : std_logic;
    signal tx_dclk         : std_logic;
    signal tx_fclk         : std_logic;
    signal tx_da0_d11      : std_logic;
    signal tx_da1_d12      : std_logic;

    -- Unused / bidirectional DUT pins
    signal adc_sdio_sig    : std_logic := 'Z';
    signal uart_drive_sig  : std_logic_vector(0 downto 0) := (others => 'Z');
    signal adc_reset_sig   : std_logic_vector(0 downto 0) := (others => 'Z');
    signal led_sig         : std_logic_vector(0 downto 0);

    -- Stimulus and TX monitor
    signal rand_sample        : std_logic_vector(13 downto 0) := (others => '0');
    signal tx_sample_sent     : std_logic_vector(13 downto 0);
    signal tx_sample_sent_stb : std_logic;

    -- Signals spied from inside TPM_CPU_Top (u_dut)
    signal internal_data_rb       : std_logic_vector(13 downto 0) := (others => '0');
    signal internal_data_valid_rb : std_logic := '0';
    signal internal_ready_rb      : std_logic := '0';
    signal internal_rx_clk_rb     : std_logic := '0';

    -- Scoreboard history buffer
    type t_hist_arr is array (0 to C_HIST_DEPTH - 1) of std_logic_vector(13 downto 0);
    signal tx_hist       : t_hist_arr := (others => (others => '0'));
    signal tx_hist_wr    : integer range 0 to C_HIST_DEPTH - 1 := 0;
    signal tx_hist_count : integer := 0;

    -- Hex formatting helper (VHDL-2002 compatible)
    function slv14_to_hex(v : std_logic_vector(13 downto 0)) return string is
        variable padded  : std_logic_vector(15 downto 0);
        variable nib     : std_logic_vector(3 downto 0);
        variable res     : string(1 to 4);
        constant hex_lut : string(1 to 16) := "0123456789ABCDEF";
    begin
        padded := "00" & v;
        for i in 0 to 3 loop
            nib := padded(15 - i * 4 downto 12 - i * 4);
            if (nib(0) /= '0' and nib(0) /= '1') or
               (nib(1) /= '0' and nib(1) /= '1') or
               (nib(2) /= '0' and nib(2) /= '1') or
               (nib(3) /= '0' and nib(3) /= '1') then
                res(i + 1) := 'X';
            else
                res(i + 1) := hex_lut(to_integer(unsigned(nib)) + 1);
            end if;
        end loop;
        return "0x" & res;
    end function slv14_to_hex;

begin

    -- Combine stop flags (single driver per unresolved boolean signal)
    sim_done    <= verify_done or timeout_done;
    sim_done_sl <= '1' when sim_done else '0';

    -- 25 MHz Reference Clock Generator
    p_sys_clk : process
    begin
        if not sim_done then
            sys_clki <= not sys_clki;
            wait for C_SYS_CLKI_PERIOD / 2;
        else
            wait;
        end if;
    end process p_sys_clk;

    -- Release ADC model reset shortly after simulation start
    p_rst : process
    begin
        tb_adc_rst <= '1';
        wait for 100 ns;
        tb_adc_rst <= '0';
        wait;
    end process p_rst;

    -- DUT wrapped with internal_data probe outputs from TPM_CPU_Top
    u_dut_wrap : TPM_CPU_Top_sim
        port map (
            sys_clki_i            => sys_clki,
            dclk_in_i             => tx_dclk,
            fclk_i                => tx_fclk,
            da0_i                 => tx_da0_d11,
            da1_i                 => tx_da1_d12,
            adc_clk_p_o           => fpga_adc_clk_p,
            dclk_o                => fpga_dclk_out,
            adc_sen_o             => open,
            dac_sen_o             => open,
            adc_sclk_o            => open,
            adc_sdio_io           => adc_sdio_sig,
            F_sclk                => open,
            F_CSn                 => open,
            F_MOSI                => open,
            F_MISO                => '1',
            ADC_CP2               => '0',
            ADC_CN2               => '0',
            ADC_CP8               => '0',
            ADC_CN8               => '0',
            led_o                 => led_sig,
            uart_rxd_00_i         => '1',
            uart_txd_00_o         => open,
            uart_rxd_01_i         => '1',
            uart_txd_01_o         => open,
            uart_drive            => uart_drive_sig,
            ADC_reset             => adc_reset_sig,
            internal_data_o       => internal_data_rb,
            internal_data_valid_o => internal_data_valid_rb,
            internal_ready_o      => internal_ready_rb,
            internal_rx_clk_o     => internal_rx_clk_rb,
            sim_done_i            => sim_done_sl
        );

    -- ADC3544 Serial CMOS 2-Wire Transmitter Model
    u_adc_tx : adc3544_serial_2wire_tx
        generic map (
            G_TPD_DCLK => 3.0 ns,
            G_TCD      => 0.10 ns
        )
        port map (
            reset_i           => tb_adc_rst,
            clk_p_i           => fpga_adc_clk_p,
            dclkin_i          => fpga_dclk_out,
            sample_i          => rand_sample,
            dclk_o            => tx_dclk,
            fclk_o            => tx_fclk,
            d11_da0_o         => tx_da0_d11,
            d12_da1_o         => tx_da1_d12,
            sample_sent_o     => tx_sample_sent,
            sample_sent_stb_o => tx_sample_sent_stb
        );

    -- Random 14-bit Sample Generator (updates on falling edge of ADC sample clock)
    p_rand_gen : process(fpga_adc_clk_p, tb_adc_rst)
        variable v_seed1 : positive := 16#13579#;
        variable v_seed2 : positive := 16#2468A#;
        variable v_rand  : real;
        variable v_val   : integer;
    begin
        if tb_adc_rst = '1' then
            rand_sample <= (others => '0');
        elsif falling_edge(fpga_adc_clk_p) then
            uniform(v_seed1, v_seed2, v_rand);
            v_val := integer(floor(v_rand * 16384.0));
            if v_val < 0 then
                v_val := 0;
            elsif v_val > 16383 then
                v_val := 16383;
            end if;
            rand_sample <= std_logic_vector(to_unsigned(v_val, 14));
        end if;
    end process p_rand_gen;

    -- Record each serialized 14-bit sample in the TX history buffer
    p_tx_history : process(tx_sample_sent_stb, tb_adc_rst)
    begin
        if tb_adc_rst = '1' then
            tx_hist       <= (others => (others => '0'));
            tx_hist_wr    <= 0;
            tx_hist_count <= 0;
        elsif rising_edge(tx_sample_sent_stb) then
            tx_hist(tx_hist_wr) <= tx_sample_sent;
            tx_hist_wr          <= (tx_hist_wr + 1) mod C_HIST_DEPTH;
            tx_hist_count       <= tx_hist_count + 1;
        end if;
    end process p_tx_history;

    -- Read back internal_data from TPM_CPU_Top and verify against TX history
    p_verify : process(internal_rx_clk_rb, tb_adc_rst)
        variable v_locked        : boolean := false;
        variable v_rd_idx        : integer range 0 to C_HIST_DEPTH - 1 := 0;
        variable v_valid_warmup  : integer := 0;
        variable v_search_idx    : integer range 0 to C_HIST_DEPTH - 1;
        variable v_found         : boolean;
        variable v_pass_cnt      : integer := 0;
        variable v_fail_cnt      : integer := 0;
        variable v_expected      : std_logic_vector(13 downto 0);
    begin
        if tb_adc_rst = '1' then
            verify_done    <= false;
            v_locked       := false;
            v_rd_idx       := 0;
            v_valid_warmup := 0;
            v_pass_cnt     := 0;
            v_fail_cnt     := 0;
        elsif rising_edge(internal_rx_clk_rb) and (not sim_done) then
            if internal_data_valid_rb = '1' then
                if not v_locked then
                    -- Skip first 2 valid cycles for pipeline settling, then locate TX alignment
                    if v_valid_warmup < 2 then
                        v_valid_warmup := v_valid_warmup + 1;
                    else
                        v_found := false;
                        for offset in 1 to 16 loop
                            if offset <= tx_hist_count then
                                v_search_idx := (tx_hist_wr - offset + C_HIST_DEPTH) mod C_HIST_DEPTH;
                                if tx_hist(v_search_idx) = internal_data_rb then
                                    v_rd_idx := (v_search_idx + 1) mod C_HIST_DEPTH;
                                    v_locked := true;
                                    v_found  := true;
                                    report "Scoreboard locked at TX offset -" & integer'image(offset) &
                                           " (first matched internal_data = " & slv14_to_hex(internal_data_rb) & ")"
                                        severity note;
                                    exit;
                                end if;
                            end if;
                        end loop;

                        if not v_found then
                            v_fail_cnt := v_fail_cnt + 1;
                            report "Mismatch before scoreboard lock: internal_data = " &
                                   slv14_to_hex(internal_data_rb) & " (latest TX = " &
                                   slv14_to_hex(tx_hist((tx_hist_wr - 1 + C_HIST_DEPTH) mod C_HIST_DEPTH)) & ")"
                                severity warning;
                            if v_fail_cnt >= 16 then
                                report "SIMULATION FAILED: Unable to match internal_data to transmitted 14-bit samples."
                                    severity error;
                                verify_done <= true;
                            end if;
                        end if;
                    end if;
                else
                    v_expected := tx_hist(v_rd_idx);
                    if internal_data_rb = v_expected then
                        v_pass_cnt := v_pass_cnt + 1;
                        report "Sample " & integer'image(v_pass_cnt) & " MATCH: internal_data = " &
                               slv14_to_hex(internal_data_rb)
                            severity note;
                    else
                        v_fail_cnt := v_fail_cnt + 1;
                        report "Sample MISMATCH: expected = " & slv14_to_hex(v_expected) &
                               ", internal_data = " & slv14_to_hex(internal_data_rb)
                            severity error;
                    end if;
                    v_rd_idx := (v_rd_idx + 1) mod C_HIST_DEPTH;

                    if (v_pass_cnt + v_fail_cnt) >= C_NUM_SAMPLES_CHECK then
                        report "Verification complete: PASS = " & integer'image(v_pass_cnt) &
                               ", FAIL = " & integer'image(v_fail_cnt)
                            severity note;
                        verify_done <= true;
                    end if;
                end if;
            end if;
        end if;
    end process p_verify;

    -- Watchdog timeout
    p_watchdog : process
    begin
        timeout_done <= false;
        wait for C_TIMEOUT;
        if not verify_done then
            report "SIMULATION TIMEOUT after " & time'image(C_TIMEOUT) &
                   " (internal_ready=" & std_logic'image(internal_ready_rb) &
                   ", internal_data_valid=" & std_logic'image(internal_data_valid_rb) & ")"
                severity error;
            timeout_done <= true;
        end if;
        wait;
    end process p_watchdog;

end architecture sim;
