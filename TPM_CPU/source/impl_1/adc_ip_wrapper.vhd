library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adc_ip_wrapper is
    port (
        -- System Clocks & Reset
        clk_i           : in  std_logic;
        fab_clk_i       : in  std_logic;
        adc_resetn_i    : in  std_logic;                     -- Brought out to dedicated IO
        
        -- 16-bit Control Register Input (internal boundary)
        control_reg_i   : in  std_logic_vector(15 downto 0);
        
        -- 16-bit Status Register Output (internal boundary)
        status_reg_o    : out std_logic_vector(15 downto 0);
        
        -- 16-bit ADC Result Registers Output (internal boundary)
        adc0_result_o   : out std_logic_vector(15 downto 0);
        adc1_result_o   : out std_logic_vector(15 downto 0);
        
        -- Differential Analog Inputs (ADC_Cx2 and ADC_Cx8 brought to top-level IO)
        ADC_CP2         : in  std_logic;
        ADC_CN2         : in  std_logic;
        ADC_CP8         : in  std_logic;
        ADC_CN8         : in  std_logic
    );
end entity adc_ip_wrapper;

architecture rtl of adc_ip_wrapper is

    -- Component declaration for Verilog ADC_IP
    component ADC_IP is
        port (
            adc_en_i        : in  std_logic;
            adc_resetn_i    : in  std_logic;
            adc_clk_i       : in  std_logic;
            fab_clk_i       : in  std_logic;
            adc_cal_i       : in  std_logic;
            adc_soc_i       : in  std_logic;
            adc_calrdy_o    : out std_logic;
            adc0_ch_sel_i   : in  std_logic_vector(3 downto 0);
            adc1_ch_sel_i   : in  std_logic_vector(3 downto 0);
            adc_cog_o       : out std_logic;
            adc_eoc_o       : out std_logic;
            adc_convstop_i  : in  std_logic;
            adc0_o          : out std_logic_vector(11 downto 0);
            adc1_o          : out std_logic_vector(11 downto 0);
            ADC_CP2         : in  std_logic;
            ADC_CN2         : in  std_logic;
            ADC_CP8         : in  std_logic;
            ADC_CN8         : in  std_logic
        );
    end component;

    -- Internal control signals unpacked from 16-bit register
    signal adc_en       : std_logic;
    signal adc_cal      : std_logic;
    signal adc_soc      : std_logic;
    signal adc_convstop : std_logic;

    -- Internal status signals packed into 16-bit register
    signal adc_calrdy   : std_logic;
    signal adc_cog      : std_logic;
    signal adc_eoc      : std_logic;

    -- Raw 12-bit ADC outputs
    signal adc0_raw     : std_logic_vector(11 downto 0);
    signal adc1_raw     : std_logic_vector(11 downto 0);

begin

    -- Unpack control signals from 16-bit control register (adc_resetn now driven by dedicated port)
    adc_en       <= control_reg_i(0);
    adc_cal      <= control_reg_i(1);
    adc_soc      <= control_reg_i(2);
    adc_convstop <= control_reg_i(3);

    -- Pack status signals into 16-bit status register
    status_reg_o <= (15 downto 3 => '0') & adc_eoc & adc_cog & adc_calrdy;

    -- Format 12-bit ADC outputs into two 16-bit result registers (zero-extended)
    adc0_result_o <= x"0" & adc0_raw;
    adc1_result_o <= x"0" & adc1_raw;

    -- Instantiate Verilog ADC_IP Core
    u_adc_ip : ADC_IP
        port map (
            adc_en_i       => adc_en,
            adc_resetn_i   => adc_resetn_i,              -- Connected to dedicated input port
            adc_clk_i      => clk_i,
            fab_clk_i      => fab_clk_i,
            adc_cal_i      => adc_cal,
            adc_soc_i      => adc_soc,
            adc_calrdy_o   => adc_calrdy,
            adc0_ch_sel_i  => "0010",
            adc1_ch_sel_i  => "0000",
            adc_cog_o      => adc_cog,
            adc_eoc_o      => adc_eoc,
            adc_convstop_i => adc_convstop,
            adc0_o         => adc0_raw,
            adc1_o         => adc1_raw,
            ADC_CP2        => ADC_CP2,
            ADC_CN2        => ADC_CN2,
            ADC_CP8        => ADC_CP8,
            ADC_CN8        => ADC_CN8
        );

end architecture rtl;