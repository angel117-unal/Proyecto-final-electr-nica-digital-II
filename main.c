#include "xparameters.h"
#include "xgpio.h"
#include "xil_printf.h"
#include "xuartps_hw.h"
#include "sleep.h"

// Máscaras del bus de 32 bits ps_estado_out (Canal 1 de axi_gpio_0)
#define MASK_RPM        0x00003FFFU          // Bits [13:0]
#define SHIFT_DIST      14U
#define MASK_DIST       0x00003FFFU          // Bits [27:14]
#define BIT_HAY_CAFE    (1U << 28)           // Bit 28
#define BIT_MOT_GIRA    (1U << 29)           // Bit 29
#define BIT_PARO_ACT    (1U << 30)           // Bit 30
#define BIT_ETAPA2      (1U << 31)           // Bit 31

#define MAX_REGISTROS   500U
#define MUESTREO_MS     200U                 // 200 ms -> Fs = 5 Hz (Coincide con FPGA)

typedef struct {
    u32 segundo;
    u32 rpm;
    u32 dist_cm;
    u8  verde_activo;
} RegistroDespulpado;

XGpio Gpio;
RegistroDespulpado historial[MAX_REGISTROS];

// Nueva función para calcular Nyquist e imprimir la gráfica por terminal serial
void imprimir_grafica_nyquist(u32 total_regs) {
    xil_printf("\r\n================ TEORIA DE MUESTREO Y NYQUIST-SHANNON ================\r\n");
    xil_printf("Periodo de Muestreo  (Ts) : %u ms (0.%03u s)\r\n", MUESTREO_MS, MUESTREO_MS);
    xil_printf("Frecuencia Muestreo  (Fs) : %u Hz\r\n", 1000U / MUESTREO_MS);
    xil_printf("Frecuencia Max Proc. (Fmax): ~0.5 Hz (Llenado/vaciado lento de tolva)\r\n");
    xil_printf("Condicion de Nyquist : Fs (5 Hz) > 2*Fmax (1.0 Hz) -> CUMPLIDA (SIN ALIASING)\r\n");
    xil_printf("----------------------------------------------------------------------\r\n");
    xil_printf("GRAFICA DE MUESTREO DISCRETO (Distancia Nivel Tolva vs Muestras):\r\n");
    xil_printf("Dist(cm) | Visualizacion Temporal (Cada * es una muestra disctreta)\r\n");
    xil_printf("----------------------------------------------------------------------\r\n");

    u32 limite = (total_regs > 30) ? 30 : total_regs; // Graficar las primeras 30 muestras
    for (u32 i = 0; i < limite; i++) {
        xil_printf("%4ucm  | k=%2u [t=%u.%1us] ", 
                   (unsigned int)historial[i].dist_cm,
                   (unsigned int)i,
                   (unsigned int)((i * MUESTREO_MS) / 1000U),
                   (unsigned int)(((i * MUESTREO_MS) % 1000U) / 100U));

        // Imprimir barra según la distancia
        u32 barras = historial[i].dist_cm / 2U; 
        for (u32 j = 0; j < barras; j++) {
            xil_printf("-");
        }
        xil_printf("* (Ts=200ms)\r\n");
    }
    xil_printf("======================================================================\r\n\r\n");
}

void imprimir_historial(u32 total_regs, u32 ms_verde, u32 rpm_prom) {
    xil_printf("\r\n================ REPORTE DE PRODUCCION (RAM PS) ================\r\n");
    xil_printf("Total muestras guardadas : %u\r\n", (unsigned int)total_regs);
    xil_printf("Tiempo Etapa 1 (LED Verde): %u.%03u segundos\r\n",
               (unsigned int)(ms_verde / 1000U), (unsigned int)(ms_verde % 1000U));
    xil_printf("Velocidad promedio       : %u RPM\r\n", (unsigned int)rpm_prom);
    xil_printf("----------------------------------------------------------------\r\n");
    xil_printf(" #  | Tiempo | Dist(cm) |  RPM  | Estado Etapa 1\r\n");
    xil_printf("----------------------------------------------------------------\r\n");

    for (u32 i = 0; i < total_regs; i++) {
        xil_printf("%3u |  %4us |   %4u   | %5u | %s\r\n",
                   (unsigned int)(i + 1),
                   (unsigned int)historial[i].segundo,
                   (unsigned int)historial[i].dist_cm,
                   (unsigned int)historial[i].rpm,
                   historial[i].verde_activo ? "ACTIVA (VERDE)" : "INACTIVA");
    }
    xil_printf("================================================================\r\n\r\n");
}

int main(void) {
    if (XGpio_Initialize(&Gpio, XPAR_XGPIO_0_BASEADDR) != XST_SUCCESS) {
        xil_printf("Error inicializando AXI GPIO\r\n");
        return XST_FAILURE;
    }

    XGpio_SetDataDirection(&Gpio, 1, 0xFFFFFFFFU); // Canal 1: Entrada 32 bits
    XGpio_SetDataDirection(&Gpio, 2, 0x0U);        // Canal 2: Salida 1 bit (paro PS)
    XGpio_DiscreteWrite(&Gpio, 2, 0U);

    u32 ms_verde_acum = 0;
    u32 ms_total_acum = 0;
    u32 idx_reg = 0;
    u32 suma_rpm = 0;
    u32 muestras_verde = 0;
    u8  paro_remoto = 0;

    xil_printf("\r\n=== DESPULPADORA DE CAFE ZYNQ (PL + PS) ===\r\n");
    xil_printf("Comandos teclado: [H] Historial | [N] Grafica Nyquist | [P] Paro Remoto | [C] Limpiar\r\n\r\n");

    while (1) {
        if (XUartPs_IsReceiveData(STDOUT_BASEADDRESS)) {
            char tecla = (char)XUartPs_ReadReg(STDOUT_BASEADDRESS, XUARTPS_FIFO_OFFSET);
            if (tecla == 'h' || tecla == 'H') {
                u32 prom = (muestras_verde > 0) ? (suma_rpm / muestras_verde) : 0;
                imprimir_historial(idx_reg, ms_verde_acum, prom);
            } else if (tecla == 'n' || tecla == 'N') {
                imprimir_grafica_nyquist(idx_reg); // <--- NUEVA OPCION PARA SEÑALES II
            } else if (tecla == 'p' || tecla == 'P') {
                paro_remoto = !paro_remoto;
                XGpio_DiscreteWrite(&Gpio, 2, paro_remoto);
                xil_printf("\r\n>>> PARO REMOTO DESDE PS: %s <<<\r\n\r\n",
                           paro_remoto ? "ACTIVADO" : "DESACTIVADO");
            } else if (tecla == 'c' || tecla == 'C') {
                idx_reg = 0;
                ms_verde_acum = 0;
                ms_total_acum = 0;
                suma_rpm = 0;
                muestras_verde = 0;
                xil_printf("\r\n>>> HISTORIAL Y CRONOMETRO REINICIADOS <<<\r\n\r\n");
            }
        }

        u32 raw = XGpio_DiscreteRead(&Gpio, 1);

        u32 rpm        = raw & MASK_RPM;
        u32 dist_cm    = (raw >> SHIFT_DIST) & MASK_DIST;
        u8  hay_cafe   = (raw & BIT_HAY_CAFE) ? 1 : 0;
        u8  mot_gira   = (raw & BIT_MOT_GIRA) ? 1 : 0;
        u8  paro_act   = (raw & BIT_PARO_ACT) ? 1 : 0;
        u8  etapa2_act = (raw & BIT_ETAPA2)   ? 1 : 0;

        u8 verde_on = (hay_cafe && mot_gira && !paro_act) ? 1 : 0;

        if (verde_on) {
            ms_verde_acum += MUESTREO_MS;
            suma_rpm += rpm;
            muestras_verde++;
        }

        u32 seg_transcurridos = ms_total_acum / 1000U;
        if (idx_reg < MAX_REGISTROS) {
            historial[idx_reg].segundo      = seg_transcurridos;
            historial[idx_reg].rpm          = rpm;
            historial[idx_reg].dist_cm      = dist_cm;
            historial[idx_reg].verde_activo = verde_on;
            idx_reg++;
        }

        u32 rpm_prom = (muestras_verde > 0) ? (suma_rpm / muestras_verde) : 0;

        xil_printf("[%us] Estado: %s | Dist: %ucm | RPM: %u (Prom: %u) | T_Verde: %u.%03us | Regs: %u\r\n",
                   (unsigned int)seg_transcurridos,
                   paro_act ? "PARO" : (verde_on ? "VERDE(E1)" : (etapa2_act ? "ETAPA_2" : "ESPERA")),
                   (unsigned int)dist_cm,
                   (unsigned int)rpm,
                   (unsigned int)rpm_prom,
                   (unsigned int)(ms_verde_acum / 1000U),
                   (unsigned int)(ms_verde_acum % 1000U),
                   (unsigned int)idx_reg);

        usleep(MUESTREO_MS * 1000U);
        ms_total_acum += MUESTREO_MS;
    }

    return 0;
}