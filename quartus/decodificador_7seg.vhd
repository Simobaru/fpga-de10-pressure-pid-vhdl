-- ============================================================================
--  BLOQUE 4: DECODIFICADOR Y DRIVER PARA 6 DISPLAYS DE 7 SEGMENTOS
--  HEX5..HEX3 : Visualizan Presion Medida PV (psi)
--  HEX2..HEX0 : Visualizan Setpoint SP (psi), Manual % o Salida u%
--  Logica activa en bajo para displays de la tarjeta DE10-Lite
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity decodificador_7seg is
    port (
        val_pv   : in  std_logic_vector(7 downto 0); -- Presion Medida (0..150 psi) -> HEX5, HEX4, HEX3
        val_aux  : in  std_logic_vector(7 downto 0); -- SP / MAN% / U% (0..150)      -> HEX2, HEX1, HEX0
        HEX0     : out std_logic_vector(0 to 6);
        HEX1     : out std_logic_vector(0 to 6);
        HEX2     : out std_logic_vector(0 to 6);
        HEX3     : out std_logic_vector(0 to 6);
        HEX4     : out std_logic_vector(0 to 6);
        HEX5     : out std_logic_vector(0 to 6)
    );
end entity;

architecture rtl of decodificador_7seg is

    type seven_seg_type is array (0 to 15) of std_logic_vector(0 to 6);
    constant SEGMENT_MAP : seven_seg_type := (
        "0000001", -- 0
        "1001111", -- 1
        "0010010", -- 2
        "0000110", -- 3
        "1001100", -- 4
        "0100100", -- 5
        "0100000", -- 6
        "0001111", -- 7
        "0000000", -- 8
        "0000100", -- 9
        "0001000", -- A
        "1100000", -- B
        "0110001", -- C
        "1000010", -- D
        "0110000", -- E
        "0111000"  -- F
    );

    type hex3_t is array (2 downto 0) of std_logic_vector(0 to 6);

    function int_to_hex3(val : integer) return hex3_t is
        variable r      : integer range 0 to 255;
        variable d2, d1 : integer range 0 to 9;
        variable res    : hex3_t;
    begin
        r  := val;
        d2 := 0;
        d1 := 0;
        if r >= 100 then
            d2 := 1;
            r  := r - 100;
        end if;
        if r >= 80 then d1 := d1 + 8; r := r - 80; end if;
        if r >= 40 then d1 := d1 + 4; r := r - 40; end if;
        if r >= 20 then d1 := d1 + 2; r := r - 20; end if;
        if r >= 10 then d1 := d1 + 1; r := r - 10; end if;
        if r > 9 then r := 9; end if;

        res(2) := SEGMENT_MAP(d2);
        res(1) := SEGMENT_MAP(d1);
        res(0) := SEGMENT_MAP(r);
        return res;
    end function;

    signal hex_pv  : hex3_t;
    signal hex_aux : hex3_t;

begin

    hex_pv  <= int_to_hex3(to_integer(unsigned(val_pv)));
    hex_aux <= int_to_hex3(to_integer(unsigned(val_aux)));

    HEX5 <= hex_pv(2);
    HEX4 <= hex_pv(1);
    HEX3 <= hex_pv(0);

    HEX2 <= hex_aux(2);
    HEX1 <= hex_aux(1);
    HEX0 <= hex_aux(0);

end architecture;
