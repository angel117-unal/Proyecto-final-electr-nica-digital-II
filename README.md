# Proyecto Final -Aplicación de principios electrónicos al procesamiento de café

* **Integrante:** Ángel Alirio Rivera Amortegui
* 2026-2

---

## Índice
- [Planteamiento del problema y objetivos]
- [Planteamiento del problema y objetivos]
- [Diseño e implementación técnica]
- [Sustentación técnica]
- [Documentación y repositorio]
- [Conclusiones]

---

## 1. Planteamiento del problema y objetivos

### Planteamiento del problema
El funcionamiento de las máquinas despulpadoras de café de cilindro horizontal apenas ha variado desde la década de 1910, dependiendo de un proceso manual y empírico. Esta falta de control técnico impacta de manera directa a los pequeños y medianos productores, quienes enfrentan altos costos operativos por la necesidad de contratar mano de obra externa ("jornal"), sumado a un uso ineficiente y no sostenible del recurso hídrico durante la etapa de lavado del grano.

A nivel técnico, la operación manual genera un esfuerzo físico extremo que expone a la máquina a constantes atascos mecánicos e interrupciones en su línea de procesamiento. La ausencia de un sistema de monitoreo en tiempo real impide predecir o detectar estas fallas de forma precisa, anulando cualquier posibilidad de realizar un mantenimiento preventivo según las condiciones reales de trabajo.

Como consecuencia directa de estas deficiencias técnicas y de eficiencia, la calidad final de la almendra se ve gravemente comprometida. Las paradas imprevistas exponen el grano a tiempos de fermentación no controlados, provocando daños irreversibles que alteran el aroma y el sabor del café. Esta falta de tecnificación impide a los productores estandarizar sus procesos bajo los exigentes estándares de calidad del mercado.


### Objetivo General
Diseñar e implementar un sistema de control digital para la automatización de la primera etapa del despulpado de café.

### Objetivos específicos
*Desarrollar el sistema de control para el accionamiento automático del tambor despulpador a partir de la detección de café..
* Monitorear la operación del tambor mediante el uso del encoder para evaluar su velocidad.
* Establecer un sistema de detección de fallas y atascos, utilizando señales del sensor y del encoder, con indicación mediante LEDs.
* Desarrollar la microarquitectura en FPGA para el control automatizado de la primera etapa del despulpado.

### Periféricos de Entrada y Salida

Para cumplir con los objetivos del sistema automatizado, se definieron los siguientes periféricos de hardware interconectados con la FPGA:

#### Periféricos de entrada
* **Sensor Ultrasonido (HC-SR04):** Encargado de la detección de café en la etapa inicial.
* **Encoder:** Encargado de medir la velocidad de rotación del tambor despulpador.

#### Periféricos de salida
* **Señal PWM:** Modulación por ancho de pulsos dedicada al control del driver de potencia (L298N).
* **Motorreductores:** Actuadores mecánicos responsables del movimiento físico del tambor.
* **LED VERDE:** Indicador visual de que tanto el sensor ultrasónico como el tambor despulpador operan.
* **LED AMARILLO:** Indicador visual de que solo el sensor ultrasónico ó el tambor despulpador opera.
* **LED ROJO:** Indicador visual de que ni sensor ultrasónico ni tambor despulpador operan, es el estado inicial del sistema

![Periféricos de entrada y salida](archivos-maquinad/perf.png)

### Alcance de este Proyecto

El sistema desarrollado contempla la automatización y monitoreo de la primera etapa del despulpado de café mediante la implementación de:

1. **sensor ultrasónico **HC-SR04** (Entrada):** Se implementa un sensor ultrasónico **HC-SR04** ubicado estratégicamente en la tolva (parte superior de la máquina) con el fin de detectar en tiempo real el movimiento y la caída del flujo de café.
2. **Control de actuación del PWM (Procesamiento y Salida):** Al recibir la señal de presencia de grano desde el sensor, la microarquitectura de la FPGA genera las señales de modulación por ancho de pulsos (**PWM**) dirigidas al puente H (driver L298N) para accionar los motorreductores y dar inicio al movimiento del tambor despulpador.
3. **Monitoreo de Velocidad con un sensor Hall (Feedback):** Una vez el sistema entra en régimen de operación normal, se emplea un **sensor de efecto Hall** en conjunto con un imán acoplado mecánicamente al eje (configurando el sistema de encoder). Este arreglo mide la velocidad de rotación de los tambores.
4. **Visualización de RPM con un **7 segmentos de 3 dígitos**. :** Los datos capturados por el sensor Hall son procesados internamente para calcular las revoluciones por minuto (**RPM**), las cuales se despliegan dinámicamente al usuario a través de un visualizador de **7 segmentos de 3 dígitos**.
5. **Máquina de Estados e Indicadores LED:** El comportamiento global de la etapa se gestiona mediante una máquina de estados finitos, cuyos cambios se visualizan a través de tres LEDs de diagnóstico:
   * **LED ROJO:** Indica el estado inicial o de reposo del sistema; señala que ni el sensor ultrasónico ni el tambor despulpador están operando.
   * **LED AMARILLO:** Indica un estado de transición o alerta, donde únicamente el sensor ultrasónico *ó* el tambor despulpador se encuentran operando de forma aislada.
   * **LED VERDE:** Indica el estado de funcionamiento nominal y óptimo; confirma que tanto el sensor ultrasónico como el tambor despulpador operan simultáneamente en régimen síncrono.

## 3. Arquitectura del sistema

El sistema fue implementado sobre la tarjeta de desarrollo **Zybo-Z7**, utilizando tanto la lógica programable (**PL**)  como la lógica sencuencial (**PS**) del SoC Zynq-7000. Para el diseño en hardware se realizó en **Vivado** mediante un diagrama de bloques interconectados que procesan las señales en tiempo real, y para el diseño de sofware se realizó en **vitis** mediante programación en c usando el ARM.

1.**sensor ultrasónico** **HC-SR04**: Detecta caída de café
2. **Control de estados** : LEDs Verde / Amarillo / Rojo
3. **Señal PWM al L298N**:  Motorreductores del Tambor
4. **Sensor de Efecto Hall + Imán**: Mide giros del motor
5. **Display 7 Segmentos de 3 Dígitos**: Envía RPM calculadas

A continuación se presenta el diagrama de flujo detallado que describe la secuencia de control, la máquina de estados con los indicadores LED y la lectura de los periféricos del sistema implementado:

![Diagrama de flujo del sistema](archivos-maquinad/diagramaf.png)

El diagrama muestra cómo la FPGA gestiona el sistema mediante un ciclo de muestreo síncrono en la lógica programable (PL). Inicialmente, el estado de energía es reflejado de forma independiente por el **LED Azul**, mientras la lógica de control evalúa el pin del pulsador de emergencia para inhabilitar las salidas en caso de activación. En operación normal, el módulo del **sensor ultrasónico HC-SR04** mide el tiempo de eco en la tolva; ante la ausencia de grano, el sistema permanece en reposo indexando el **LED Rojo**. Al detectar la caída de café, la FPGA conmuta su máquina de estados y genera la **señal PWM** hacia el driver **L298N**, activando los **motorreductores del tambor**. El **control de estados** visual se determina dinámicamente: se activa el **LED Amarillo** si solo opera un periférico (ultrasónico o tambor de forma aislada), o el **LED Verde** al consolidarse la operación nominal simultánea. Finalmente, el bloque de captura procesa los pulsos del **sensor de efecto Hall e imán** en el eje, calcula la frecuencia de rotación para convertirla a RPM y actualiza los pines del **display de 7 segmentos de 3 dígitos** antes de reiniciar el ciclo.

------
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
