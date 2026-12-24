-- ============================================================================
--  BLOQUE 1: MUESTREO Y PROMEDIO DEL ADC (Filtro digital 32 muestras, Ts = 50 ms)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity muestreo_adc is
    generic (
        SAMPLE_DIV_G : natural := 78125 -- 78125 * 32 = 2,500,000 ciclos @ 50 MHz = 50 ms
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
end entity;

architecture rtl of muestreo_adc is

    signal adc_latest : unsigned(11 downto 0) := (others => '0');
    signal sample_cnt : natural range 0 to SAMPLE_DIV_G - 1 := 0;
    signal acc        : unsigned(16 downto 0) := (others => '0');
    signal acc_n      : unsigned(4 downto 0)  := (others => '0');
    signal pv_reg     : unsigned(11 downto 0) := (others => '0');
    signal tick_reg   : std_logic := '0';

begin

    pv_counts <= std_logic_vector(pv_reg);
    ctrl_tick <= tick_reg;

    -- Captura del canal 1 (Arduino A0)
    process(clk)
    begin
        if rising_edge(clk) then
            if reset_n = '0' then
                adc_latest <= (others => '0');
            elsif adc_rsp_valid = '1' and adc_rsp_ch = "00001" then
                adc_latest <= unsigned(adc_rsp_data);
            end if;
        end if;
    end process;

    -- Promedio de 32 muestras y generacion de tick de 50 ms
    process(clk)
        variable suma : unsigned(16 downto 0);
    begin
        if rising_edge(clk) then
            tick_reg <= '0';
            if reset_n = '0' then
                sample_cnt <= 0;
                acc        <= (others => '0');
                acc_n      <= (others => '0');
                pv_reg     <= (others => '0');
            elsif sample_cnt = SAMPLE_DIV_G - 1 then
                sample_cnt <= 0;
                suma := acc + resize(adc_latest, 17);
                if acc_n = 31 then
                    pv_reg   <= suma(16 downto 5); -- Divide entre 32
                    acc      <= (others => '0');
                    acc_n    <= (others => '0');
                    tick_reg <= '1';
                else
                    acc   <= suma;
                    acc_n <= acc_n + 1;
                end if;
            else
                sample_cnt <= sample_cnt + 1;
            end if;
        end if;
    end process;

end architecture;
