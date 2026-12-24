-- ============================================================================
--  TOP-LEVEL MODULAR: CONTROLADOR DE PRESION INDUSTRIAL DE10-LITE
--  Interconexion estructural de los 5 bloques del sistema:
--    1. bloque_adc         : PLL 10MHz + Modular ADC Core + Filtro 32 muestras
--    2. pid_controller     : Procesador matematico (Kp, Ti, Td, Modos, Anti-windup)
--    3. pwm_generator      : Salida modulada de 10 bits @ 48.8 kHz
--    4. decodificador_7seg : Driver visual para 6 displays de 7 segmentos
--    5. uart_tx            : Telemetria serial 115200 baudios (Arduino / Web)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_controlador is
    port (
        MAX10_CLK1_50 : in  std_logic;
        KEY           : in  std_logic_vector(1 downto 0);
        SW            : in  std_logic_vector(9 downto 0);
        LEDR          : out std_logic_vector(9 downto 0);
        PWM_OUT       : out std_logic; -- PIN_V8 (JP1 Pin 5 = GPIO[4])
        UART_TX_OUT   : out std_logic; -- PIN_W6 (JP1 Pin 9 = GPIO[8] -> Arduino Pin 6 Digital / D6)
        HEX0          : out std_logic_vector(0 to 6);
        HEX1          : out std_logic_vector(0 to 6);
        HEX2          : out std_logic_vector(0 to 6);
        HEX3          : out std_logic_vector(0 to 6);
        HEX4          : out std_logic_vector(0 to 6);
        HEX5          : out std_logic_vector(0 to 6)
    );
end entity;

architecture struct of top_controlador is

    -- Declaracion de componentes modulares
    component bloque_adc is
        port (
            clk_50m    : in  std_logic;
            pv_counts  : out std_logic_vector(11 downto 0);
            ctrl_tick  : out std_logic;
            adc_locked : out std_logic
        );
    end component;

    component pid_controller is
        port (
            clk        : in  std_logic;
            ctrl_tick  : in  std_logic;
            pv_counts  : in  std_logic_vector(11 downto 0);
            sw         : in  std_logic_vector(9 downto 0);
            key        : in  std_logic_vector(1 downto 0);
            u          : out std_logic_vector(9 downto 0);
            sp_psi     : out std_logic_vector(7 downto 0);
            pv_psi     : out std_logic_vector(7 downto 0);
            u_pct      : out std_logic_vector(6 downto 0);
            disp_aux   : out std_logic_vector(7 downto 0);
            ledr       : out std_logic_vector(9 downto 0)
        );
    end component;

    component pwm_generator is
        generic (
            PWM_BITS : natural := 10
        );
        port (
            clk       : in  std_logic;
            u         : in  std_logic_vector(9 downto 0);
            pwm_out   : out std_logic;
            pwm_out2  : out std_logic
        );
    end component;

    component decodificador_7seg is
        port (
            val_pv   : in  std_logic_vector(7 downto 0);
            val_aux  : in  std_logic_vector(7 downto 0);
            HEX0     : out std_logic_vector(0 to 6);
            HEX1     : out std_logic_vector(0 to 6);
            HEX2     : out std_logic_vector(0 to 6);
            HEX3     : out std_logic_vector(0 to 6);
            HEX4     : out std_logic_vector(0 to 6);
            HEX5     : out std_logic_vector(0 to 6)
        );
    end component;

    component uart_tx is
        port (
            clk       : in  std_logic;
            start_pkt : in  std_logic;
            sw_baud   : in  std_logic := '0';
            sp_val    : in  std_logic_vector(7 downto 0);
            pv_val    : in  std_logic_vector(7 downto 0);
            u_val     : in  std_logic_vector(6 downto 0);
            tx_pin    : out std_logic
        );
    end component;

    -- Buses y senales de interconexion interna
    signal s_pv_counts : std_logic_vector(11 downto 0);
    signal s_ctrl_tick : std_logic;
    signal s_u         : std_logic_vector(9 downto 0);
    signal s_sp_psi    : std_logic_vector(7 downto 0);
    signal s_pv_psi    : std_logic_vector(7 downto 0);
    signal s_u_pct     : std_logic_vector(6 downto 0);
    signal s_disp_aux  : std_logic_vector(7 downto 0);
    signal s_uart_tx   : std_logic;

begin

    -- Salida de telemetria serial UART asignada unicamente a PIN_W6 (JP1 Pin 9 -> Arduino Pin 6 Digital / D6)
    UART_TX_OUT <= s_uart_tx;

    -- 1. Sub-sistema ADC Modular
    u_adc : bloque_adc
        port map (
            clk_50m    => MAX10_CLK1_50,
            pv_counts  => s_pv_counts,
            ctrl_tick  => s_ctrl_tick,
            adc_locked => open
        );

    -- 2. Nucleo Matematico de Control PID
    u_pid : pid_controller
        port map (
            clk        => MAX10_CLK1_50,
            ctrl_tick  => s_ctrl_tick,
            pv_counts  => s_pv_counts,
            sw         => SW,
            key        => KEY,
            u          => s_u,
            sp_psi     => s_sp_psi,
            pv_psi     => s_pv_psi,
            u_pct      => s_u_pct,
            disp_aux   => s_disp_aux,
            ledr       => LEDR
        );

    -- 3. Modulador PWM de 10 bits
    u_pwm : pwm_generator
        generic map (
            PWM_BITS => 10
        )
        port map (
            clk       => MAX10_CLK1_50,
            u         => s_u,
            pwm_out   => PWM_OUT,
            pwm_out2  => open
        );

    -- 4. Visualizacion en Displays de 7 Segmentos
    u_disp : decodificador_7seg
        port map (
            val_pv   => s_pv_psi,
            val_aux  => s_disp_aux,
            HEX0     => HEX0,
            HEX1     => HEX1,
            HEX2     => HEX2,
            HEX3     => HEX3,
            HEX4     => HEX4,
            HEX5     => HEX5
        );

    -- 5. Telemetria Serial UART (SW9=0: 115200 baudios, SW9=1: 9600 baudios)
    u_uart : uart_tx
        port map (
            clk       => MAX10_CLK1_50,
            start_pkt => s_ctrl_tick,
            sw_baud   => SW(9),
            sp_val    => s_sp_psi,
            pv_val    => s_pv_psi,
            u_val     => s_u_pct,
            tx_pin    => s_uart_tx
        );

end architecture;
