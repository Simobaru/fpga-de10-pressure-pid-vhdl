# FPGA Pressure Control System (On-Off, PI & PID) — Intel DE10-Lite (VHDL / Quartus)

**Instrumentation & Digital Electronics · Universidad Autónoma de Occidente (UAO)**

Real-time **closed-loop pneumatic pressure controller** synthesized in **VHDL** on an **Intel MAX 10 DE10-Lite FPGA** (`Quartus Prime`), supporting **Manual, On-Off (hysteresis bands 2 & 4), PI, and full PID** modes with onboard ADC sampling, 7-segment display decoding, PWM actuation, UART serial telemetry (`115200 baud`), and a **live browser dashboard** (`dashboard/dashboard.html`) backed by real experimental CSV captures.

## Hardware-to-Web Architecture

```mermaid
flowchart LR
    SENS["Pressure Sensor\n(Analog)"] --> ADC["Onboard ADC\n(bloque_adc / muestreo_adc.vhd)"]
    ADC --> PID["Control Engine\n(pid_controller.vhd:\nManual / On-Off / PI / PID)"]
    PID --> PWM["PWM Actuator\n(pwm_generator.vhd)"]
    PID --> SEG["7-Segment Decoder\n(decodificador_7seg.vhd)"]
    PID --> UART["UART TX\n(uart_tx.vhd)"]
    UART --> PY["Serial Telemetry Bridge\n(telemetria_serial.py)"]
    PY --> UI["Live Web Dashboard\n(dashboard.html)"]
```

## Experimental Data (`data/experimental_csv/`)
Real hardware test runs captured across operating modes:
- `MODO_MANUAL.csv`
- `ON_OFF_BANDA_DE_2.csv` & `ON_OFF_BANDA_DE_4.csv`
- `PI_SET_POINT_DE_60.csv`
- `PID_COMPLETO_VARIACION_DE_SET_POINT.csv`

## Real Experimental Responses, Breadboard Wiring & Live Dashboard

![Real Experimental PID Responses](assets/experimental_pid_responses.png)

| Live UART Web Dashboard | Breadboard & Pinout Diagram |
| :---: | :---: |
| ![FPGA PID Dashboard](assets/dashboard_fpga_pid.png) | ![Breadboard & Pins](assets/02_Diagrama_Protoboard_y_Pines.png) |

---

## License
MIT License — © 2026 Simón Barrera Ruíz.
