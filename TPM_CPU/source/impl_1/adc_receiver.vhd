library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adc_receiver is
    port (
        -- System & Control Clocks / Resets
        sync_clk_i     : in  std_logic;                     -- Free-running low frequency clock for IP start-up
        sync_rst_i     : in  std_logic;                     -- Synchronous reset
        rst_i          : in  std_logic;                     -- Asynchronous/synchronous reset for GDDR logic
        pll_rstn_i     : in  std_logic;                     -- PLL active-low reset
        
        -- ADC Serial Interface Inputs (Connected to ADC3544)
        dclk_i         : in  std_logic;                     -- Bit clock (dclk_out from ADC) -> connected to clk_i
        fclk_i         : in  std_logic;                     -- Frame clock -> connected to data_i(0)
        da0_i          : in  std_logic;                     -- Data Channel 0 (D11) -> connected to data_i(1)
        da1_i          : in  std_logic;                     -- Data Channel 1 (D12) -> connected to data_i(2)
        
        -- Parallel Receiver & Stream Outputs to Subsequent Processing
        data_o         : out std_logic_vector(13 downto 0); -- Reconstructed 14-bit parallel sample [D13:D0]
        data_valid_o   : out std_logic;                     -- Strobe pulse indicating valid data on data_o
        ready_o        : out std_logic;                     -- IP alignment / ready status
        rx_clk_o       : out std_logic;                     -- Recovered parallel clock output
        
        -- Brought out auxiliary PLL clock and lock status outputs
        clkos_o        : out std_logic;
        lock_o         : out std_logic
    );
end entity adc_receiver;

architecture rtl of adc_receiver is

    -- Component declaration for the custom DDR71_receiver module
    component DDR71_receiver is
        port (
            sync_clk_i    : in  std_logic;
            sync_rst_i    : in  std_logic;
            data_i        : in  std_logic_vector(2 downto 0);
            clk_i         : in  std_logic;
            data_cflag_o  : out std_logic_vector(2 downto 0);
            clk_cflag_o   : out std_logic;
            data_o        : out std_logic_vector(20 downto 0);
            ready_o       : out std_logic;
            rx_clk_o      : out std_logic;
            rst_i         : in  std_logic;
            update_i      : in  std_logic;
            pll_rstn_i    : in  std_logic;
            clkos4_o      : out std_logic;
            lock_o        : out std_logic
        );
    end component;

    -- Internal signals
    signal data_i_sig     : std_logic_vector(2 downto 0);
    signal data_o_raw     : std_logic_vector(20 downto 0);
    signal ready_sig      : std_logic;
    signal update_i_sig   : std_logic;
    signal rx_clk_int     : std_logic;
    signal clkos4_sig     : std_logic;
    signal lock_sig       : std_logic;
    
    -- Alignment controller signals
    type align_state_type is (ST_IDLE, ST_WAIT_READY, ST_CHECK_ALIGN, ST_PULSE_UPDATE, ST_LOCKED);
    signal align_state    : align_state_type := ST_IDLE;
    signal align_timer    : unsigned(7 downto 0) := (others => '0');
    
    -- Capture & Strobe signals
    signal data_captured  : std_logic_vector(13 downto 0);
    signal valid_strobe   : std_logic;

    -- Slices from raw deserialized output
    alias fclk_par        : std_logic_vector(6 downto 0) is data_o_raw(6 downto 0);
    alias da0_par         : std_logic_vector(6 downto 0) is data_o_raw(13 downto 7);
    alias da1_par         : std_logic_vector(6 downto 0) is data_o_raw(20 downto 14);

begin

    -- Map inputs per your exact pin specification:
    data_i_sig(0) <= fclk_i;
    data_i_sig(1) <= da0_i;
    data_i_sig(2) <= da1_i;

    -- Instantiate the custom DDR71_receiver module
    u_ddr71_receiver : DDR71_receiver
        port map (
            sync_clk_i   => sync_clk_i,
            sync_rst_i   => sync_rst_i,
            data_i       => data_i_sig,
            clk_i        => dclk_i,
            data_cflag_o => open,
            clk_cflag_o  => open,
            data_o       => data_o_raw,
            ready_o      => ready_sig,
            rx_clk_o     => rx_clk_int,
            rst_i        => rst_i,
            update_i     => update_i_sig,
            pll_rstn_i   => pll_rstn_i,
            clkos4_o     => clkos4_sig,
            lock_o       => lock_sig
        );

    -- Drive top-level outputs
    rx_clk_o <= rx_clk_int;
    ready_o  <= ready_sig;
    clkos_o  <= clkos4_sig;
    lock_o   <= lock_sig;

    -- FCLK Pattern Alignment & update_i Pulse Generator State Machine
    process(rx_clk_int, sync_rst_i)
    begin
        if sync_rst_i = '1' then
            align_state  <= ST_IDLE;
            update_i_sig <= '0';
            align_timer  <= (others => '0');
        elsif rising_edge(rx_clk_int) then
            case align_state is
                when ST_IDLE =>
                    update_i_sig <= '0';
                    if ready_sig = '1' then
                        align_state <= ST_CHECK_ALIGN;
                    end if;

                when ST_CHECK_ALIGN =>
                    if (fclk_par /= "0000000") and (fclk_par /= "1111111") then
                        align_state <= ST_PULSE_UPDATE;
                        align_timer <= (others => '0');
                    else
                        align_state <= ST_LOCKED;
                    end if;

                when ST_PULSE_UPDATE =>
                    update_i_sig <= '1';
                    align_state  <= ST_WAIT_READY;

                when ST_WAIT_READY =>
                    update_i_sig <= '0';
                    if align_timer = x"FF" then
                        align_state <= ST_CHECK_ALIGN;
                    else
                        align_timer <= align_timer + 1;
                    end if;

                when ST_LOCKED =>
                    update_i_sig <= '0';
                    if ready_sig = '0' then
                        align_state <= ST_IDLE;
                    end if;

                when others =>
                    align_state <= ST_IDLE;
            end case;
        end if;
    end process;

    -- Data Interleaving & Capture Process
    process(rx_clk_int, sync_rst_i)
    begin
        if sync_rst_i = '1' then
            data_captured <= (others => '0');
            valid_strobe  <= '0';
        elsif rising_edge(rx_clk_int) then
            if align_state = ST_LOCKED then
                data_captured(13) <= da1_par(0);
                data_captured(12) <= da0_par(0);
                data_captured(11) <= da1_par(1);
                data_captured(10) <= da0_par(1);
                data_captured(9)  <= da1_par(2);
                data_captured(8)  <= da0_par(2);
                data_captured(7)  <= da1_par(3);
                data_captured(6)  <= da0_par(3);
                data_captured(5)  <= da1_par(4);
                data_captured(4)  <= da0_par(4);
                data_captured(3)  <= da1_par(5);
                data_captured(2)  <= da0_par(5);
                data_captured(1)  <= da1_par(6);
                data_captured(0)  <= da0_par(6);

                valid_strobe  <= '1';
            else
                data_captured <= (others => '0');
                valid_strobe  <= '0';
            end if;
        end if;
    end process;

    -- Drive top-level final outputs
    data_o       <= data_captured;
    data_valid_o <= valid_strobe;

end architecture rtl;