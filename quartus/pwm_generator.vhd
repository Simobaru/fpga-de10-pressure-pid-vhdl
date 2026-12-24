-- ============================================================================
--  BLOQUE 3: GENERADOR PWM DE 10 BITS (f = 48.8 kHz @ 50 MHz)
--  Salida fisica en DE10-Lite: PWM_OUT en PIN_V8 (JP1 Pin 5 = GPIO[4])
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pwm_generator is
    generic (
        PWM_BITS : natural := 10
    );
    port (
        clk       : in  std_logic;
        u         : in  std_logic_vector(9 downto 0);
        pwm_out   : out std_logic;
        pwm_out2  : out std_logic
    );
end entity;

architecture rtl of pwm_generator is

    signal pwm_cnt : unsigned(9 downto 0) := (others => '0');
    signal pwm_reg : std_logic := '0';

begin

    pwm_out  <= pwm_reg;
    pwm_out2 <= pwm_reg;

    process(clk)
        variable u_val : unsigned(9 downto 0);
    begin
        if rising_edge(clk) then
            pwm_cnt <= pwm_cnt + 1;
            u_val := unsigned(u);

            if u_val = 0 then
                pwm_reg <= '0';
            elsif u_val >= 1023 then
                pwm_reg <= '1';
            elsif pwm_cnt < u_val then
                pwm_reg <= '1';
            else
                pwm_reg <= '0';
            end if;
        end if;
    end process;

end architecture;
