# Proyecto Final - Aplicación de principios electrónicos al procesamiento de café

- **Integrante:** Ángel Alirio Rivera Amortegui
- **Asignatura:** Electrónica Digital II — Laboratorio 2026-2
- **Plataforma:** Digilent Zybo Z7 (SoC Zynq-7000 — `xc7z010clg400-1`)
- **Videos de funcionamiento:** [Ver demostración completa del sistema (Parte 1 y Parte 2 — Google Drive)](https://drive.google.com/drive/folders/1faCpXf_z-zZWfywJsj8hXSeVZ_u5j2A_?usp=drive_link)

---

## Índice
- [1. Planteamiento del problema y objetivos](#1-planteamiento-del-problema-y-objetivos)
- [2. Periféricos e implementación hardware-software](#2-periféricos-e-implementación-hardware-software)
- [3. Arquitectura del sistema (PL + PS)](#3-arquitectura-del-sistema-pl--ps)
- [4. Casos de prueba y resultados](#4-casos-de-prueba-y-resultados)
- [5. Limitaciones y conclusiones](#5-limitaciones-y-conclusiones)

---

## 1. Planteamiento del problema y objetivos

### Planteamiento del problema
El funcionamiento de las máquinas despulpadoras de café de cilindro horizontal apenas ha variado desde la década de 1910, dependiendo de una operación manual y empírica. Esta falta de automatización impacta directamente a los pequeños y medianos productores, quienes enfrentan altos costos operativos por mano de obra constante, sumado a un uso ineficiente del recurso hídrico durante el beneficio del grano.

A nivel técnico, la operación manual sin supervisión expone a la máquina a atascos mecánicos e interrupciones en la línea de procesamiento. La ausencia de un monitoreo en tiempo real impide detectar fallas de giro de forma oportuna, comprometiendo la calidad final de la almendra por tiempos de fermentación no controlados que alteran el aroma y el sabor del café.

### Objetivo General
Diseñar e implementar un sistema de control digital para la automatización de la primera etapa del despulpado de café.

### Objetivos Específicos
- Desarrollar el sistema de control para el accionamiento automático del tambor despulpador a partir de la detección de café.
- Monitorear la operación del tambor mediante el uso de sensores de efecto Hall (encoder magnético) para evaluar su velocidad en RPM.
- Establecer un sistema de detección de fallas y atascos, utilizando señales del sensor ultrasónico y de los sensores Hall, con indicación visual mediante LEDs.
- Desarrollar la microarquitectura en FPGA (PL) integrada con el procesador ARM (PS) para el control automatizado y telemetría de la primera etapa del despulpado.

---

## 2. Periféricos e implementación hardware-software

Para cumplir con los requisitos técnicos del sistema y las restricciones de diseño, los dispositivos físicos conectados a la tarjeta **Zybo Z7** se dividen en periféricos principales de entrada/salida y elementos auxiliares de diagnóstico:

### Periféricos de Entrada (Principales)
1. **Sensor Ultrasónico (`HC-SR04` — Pmod JC1/JC2):** Ubicado en la tolva de alimentación para detectar la presencia y caída de café mediante medición de tiempo de eco (umbral de activación $\le 15\text{ cm}$).
2. **Sensores de Efecto Hall M1 y M2 (`hall_m1_0`, `hall_m2_0` — Pmod JE3/JE4):** Acoplados mecánicamente con imanes en el eje de los tambores para detectar el movimiento real y calcular las revoluciones por minuto (RPM).

### Periféricos de Salida (Principales)
1. **Driver Puente H (`L298N`) y Motorreductores DC (Pmod JD1–JD4, JD9–JD10):** Accionan los motores A y B en sentidos opuestos mediante dos señales **PWM sincronizadas a $1\text{ kHz}$ con ciclo de trabajo del $60\%$**.
2. **Display 7 Segmentos de 4 Dígitos (`TM1637` — Pmod JE1/JE2):** Visualiza en tiempo real la velocidad del tambor despulpador en RPM (`0000` a `9999`) mediante comunicación serial síncrona de 2 hilos (`CLK` y `DIO`).

![Periféricos principales de entrada y salida](perf.jpeg)

### Elementos Auxiliares (Diagnóstico y Control Manual)
- **Semáforo LED de Estado (Pmod JC3, JC4, JC7):**
  - **LED Rojo (`red_led_0`):** Estado inicial o de reposo (`~hay_cafe && ~motores_girando`).
  - **LED Amarillo (`yellow_led_0`):** Alerta de fallo o atasco (`hay_cafe ^ motores_girando`), indica que hay café en la tolva pero el tambor no gira, o viceversa.
  - **LED Verde (`green_led_0`):** Operación nominal (`hay_cafe && motores_girando`), confirma presencia de grano y giro simultáneo del tambor.
- **LED RGB Indicador de Etapa (Pmod JC8–JC10):** Indica **Cian** durante la Etapa 1 (despulpado), **Naranja** (mezcla PWM) si se activa la Etapa 2 (pesado), y **alternancia cada $0.5\text{ s}$** cuando ambas etapas operan simultáneamente.
- **Pulsadores con Antirrebote Hardware ($50\text{ ms}$):** Paro de Etapa 1 (`JD7`), Paro General de emergencia (`JD8`) y activación de Etapa 2 (`JE8`).

### Evidencia del Montaje Mecánico y Electrónico

- **Sistema mecánico y actuación (`perif.png`):** Tambor despulpador horizontal acoplado al motorreductor DC y disco ranurado/magnético para realimentación de velocidad.

![Montaje mecánico del tambor y motorreductor](perif.png)

- **Interfaz electrónica de control (`Periféricos.jpeg`):** Visualización en tiempo real en display TM1637 de 4 dígitos (`0240` RPM), puente H L298N, pulsadores antirrebote, LED RGB de etapa y semáforo de diagnóstico.

![Periféricos electrónicos en protoboard](Periféricos.jpeg)

---

## 3. Arquitectura del sistema (PL + PS)

El sistema aprovecha la arquitectura heterogénea del **SoC Zynq-7000** combinando hardware determinista en tiempo real (**PL**) con supervisión y registro de datos en software (**PS**):

### A. Lógica Programable (PL — Verilog en Vivado a $125\text{ MHz}$)
El módulo `test_hc` opera sincronizado con el reloj maestro de cristal de **$125\text{ MHz}$** (`Pin K17`) y un reset síncrono general (`rst_0`), ejecutando en paralelo cinco subsistemas críticos:
1. **Acondicionamiento de pulsadores:** Sincronizadores de doble flip-flop y filtros antirrebote de $50\text{ ms}$ ($6,250,000\text{ ciclos}$) con lógica *toggle*.
2. **Controlador HC-SR04:** Genera pulsos `TRIG` de $10\text{ }\mu\text{s}$ ($1,250\text{ ciclos}$) cada $60\text{ ms}$ y convierte el ancho del pulso `ECHO` a centímetros mediante división entera (`contador_echo / 7250`).
3. **Generador PWM ($1\text{ kHz}$):** Al validar `hay_cafe` sin paros activos, entrega un ciclo útil del $60\%$ ($75,000 / 125,000\text{ ciclos}$) hacia los canales ENA y ENB del L298N.
4. **Watchdog de Atascos y Tacómetro:** Filtra las señales de ambos sensores Hall ($2\text{ ms}$). Cada flanco magnético recarga un temporizador *Watchdog* de $0.4\text{ s}$ ($50,000,000\text{ ciclos}$); si el tambor se traba, el contador llega a cero y dispara la alerta en el LED Amarillo. Paralelamente, cuenta pulsos de `M1` en ventanas de $1\text{ s}$ para obtener `rpm_actual`.
5. **Controlador Serial TM1637:** Máquina de estados finitos (`tm_step` `0` a `16`) que envía los comandos `0x40` (auto-incremento), `0xC0` (dirección + 4 dígitos BCD) y `0x8F` (brillo máximo).

### B. Procesador ARM Cortex-A9 (PS — C en Vitis)
El procesador ARM se comunica con la FPGA mediante el bloque IP **`AXI GPIO`** en modo dual:
- **Canal 1 (Entrada 32 bits — `ps_estado_out`):** El PS lee la telemetría empaquetada desde la PL cada $200\text{ ms}$ ($F_s = 5\text{ Hz}$), cumpliendo el criterio de Nyquist ($F_s > 2 \cdot F_{\max}$) para el llenado de la tolva sin *aliasing*.

| Rango de Bits | Señal en Verilog | Descripción |
| :--- | :--- | :--- |
| `Bits [13:0]` | `rpm_actual` | Velocidad del tambor en RPM (0 – 9999) |
| `Bits [27:14]` | `distancia_cm` | Distancia medida por el HC-SR04 en cm |
| `Bit 28` | `hay_cafe` | `1` si distancia $\le 15\text{ cm}$ y sin paros |
| `Bit 29` | `motores_girando` | `1` si los sensores Hall detectan movimiento activo |
| `Bit 30` | `detener_etapa1` | `1` si hay paro local, general o remoto activo |
| `Bit 31` | `etapa2_activa` | `1` si la Etapa 2 (pesado) está habilitada |

- **Canal 2 (Salida 1 bit — `ps_paro_in`):** Permite detener de emergencia la Etapa 1 directamente desde la consola serial UART.
- **Gestión en Memoria RAM y Consola UART:** Almacena hasta $500$ muestras (`RegistroDespulpado`) con marca de tiempo, distancia, RPM y tiempo acumulado en operación nominal (LED Verde), habilitando los comandos interactivos `[H]` (Reporte histórico), `[N]` (Gráfica de muestreo Nyquist), `[P]` (Paro remoto) y `[C]` (Reinicio de registros).

![Diagrama de flujo del sistema PL y PS](diagramaf.jpeg)

### Diagrama de Bloques Hardware/Software, FSM y Carta ASM (PL + PS)

Para ilustrar la integración completa entre el sistema de procesamiento ARM (`ZYNQ7 Processing System`), la interfaz `AXI GPIO` y el bloque lógico personalizado `test_hc` a $125\text{ MHz}$, se presentan el diagrama de bloques implementado en Vivado IP Integrator, el diagrama de estados (FSM) y la carta algorítmica (ASM) con las condiciones exactas de transición y salidas de control:

![Diagrama de bloques Zynq PL + PS en Vivado](diagrama_bloques.png)

![Diagrama FSM del control operativo](diagrama_fsm.jpeg)

![Carta ASM del control principal en PL](carta_asm.jpeg)

### C. Utilización de Recursos en Hardware (Vivado)
De acuerdo con el reporte de post-implementación en Vivado 2025.1 para el chip Zynq-7000 (`xc7z010clg400-1`), el sistema completo —integrando el módulo `test_hc`, el bloque `ZYNQ7 Processing System` y la interconexión `AXI GPIO`— presenta un consumo eficiente de recursos lógicos y finaliza con generación exitosa del bitstream (`write_bitstream Complete`):

| Recurso | Utilizados | Disponibles | Porcentaje de Uso | Función en el Diseño |
| :--- | :---: | :---: | :---: | :--- |
| **LUT** (Look-Up Tables) | 2,016 | 17,600 | **11.45 %** | Lógica combinacional de control, divisores y bus AXI4-Lite |
| **LUTRAM** | 72 | 6,000 | **1.20 %** | Memoria distribuida auxiliar de interconexión |
| **FF** (Flip-Flops) | 2,278 | 35,200 | **6.47 %** | Registros síncronos, contadores PWM, Watchdog y FSM TM1637 |
| **BRAM** (Block RAM) | 2 | 60 | **3.33 %** | Bloques de memoria interna del sistema |
| **IO** (Pines físicos) | 23 | 100 | **23.00 %** | Mapeo hacia sensores (HC-SR04, Hall), L298N, TM1637 y LEDs |

![Reporte de utilización de recursos en Vivado](porcentajesuso.png)

En la distribución física sobre la oblea (*Floorplan*), se observa el bloque duro del procesador ARM (en naranja) acoplado a las celdas lógicas configurables de la PL (en cian), sin violaciones de temporización:

![Distribución física en la oblea FPGA](UtilizacionFPGA.png)
### Repositorio de Archivos Fuente e Implementación

### Repositorio de Archivos Fuente e Implementación

Para facilitar la revisión y reproducción del diseño en Vivado y Vitis, los archivos del proyecto se encuentran disponibles directamente en este repositorio:

| Archivo | Categoría | Descripción Técnica |
| :--- | :--- | :--- |
| [`test_hc.v`](test_hc.v) | Código Fuente (PL) | Módulo principal en Verilog con control PWM, HC-SR04, Watchdog Hall y FSM TM1637. |
| [`main.c`](main.c) | Código Fuente (PS) | Aplicación en C (Vitis) para muestreo Nyquist, registro en RAM y consola UART. |
| [`pines_maq.xdc`](pines_maq.xdc) | Implementación | Archivo de restricciones físicas y asignación de pines Pmod (JC, JD, JE) y reloj. |
| [`logica_1_wrapper.xsa`](logica_1_wrapper.xsa) | Implementación | Plataforma de hardware exportada desde Vivado para la integración con Vitis. |
| [`controlador_PID.c`](controlador_PID.c) | Extensión (PS) | Prototipo de control Proporcional (P) en lazo cerrado para regulación de RPM desde el ARM. |e exportada desde Vivado para la integración con Vitis. |
---

## 4. Casos de prueba y resultados

Durante las pruebas experimentales sobre la tarjeta Zybo Z7 se verificaron los siguientes escenarios operativos:

| Caso de Prueba | Condición Física | Respuesta en PL (Hardware) | Respuesta en PS (Terminal Vitis) |
| :--- | :--- | :--- | :--- |
| **1. Reposo inicial** | Tolva vacía ($> 15\text{ cm}$), motor detenido | PWM en `0%`, display en `0000`, **LED Rojo** encendido. | Estado `ESPERA`, `T_Verde` detenido. |
| **2. Despulpado normal** | Ingreso de café ($\le 15\text{ cm}$) y giro libre del eje | PWM al `60%`, lectura de RPM en TM1637, **LED Verde** y **RGB Cian**. | Estado `VERDE(E1)`, incremento de `T_Verde` y cálculo de RPM promedio. |
| **3. Detección de atasco** | Café presente ($\le 15\text{ cm}$) pero rotor bloqueado manualmente | A los $0.4\text{ s}$ expira el *Watchdog* (`motores_girando = 0`), **LED Amarillo** encendido. | Alerta visual por caída de RPM a `0` con `hay_cafe = 1`. |
| **4. Paro remoto UART** | Presión de tecla `[P]` en la terminal serial | `ps_paro_in = 1` corta inmediatamente el PWM y reinicia medición. | Mensaje `PARO REMOTO DESDE PS: ACTIVADO`, estado `PARO`. |

---

## 5. Limitaciones y conclusiones

### Limitaciones y retos encontrados en la implementación
1. **Fallas internas y sentido de giro en los motorreductores:** Durante el montaje se presentaron fallas internas en los motorreductores que impidieron el arranque inicial del tambor. Además, se comprobó que, por inercia del sistema, lo más conveniente es que ambos motores operen simultáneamente y girar exactamente en el mismo sentido físico para evitar esfuerzos contrarios o bloqueos en el eje.
2. **Sensibilidad y distancia de montaje en los sensores Hall:** Para que los sensores de efecto Hall (`M1` y `M2`) registren los pulsos magnéticos de forma confiable y en tiempo real sin pérdida de conteo, es indispensable ubicar el sensor a la distancia mínima posible respecto al imán acoplado en el eje.
3. **Resolución de velocidad a bajas RPM:** Al calcular las RPM contando pulsos de `M1` en ventanas fijas de $1\text{ s}$ y multiplicando por $60$, la resolución mínima es de $60\text{ RPM}$. Para velocidades muy bajas convendría medir el período entre flancos.
4. **Simulación de Etapa 2:** La etapa de pesado se simula por medio de un pulsador e indicado en el RGB, dejando el espacio y la idea en futuras versiones de las etapas del procesamiento del café.

### Conclusiones
- **Beneficio real de integrar el procesador ARM (PS) con la FPGA (PL):** Delegar las tareas de supervisión y cálculo al procesador ARM Cortex-A9 potencia enormemente el sistema en lógica programable. Mientras la PL se encarga en paralelo de las tareas críticas en tiempo real (PWM a $1\text{ kHz}$, lectura ultrasónica y *Watchdog* de $0.4\text{ s}$), el PS aprovecha su capacidad de cómputo y memoria RAM para almacenar hasta $500$ muestras, gestionar comandos por consola UART y generar en menos de $2\text{ segundos}$ el análisis y gráfica de muestreo bajo el criterio de Nyquist-Shannon ($F_s = 5\text{ Hz}$), verificando la adquisición fiel de las variables del proceso sin *aliasing*.
- **Interfaz de control y diagnóstico remoto sin modificar el hardware:** El uso del PS facilita la interacción directa con el usuario mediante la terminal serial, permitiendo consultar el historial de tiempos efectivos de despulpado (`[H]`), reiniciar contadores (`[C]`) o ejecutar un paro de emergencia remoto (`[P]`) sin necesidad de alterar ni volver a compilar el diseño lógico de la FPGA.
- **Acoplamiento electromecánico y confiabilidad:** Las pruebas físicas demostraron que el control digital por sí solo no garantiza el funcionamiento si no existe un buen acople mecánico: asegurar el mismo sentido de giro en ambos motores para aprovechar la inercia del tambor y calibrar al mínimo la separación entre el imán y el sensor Hall fueron claves para lograr lecturas estables de RPM y una detección efectiva de atascos.
- **Ejecución simultánea en hardware (PL):** Debido a la versatilidad en Verilog sobre la FPGA, el control PWM de los motores, la lectura del ultrasonido, los sensores Hall y el display `TM1637` funcionan todos al mismo tiempo de forma independiente, sin que una tarea retrase o bloquee a las demás como ocurriría en un microcontrolador secuencial.
- - **Cálculo de algoritmos de control en el procesador ARM (PS):** Implementar un controlador Proporcional (`controlador_PID.c`) en C sobre el procesador ARM resulta mucho más sencillo y eficiente que diseñarlo en lógica combinacional dentro de la FPGA, ya que permite realizar operaciones matemáticas en punto flotante (`Kp * error`), ajustar referencias de velocidad (`setpoint`) en tiempo real y evaluar la respuesta del sistema sin consumir recursos lógicos adicionales de la PL ni tener que volver a sintetizar el hardware.
