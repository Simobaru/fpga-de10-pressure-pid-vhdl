-- ============================================================================
--  BLOQUE 5: TRANSMISOR UART TELEMETRIA (Con selector de baudios por SW9)
--  - SW9 = '0' : 115200 baudios (Modo Laboratorio: Arduino SoftwareSerial Pin 6 / D6 o USB)
--  - SW9 = '1' : 9600 baudios   (Modo respaldo baja velocidad)
--  Transmite trama CSV cada 50 ms: "SP,PV,U\r\n" (11 bytes ASCII + CRLF)
--  Salida fisica: tx_pin en PIN_W6 (JP1 Pin 9 = GPIO[8] -> Arduino Pin 6 Digital / D6)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx is
    port (
        clk       : in  std_logic;
        start_pkt : in  std_logic;                            -- Pulso de inicio (ctrl_tick cada 50 ms)
        sw_baud   : in  std_logic := '0';                     -- '0' = 115200, '1' = 9600 baudios (SW9)
        sp_val    : in  std_logic_vector(7 downto 0);         -- Setpoint en psi (0..150)
        pv_val    : in  std_logic_vector(7 downto 0);         -- Presion medida en psi (0..150)
        u_val     : in  std_logic_vector(6 downto 0);         -- Apertura valvula en % (0..100)
        tx_pin    : out std_logic
    );
end entity;

architecture rtl of uart_tx is

    -- 50 MHz / 115200 = 434 ciclos
    -- 50 MHz / 9600   = 5208 ciclos
    constant CLKS_115200 : natural := 434;
    constant CLKS_9600   : natural := 5208;

    type pkt_array_t is array (0 to 10) of std_logic_vector(7 downto 0);
    signal pkt_buffer : pkt_array_t := (others => x"20");

    type state_t is (IDLE, LOAD_BYTE, SEND_START, SEND_DATA, SEND_STOP);
    signal state : state_t := IDLE;

    signal clk_cnt     : natural range 0 to 6000 := 0;
    signal clks_limit  : natural range 0 to 6000 := CLKS_115200;
    signal bit_idx     : natural range 0 to 7 := 0;
    signal byte_idx    : natural range 0 to 12 := 0;
    signal cur_byte    : std_logic_vector(7 downto 0) := x"FF";
    signal tx_reg      : std_logic := '1';

    function digit_to_ascii(d : integer range 0 to 9) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(48 + d, 8));
    end function;

begin

    tx_pin <= tx_reg;

    process(clk)
        variable sp_c, sp_d, sp_u : integer range 0 to 9;
        variable pv_c, pv_d, pv_u : integer range 0 to 9;
        variable u_c, u_d, u_u    : integer range 0 to 9;
        variable temp : integer;
    begin
        if rising_edge(clk) then

            case state is
                when IDLE =>
                    tx_reg   <= '1';
                    clk_cnt  <= 0;
                    byte_idx <= 0;

                    if sw_baud = '1' then
                        clks_limit <= CLKS_9600;
                    else
                        clks_limit <= CLKS_115200;
                    end if;

                    if start_pkt = '1' then
                        -- 1. Descomponer SP (0..150) en centenas, decenas, unidades
                        temp := to_integer(unsigned(sp_val));
                        if temp > 150 then temp := 150; end if;
                        sp_c := temp / 100;
                        temp := temp mod 100;
                        sp_d := temp / 10;
                        sp_u := temp mod 10;

                        -- 2. Descomponer PV (0..150)
                        temp := to_integer(unsigned(pv_val));
                        if temp > 150 then temp := 150; end if;
                        pv_c := temp / 100;
                        temp := temp mod 100;
                        pv_d := temp / 10;
                        pv_u := temp mod 10;

                        -- 3. Descomponer U (0..100)
                        temp := to_integer(unsigned(u_val));
                        if temp > 100 then temp := 100; end if;
                        u_c  := temp / 100;
                        temp := temp mod 100;
                        u_d  := temp / 10;
                        u_u  := temp mod 10;

                        -- Cargar buffer "SP,PV,U\r\n"
                        pkt_buffer(0)  <= digit_to_ascii(sp_c);
                        pkt_buffer(1)  <= digit_to_ascii(sp_d);
                        pkt_buffer(2)  <= digit_to_ascii(sp_u);
                        pkt_buffer(3)  <= x"2C"; -- ','
                        pkt_buffer(4)  <= digit_to_ascii(pv_c);
                        pkt_buffer(5)  <= digit_to_ascii(pv_d);
                        pkt_buffer(6)  <= digit_to_ascii(pv_u);
                        pkt_buffer(7)  <= x"2C"; -- ','
                        pkt_buffer(8)  <= digit_to_ascii(u_c);
                        pkt_buffer(9)  <= digit_to_ascii(u_d);
                        pkt_buffer(10) <= digit_to_ascii(u_u);

                        state <= LOAD_BYTE;
                    end if;

                when LOAD_BYTE =>
                    if byte_idx < 11 then
                        cur_byte <= pkt_buffer(byte_idx);
                    elsif byte_idx = 11 then
                        cur_byte <= x"0D"; -- '\r'
                    elsif byte_idx = 12 then
                        cur_byte <= x"0A"; -- '\n'
                    end if;
                    bit_idx <= 0;
                    clk_cnt <= 0;
                    state   <= SEND_START;

                when SEND_START =>
                    tx_reg <= '0'; -- Start bit
                    if clk_cnt = clks_limit - 1 then
                        clk_cnt <= 0;
                        state   <= SEND_DATA;
                    else
                        clk_cnt <= clk_cnt + 1;
                    end if;

                when SEND_DATA =>
                    tx_reg <= cur_byte(bit_idx);
                    if clk_cnt = clks_limit - 1 then
                        clk_cnt <= 0;
                        if bit_idx = 7 then
                            state <= SEND_STOP;
                        else
                            bit_idx <= bit_idx + 1;
                        end if;
                    else
                        clk_cnt <= clk_cnt + 1;
                    end if;

                when SEND_STOP =>
                    tx_reg <= '1'; -- Stop bit
                    if clk_cnt = clks_limit - 1 then
                        clk_cnt <= 0;
                        if byte_idx = 12 then
                            state <= IDLE;
                        else
                            byte_idx <= byte_idx + 1;
                            state    <= LOAD_BYTE;
                        end if;
                    else
                        clk_cnt <= clk_cnt + 1;
                    end if;

                when others =>
                    state <= IDLE;
            end case;

        end if;
    end process;

end architecture;
