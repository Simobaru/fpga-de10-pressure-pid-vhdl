# Restricciones de tiempo para DE10-Lite (50 MHz + PLL ADC 10 MHz)
create_clock -name clk50 -period 20.000 [get_ports {MAX10_CLK1_50}]

derive_pll_clocks
derive_clock_uncertainty

# Entradas y salidas asincronas de baja velocidad (botones, switches, LEDs, displays, PWM)
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*] PWM_OUT UART_TX_OUT}]
