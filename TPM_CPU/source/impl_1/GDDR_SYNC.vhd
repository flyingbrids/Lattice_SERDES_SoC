library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gddr_sync is
    port (
        sync_clk_i   : in  std_logic;                     -- Free-running low frequency reference/fabric clock
        sync_rst_i   : in  std_logic;                     -- Synchronous reset
        lock_i       : in  std_logic;                     -- Raw PLL lock signal from aux_pll
        ddr_reset_o  : out std_logic;                     -- Drives RST of IDDR71 primitives (Active-High reset)
        stop_o       : out std_logic;                     -- Drives STOP of ECLKSYNCB primitives (Active-High clock stop)
        ready_o      : out std_logic                      -- Final ready status to receiver / state machine
    );
end entity gddr_sync;

architecture rtl of gddr_sync is

    type state_type is (ST_RESET, ST_WAIT_LOCK, ST_HOLD_CLK, ST_RELEASE_RST, ST_START_CLK, ST_READY);
    signal state : state_type := ST_RESET;
    
    signal delay_counter : unsigned(7 downto 0) := (others => '0');
    signal lock_sync1    : std_logic := '0';
    signal lock_sync2    : std_logic := '0';

begin

    -- Two-stage synchronization for asynchronous PLL lock signal
    process(sync_clk_i, sync_rst_i)
    begin
        if sync_rst_i = '1' then
            lock_sync1 <= '0';
            lock_sync2 <= '0';
        elsif rising_edge(sync_clk_i) then
            lock_sync1 <= lock_i;
            lock_sync2 <= lock_sync1;
        end if;
    end process;

    -- Startup sequencing state machine
    process(sync_clk_i)
    begin
        if rising_edge(sync_clk_i) then
            if sync_rst_i = '1' then
                state         <= ST_RESET;
                ddr_reset_o   <= '1';     -- Assert reset initially
                stop_o        <= '1';     -- Stop/gate high-speed clocks initially
                ready_o       <= '0';
                delay_counter <= (others => '0');
            else
                case state is
                    when ST_RESET =>
                        ddr_reset_o   <= '1';
                        stop_o        <= '1';
                        ready_o       <= '0';
                        delay_counter <= (others => '0');
                        state         <= ST_WAIT_LOCK;

                    when ST_WAIT_LOCK =>
                        -- Wait until PLL is fully locked
                        if lock_sync2 = '1' then
                            state <= ST_HOLD_CLK;
                        end if;

                    when ST_HOLD_CLK =>
                        -- Hold clocks stopped for a short stabilization window
                        if delay_counter = x"FF" then
                            delay_counter <= (others => '0');
                            state         <= ST_RELEASE_RST;
                        else
                            delay_counter <= delay_counter + 1;
                        end if;

                    when ST_RELEASE_RST =>
                        -- Release IDDR71 reset while clocks are still gated
                        ddr_reset_o <= '0';
                        state       <= ST_START_CLK;

                    when ST_START_CLK =>
                        -- Ungate the high-speed edge clock by deasserting STOP
                        stop_o <= '0';
                        state  <= ST_READY;

                    when ST_READY =>
                        ready_o <= '1';
                        -- If PLL lock drops, restart sequence
                        if lock_sync2 = '0' then
                            state <= ST_RESET;
                        end if;

                    when others =>
                        state <= ST_RESET;
                end case;
            end if;
        end if;
    end process;

end architecture rtl;