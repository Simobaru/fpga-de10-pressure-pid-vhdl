-- ============================================================================
--  BLOQUE 1: SUBSISTEMA DE ADQUISICION ADC MODULAR
--  Integra:
--    1. PLL ADC (50 MHz -> 10 MHz reloj del conversor)
--    2. Generador de Reset por encendido (Power-On Reset)
--    3. Nucleo Intel Modular ADC (Canal 1 / Arduino A0, 12 bits)
--    4. Filtro digital de promedio (32 muestras, periodo Ts = 50 ms)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bloque_adc is
    port (
        clk_50m    : in  std_logic;
        pv_counts  : out std_logic_vector(11 downto 0);
        ctrl_tick  : out std_logic;
        adc_locked : out std_logic
    );
end entity;

architecture rtl of bloque_adc is

    component pll_adc is
        port (
            areset : in  std_logic := '0';
            inclk0 : in  std_logic := 'X';
            c0     : out std_logic;
            locked : out std_logic
        );
    end component;

    component adc_sys is
        port (
            adc_pll_clock_clk      : in  std_logic                     := 'X';
            adc_pll_locked_export  : in  std_logic                     := 'X';
            clk_clk                : in  std_logic                     := 'X';
            command_valid          : in  std_logic                     := 'X';
            command_channel        : in  std_logic_vector(4 downto 0)  := (others => 'X');
            command_startofpacket  : in  std_logic                     := 'X';
            command_endofpacket    : in  std_logic                     := 'X';
            command_ready          : out std_logic;
            reset_reset_n          : in  std_logic                     := 'X';
            response_valid         : out std_logic;
            response_channel       : out std_logic_vector(4 downto 0);
            response_data          : out std_logic_vector(11 downto 0);
            response_startofpacket : out std_logic;
            response_endofpacket   : out std_logic
        );
    end component;

    component muestreo_adc is
        generic (
            SAMPLE_DIV_G : natural := 78125
        );
        port (
            clk            : in  std_logic;
            reset_n        : in  std_logic;
            adc_rsp_valid  : in  std_logic;
            adc_rsp_ch     : in  std_logic_vector(4 downto 0);
            adc_rsp_data   : in  std_logic_vector(11 downto 0);
            pv_counts      : out std_logic_vector(11 downto 0);
            ctrl_tick      : out std_logic
        );
    end component;

    signal adc_clk_10m    : std_logic;
    signal pll_locked     : std_logic;
    signal por_cnt        : unsigned(9 downto 0) := (others => '0');
    signal sys_reset_n    : std_logic := '0';

    signal adc_rsp_valid  : std_logic;
    signal adc_rsp_ch     : std_logic_vector(4 downto 0);
    signal adc_rsp_data   : std_logic_vector(11 downto 0);

begin

    adc_locked <= pll_locked;

    -- 1. PLL: 50 MHz -> 10 MHz
    u_pll : component pll_adc
        port map (
            areset => '0',
            inclk0 => clk_50m,
            c0     => adc_clk_10m,
            locked => pll_locked
        );

    -- 2. Power-On Reset
    process(clk_50m)
    begin
        if rising_edge(clk_50m) then
            if pll_locked = '0' then
                por_cnt     <= (others => '0');
                sys_reset_n <= '0';
            elsif por_cnt /= 1023 then
                por_cnt     <= por_cnt + 1;
                sys_reset_n <= '0';
            else
                sys_reset_n <= '1';
            end if;
        end if;
    end process;

    -- 3. Core Intel Modular ADC (Canal 1 = Arduino A0)
    u_adc : component adc_sys
        port map (
            adc_pll_clock_clk      => adc_clk_10m,
            adc_pll_locked_export  => pll_locked,
            clk_clk                => clk_50m,
            command_valid          => '1',
            command_channel        => "00001",
            command_startofpacket  => '1',
            command_endofpacket    => '1',
            command_ready          => open,
            reset_reset_n          => sys_reset_n,
            response_valid         => adc_rsp_valid,
            response_channel       => adc_rsp_ch,
            response_data          => adc_rsp_data,
            response_startofpacket => open,
            response_endofpacket   => open
        );

    -- 4. Filtro de 32 muestras y temporizador de 50 ms
    u_filtro : component muestreo_adc
        generic map (
            SAMPLE_DIV_G => 78125
        )
        port map (
            clk            => clk_50m,
            reset_n        => sys_reset_n,
            adc_rsp_valid  => adc_rsp_valid,
            adc_rsp_ch     => adc_rsp_ch,
            adc_rsp_data   => adc_rsp_data,
            pv_counts      => pv_counts,
            ctrl_tick      => ctrl_tick
        );

end architecture;
