"""
=============================================================================
TELEMETRIA SERIAL EN VIVO - PLANTA DE PRESION (DE10-LITE FPGA)
Conexion: DE10 PIN_W6 (JP1 Pin 9) -> Arduino Pin 6 Digital (D6) -> USB PC
Lee lineas "SP,PV,u\r\n" a 115200 baudios (SW9=0), grafica en tiempo real y guarda CSV.
=============================================================================
"""

import sys
import time
import csv
from datetime import datetime
import collections

try:
    import serial
    import serial.tools.list_ports
except ImportError:
    print("\n[ERROR] Falta la libreria 'pyserial'. Instalala ejecutando:")
    print("       pip install pyserial matplotlib\n")
    sys.exit(1)

try:
    import matplotlib.pyplot as plt
    import matplotlib.animation as animation
except ImportError:
    print("\n[ERROR] Falta la libreria 'matplotlib'. Instalala ejecutando:")
    print("       pip install matplotlib\n")
    sys.exit(1)


def seleccionar_puerto():
    puertos = list(serial.tools.list_ports.comports())
    if not puertos:
        print("[AVISO] No se detectaron puertos COM conectados.")
        return input("Ingresa manualmente el puerto COM (ej. COM3): ").strip()
    
    print("\nPuertos COM disponibles:")
    for idx, p in enumerate(puertos):
        print(f"  [{idx + 1}] {p.device} - {p.description}")
    
    sel = input(f"\nSelecciona puerto [1-{len(puertos)}] (Enter para {puertos[0].device}): ").strip()
    if not sel:
        return puertos[0].device
    try:
        val = int(sel)
        if 1 <= val <= len(puertos):
            return puertos[val - 1].device
    except ValueError:
        pass
    return sel


def main():
    puerto_com = seleccionar_puerto()
    baudios = 115200

    print(f"\nConectando a {puerto_com} a {baudios} baudios...")
    try:
        ser = serial.Serial(puerto_com, baudios, timeout=0.1)
        ser.reset_input_buffer()
        print("[OK] Conectado exitosamente. Recibiendo telemetria...\n")
    except Exception as e:
        print(f"[ERROR] No se pudo abrir {puerto_com}: {e}")
        sys.exit(1)

    nombre_csv = f"telemetria_presion_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv"
    archivo_csv = open(nombre_csv, mode="w", newline="", encoding="utf-8")
    writer_csv = csv.writer(archivo_csv)
    writer_csv.writerow(["Timestamp_s", "SP_psi", "PV_psi", "u_pct"])

    MAX_PUNTOS = 300
    t_data  = collections.deque(maxlen=MAX_PUNTOS)
    sp_data = collections.deque(maxlen=MAX_PUNTOS)
    pv_data = collections.deque(maxlen=MAX_PUNTOS)
    u_data  = collections.deque(maxlen=MAX_PUNTOS)

    t0 = time.time()

    plt.style.use('dark_background')
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10, 6), sharex=True)
    fig.canvas.manager.set_window_title('SCADA Telemetria - Planta de Presion UAO')

    line_sp, = ax1.plot([], [], 'r-', lw=2, label='Setpoint (SP) [psi]')
    line_pv, = ax1.plot([], [], 'c-', lw=2, label='Presion Medida (PV) [psi]')
    ax1.set_ylabel('Presion [psi]')
    ax1.set_ylim(-2, 102)
    ax1.grid(True, linestyle='--', alpha=0.4)
    ax1.legend(loc='upper right')

    line_u, = ax2.plot([], [], 'g-', lw=2, label='Valvula (u) [%]')
    ax2.set_xlabel('Tiempo [s]')
    ax2.set_ylabel('Apertura [%]')
    ax2.set_ylim(-5, 105)
    ax2.grid(True, linestyle='--', alpha=0.4)
    ax2.legend(loc='upper right')

    def update(frame):
        while ser.in_waiting:
            line = ser.readline().decode('ascii', errors='ignore').strip()
            if not line:
                continue
            parts = line.split(',')
            if len(parts) == 3:
                try:
                    sp = float(parts[0])
                    pv = float(parts[1])
                    u  = float(parts[2])
                    t_curr = time.time() - t0

                    t_data.append(t_curr)
                    sp_data.append(sp)
                    pv_data.append(pv)
                    u_data.append(u)

                    writer_csv.writerow([f"{t_curr:.3f}", sp, pv, u])
                    archivo_csv.flush()
                except ValueError:
                    pass

        if t_data:
            ax1.set_xlim(max(0, t_data[-1] - 15), t_data[-1] + 1)
            line_sp.set_data(t_data, sp_data)
            line_pv.set_data(t_data, pv_data)
            line_u.set_data(t_data, u_data)

        return line_sp, line_pv, line_u

    ani = animation.FuncAnimation(fig, update, interval=50, blit=False)

    try:
        plt.tight_layout()
        plt.show()
    finally:
        ser.close()
        archivo_csv.close()
        print(f"\n[INFO] Archivo CSV guardado: {nombre_csv}")


if __name__ == '__main__':
    main()
