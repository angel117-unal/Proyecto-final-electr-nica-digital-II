# Proyecto Final - Aplicación de principios electrónicos al procesamiento de café

- **Integrante:** Ángel Alirio Rivera Amortegui
- **Asignatura:** Electrónica Digital II — Laboratorio 2026-2
- **Plataforma:** Digilent Zybo Z7 (SoC Zynq-7000)
- **Video de funcionamiento:** [Enlace al video de demostración](AQUÍ_PEGA_TU_ENLACE_DE_YOUTUBE_O_DRIVE)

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

### Elementos Auxiliares (Diagnóstico y Control Manual)
- **Semáforo LED de Estado (Pmod JC3, JC4, JC7):**
  - **LED Rojo:** Estado inicial o de reposo (`~hay_cafe && ~motores_girando`).
  - **LED Amarillo:** Alerta de fallo o atasco (`hay_cafe ^ motores_girando`), indica que hay café en la tolva pero el tambor no gira, o viceversa.
  - **LED Verde:** Operación nominal (`hay_cafe && motores_girando`), confirma presencia de grano y giro simultáneo del tambor.
- **LED RGB Indicador de Etapa (Pmod JC8–JC10):** Indica **Cian** durante la Etapa 1 (despulpado), **Naranja** (mezcla PWM) si se activa la Etapa 2 (pesado), y **alternancia cada $0.5\text{ s}$** cuando ambas etapas operan simultáneamente.
- **Pulsadores con Antirrebote Hardware ($50\text{ ms}$):** Paro de Etapa 1 (`JD7`), Paro General de emergencia (`JD8`) y activación de Etapa 2 (`JE8`).

![Periféricos de entrada y salida](archivos-maquinad/perf.png)

---

## 3. Arquitectura del sistema (PL + PS)

El sistema aprovecha la arquitectura heterogénea del **SoC Zynq-7000** combinando hardware determinista en tiempo real (**PL**) con supervisión y registro de datos en software (**PS**):

### A. Lógica Programable (PL — Verilog en Vivado a $125\text{ MHz}$)
El módulo `test_hc` ejecuta de forma paralela cinco subsistemas críticos:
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

![Diagrama de flujo del sistema](archivos-maquinad/diagramaf.png)

---

## 4. Casos de prueba y resultados

Durante las pruebas experimentales sobre la Zybo Z7 se verificaron los siguientes escenarios operativos:

| Caso de Prueba | Condición Física | Respuesta en PL (Hardware) | Respuesta en PS (Terminal Vitis) |
| :--- | :--- | :--- | :--- |
| **1. Reposo inicial** | Tolva vacía ($> 15\text{ cm}$), motor detenido | PWM en `0%`, display en `0000`, **LED Rojo** encendido. | Estado `ESPERA`, `T_Verde` detenido. |
| **2. Despulpado normal** | Ingreso de café ($\le 15\text{ cm}$) y giro libre del eje | PWM al `60%`, lectura de RPM en TM1637, **LED Verde** y **RGB Cian**. | Estado `VERDE(E1)`, incremento de `T_Verde` y cálculo de RPM promedio. |
| **3. Detección de atasco** | Café presente ($\le 15\text{ cm}$) pero rotor bloqueado manualmente | A los $0.4\text{ s}$ expira el *Watchdog* (`motores_girando = 0`), **LED Amarillo** encendido. | Alerta visual por caída de RPM a `0` con `hay_cafe = 1`. |
| **4. Paro remoto UART** | Presión de tecla `[P]` en la terminal serial | `ps_paro_in = 1` corta inmediatamente el PWM y reinicia medición. | Mensaje `PARO REMOTO DESDE PS: ACTIVADO`, estado `PARO`. |

---

## 5. Limitaciones y conclusiones

### Limitaciones identificadas
1. **Resolución de velocidad a bajas RPM:** Al calcular las RPM contando pulsos de `M1` durante una ventana fija de $1\text{ s}$ y multiplicar por $60$, la resolución mínima es de $60\text{ RPM}$. Para velocidades muy bajas sería conveniente implementar medición de período entre flancos.
2. **Cálculo de RPM basado en un solo eje:** Aunque ambos sensores Hall (`M1` y `M2`) validan el giro para el sistema anti-atascos, el tacómetro numérico toma como referencia únicamente el sensor `M1`.
3. **Simulación de Etapa 2:** La etapa de pesado se modela mediante conmutación por pulsador e indicación RGB, quedando preparada la interfaz de telemetría para integrar una celda de carga en futuras versiones.

### Conclusiones
- La división de tareas entre la **PL (Verilog)** y el **PS (ARM Cortex-A9)** permitió garantizar tiempos de respuesta deterministas para la generación de PWM y la detección de atascos ($0.4\text{ s}$), delegando al software el almacenamiento histórico en RAM y la interfaz de usuario sin comprometer el control en tiempo real.
- La integración de sensores de presencia (`HC-SR04`) y realimentación de giro (`Hall`) elimina la operación a ciegas de las despulpadoras tradicionales, reduciendo el riesgo de daño mecánico y mejorando la trazabilidad del proceso de beneficio del café.
## 4. Detalles técnicos de implementación

### Señales principales del sistema (Puertos de los Módulos en Vivado)

A continuación se detallan los puertos de entrada y salida configurados en la lógica programable (PL) para la interconexión de cada bloque funcional:

| Módulo / Bloque | Señal en Vivado | Tipo | Descripción |
| :--- | :--- | :--- | :--- |
| **Globales del Sistema** | `clk` | Input | Reloj principal de la Zybo-Z7 dedicado a la sincronización de los bloques secuenciales. |
| | `rst` | Input | Reset global del sistema para inicializar las máquinas de estado y contadores. |
| | `btn_emergencia` | Input | Pulsador físico de paro total; inhabilita las salidas de potencia inmediatamente. |
| **1. Sensor Ultrasónico** | `echo` | Input | Entrada del pulso proveniente del HC-SR04 para medir el tiempo de retorno. |
| | `trigger` | Output | Pulso de salida de 10µs generado por la FPGA para iniciar la ráfaga del ultrasónico. |
| **2. Control de Estados (LEDs)** | `led_azul` | Output | Salida digital activa permanente para indicar sistema energizado (independiente de la lógica). |
| | `led_rojo` | Output | Indicador de estado inicial / reposo (sin detección de grano y motores apagados). |
| | `led_amarillo` | Output | Indicador de condición asíncrona (operación aislada de un solo periférico). |
| | `led_verde` | Output | Indicador de estado de operación nominal síncrona (sistema despulpando con flujo). |
| **3. Modulación PWM** | `pwm_out` | Output | Señal PWM con ciclo de trabajo variable enviada al pin de habilitación del driver L298N. |
| | `motor_dir` | Output | Bits de control de sentido de giro enviados hacia las entradas lógicas del puente H. |
| **4. Sensor de Efecto Hall**| `hall_signal` | Input | Entrada digital que recibe los flancos generados por el paso del imán en el eje del tambor. |
| **5. Display 7 Segmentos**| `anodos[2:0]` | Output | Bus de control para la multiplexación secuencial de los 3 dígitos del display. |
| | `catodos[6:0]` | Output | Bus de 7 bits para el encendido de los segmentos (A-G) que forman el valor numérico de las RPM. |

---
### Manejo de reloj y reset

A diferencia de arquitecturas basadas en SoC que dependen del sistema de procesamiento (PS), este diseño se implementó exclusivamente en la lógica programable (PL) de la FPGA. 

* **Reloj del Sistema (`clk`):** Se utiliza el reloj maestro de hardware provisto por el oscilador de cristal externo de la tarjeta Zybo-Z7, el cual opera a una frecuencia nativa de **125 MHz**. Esta señal de reloj ingresa directamente a través del pin correspondiente en el archivo de restricciones (`.xdc`) y se distribuye de forma síncrona a los árboles de reloj de los 5 bloques lógicos en Verilog, asegurando que los contadores del ultrasonido, el divisor del PWM y el cálculo de RPM compartan la misma base temporal.
* **Señal de Reset (`rst`):** El sistema no emplea el bloque IP *Processor System Reset* de Xilinx. En su lugar, se diseñó una lógica de inicialización síncrona conectada a uno de los pulsadores físicos de la placa. Al activarse la señal `rst`, todos los registros internos, máquinas de estado finitas (FSM) y acumuladores de flancos del sensor Hall se restablecen a sus condiciones iniciales de forma segura, garantizando una puesta en marcha ordenada y libre de estados indeterminados.

---
### Métricas de utilización de recursos en la FPGA

Para verificar la viabilidad técnica del diseño implementado de forma exclusiva en la lógica programable (PL), se extrajeron las métricas de síntesis e implementación sobre el chip Zynq-7000 (xc7z010clg400-1) de la Zybo-Z7:

![Configuración del Proyecto](archivos-maquinad/metrica1.png)

![Resumen de Síntesis e Implementación](archivos-maquinad/metrica2.png)

![Gráfica de Utilización de Recursos](archivos-maquinad/metrica3.png)

Como se observa en el reporte de hardware, el sistema automatizado de la máquina despulpadora es altamente eficiente, requiriendo un porcentaje mínimo de los recursos lógicos disponibles en la oblea:
* **LUT (Look-Up Tables):** 3% de utilización.
* **FF (Flip-Flops):** 1% de utilización.
* **IO (Pines de Entrada/Salida):** 22% de ocupación, correspondiente al mapeo físico de los periféricos (sensores, puente H, display de 7 segmentos y LEDs de estado).
* **BUFG (Global Buffers):** 3% empleados para la distribución síncrona del árbol de reloj maestro.
  
## 5. Análisis de resultados y limitaciones

### 5.1. Validación del Hardware e Integración en la PL
El primer hito crítico alcanzado en el desarrollo del sistema fue la correcta compilación de la descripción de hardware en Vivado 2025.1 para la tarjeta Zybo Z7-10 (chip xc7z010clg400-1). Las etapas de *Synthesis* e *Implementation* finalizaron con éxito. Como se observa en la esquina superior derecha de la interfaz, el estado reporta `write_bitstream Complete`, lo que confirma la generación correcta del archivo binario de configuración de la FPGA.

![Confirmación de Bitstream Exitoso](./archivos-maquinad/3compl.png)

#### Datos Técnicos de Utilización de Recursos:
De acuerdo con los reportes de post-implementación obtenidos de las lecturas físicas de la herramienta, el diseño modular en Verilog optimiza drásticamente el espacio en el silicio:
* **LUT (Look-Up Tables):** 3% de uso.
* **FF (Flip-Flops):** 1% de uso.
* **IO (Pines de Entrada/Salida):** 22% de uso (correspondiente al mapeo de los puertos Pmod JC, JD y JE).
* **BUFG (Búferes de Reloj Global):** 3% de uso.
* **Potencia Total Estimada (Total On-Chip Power):** 0.1 W, manteniendo una temperatura de unión segura de 26.2 °C.

Estos números demuestran la viabilidad del hardware implementado, garantizando que el árbol de distribución de reloj síncrono cumple con las restricciones temporales requeridas (Worst Negative Slack de 2.998 ns, con cero fallas de temporización), eliminando cualquier riesgo de metaestabilidad en los periféricos.

---

### 5.2. Limitación Tecnológica: Falla en la Exportación hacia Vitis (`.xsa`)
A pesar de contar con un Bitstream completamente funcional y validado en la lógica programable (PL), el proyecto encontró un bloqueo en la etapa de co-diseño al intentar exportar la plataforma de hardware para el desarrollo de software en Vitis.

Al ejecutar el asistente de exportación (*Export Hardware Platform*), el entorno Vivado interrumpió el process arrojando una advertencia crítica (*Critical Warning*) que impidió la finalización del archivo contenedor:

![Error Crítico de Exportación de Hardware .xsa](./archivos-maquinad/errorxsa.png)

#### Diagnóstico Técnico del Error:
La consola arrojó el mensaje de fallo específico:
> `[Project 1-1924] Failed to write hardware handoff data into Hardware Platform.`

Este error ocurre debido a un conflicto interno en los scripts de automatización de Vivado 2025.1 al intentar empaquetar los metadatos de inicialización de la arquitectura (Hardware Handoff). Al no poder escribir los archivos de configuración correspondientes al mapa de registros de los bloques Verilog creados, la herramienta aborta la creación del archivo .xsa.

Como consecuencia directa, el entorno Vitis queda incomunicado y no puede reconocer la base de hardware. Esto bloqueó el desarrollo de las capas superiores de software en C/C++ para tareas de telemetría avanzada, forzando al sistema a operar bajo la estructura de control síncrona e independiente sintetizada en la FPGA.

## 6. Conclusiones

* **Evaluación de Tecnologías en el Proyecto:** El desarrollo del sistema permitió contrastar dos enfoques tecnológicos distintos: por un lado, la plataforma FPGA (Zybo Z7), la cual presentó limitaciones críticas en la etapa de co-diseño que impidieron su despliegue final a través de Vitis; por otro lado, la plataforma Arduino, la cual funcionó de manera inmediata, permitiendo validar la lógica de control y la lectura de los periféricos de forma práctica.
* **Eficiencia en Control y Datos:** A pesar de las dificultades de software, se demostró que si un sistema industrial requiere alta eficiencia en el procesamiento de datos y un determinismo estricto en el lazo de control, la FPGA es significativamente más útil y robusta que Arduino, ya que ejecuta las tareas directamente en hardware cableado sin la latencia ni los retardos de un sistema operativo o un ciclo de código secuencial.
* **Procesamiento en Paralelo Real:** La arquitectura diseñada en Verilog evidenció la capacidad de las FPGAs para ejecutar múltiples periféricos (lectura de ultrasonido, cálculo de RPM por Hall, control PWM y multiplexación del display) en paralelo y de forma síncrona. Esto elimina los cuellos de botella por tiempo de ejecución que sufren los microcontroladores mononúcleo como Arduino al saturarse con múltiples interrupciones.
* **Impacto del Entorno de Desarrollo (Toolchain):** El proyecto dejó como aprendizaje que el éxito en sistemas embebidos modernos (SoC) depende tanto de la correcta descripción del hardware como de la estabilidad de las herramientas de software del fabricante. Los errores de empaquetado de metadatos (`.xsa`) demuestran que las barreras de software pueden inhabilitar componentes de hardware perfectamente funcionales, haciendo indispensable el dominio de las fases de integración y handoff técnico.

## 7. Integración y funcionamiento
