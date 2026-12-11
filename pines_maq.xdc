## Clock Signal de la Zybo Z7 (125 MHz)
set_property -dict {PACKAGE_PIN K17 IOSTANDARD LVCMOS33} [get_ports clk_0]
create_clock -period 8.000 -name sys_clk_pin -waveform {0.000 4.000} -add [get_ports clk_0]

## =========================================================================
## Pmod Header JC - Sensor Ultrasónico, Semáforo Completo, RGB y Pulsadores
## =========================================================================
set_property -dict {PACKAGE_PIN V15 IOSTANDARD LVCMOS33} [get_ports trig_0]
set_property -dict {PACKAGE_PIN W15 IOSTANDARD LVCMOS33} [get_ports ech_0]
set_property -dict {PACKAGE_PIN T11 IOSTANDARD LVCMOS33} [get_ports red_led_0]
set_property -dict {PACKAGE_PIN T10 IOSTANDARD LVCMOS33} [get_ports yellow_led_0]
set_property -dict {PACKAGE_PIN W14 IOSTANDARD LVCMOS33} [get_ports green_led_0]
set_property -dict { PACKAGE_PIN Y14   IOSTANDARD LVCMOS33 } [get_ports { rgb_r_0 }];          # Pin 8 JC: LED RGB Rojo
set_property -dict { PACKAGE_PIN T12   IOSTANDARD LVCMOS33 } [get_ports { rgb_g_0 }];          # Pin 9 JC: LED RGB Verde
set_property -dict { PACKAGE_PIN U12   IOSTANDARD LVCMOS33 } [get_ports { rgb_b_0 }];         # Pin 10 JC: LED RGB Azul

## =========================================================================
## Pmod Header JD - Actuadores, Puente H y Pulsadores de Paro
## =========================================================================
set_property -dict { PACKAGE_PIN T14   IOSTANDARD LVCMOS33 } [get_ports { pwm_ena_0 }];          # Pin 1 JD: ENA Motor 1
set_property -dict { PACKAGE_PIN T15   IOSTANDARD LVCMOS33 } [get_ports { pwm_enb_0 }];          # Pin 2 JD: ENB Motor 2
set_property -dict { PACKAGE_PIN P14   IOSTANDARD LVCMOS33 } [get_ports { m1_in1_0 }];           # Pin 3 JD: IN1 L298N
set_property -dict { PACKAGE_PIN R14   IOSTANDARD LVCMOS33 } [get_ports { m1_in2_0 }];           # Pin 4 JD: IN2 L298N
set_property -dict { PACKAGE_PIN U14   IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports { btn_emergencia_0 }];   # Pin 7 JD: Paro Etapa
set_property -dict { PACKAGE_PIN U15   IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports { btn_paro_general_0 }]; # Pin 8 JD: Paro General
set_property -dict { PACKAGE_PIN V17   IOSTANDARD LVCMOS33 } [get_ports { m2_in3_0 }];           # Pin 9 JD: IN3 L298N
set_property -dict { PACKAGE_PIN V18   IOSTANDARD LVCMOS33 } [get_ports { m2_in4_0 }];           # Pin 10 JD: IN4 L298N

## =========================================================================
## Pmod Header JE - Display TM1637 (4 dígitos), Sensores Hall y Reset
## =========================================================================
set_property -dict { PACKAGE_PIN V12   IOSTANDARD LVCMOS33 DRIVE 16 SLEW FAST } [get_ports { tm1637_clk_0 }]; # Pin 1 JE: CLK Display 4 dígitos
set_property -dict { PACKAGE_PIN W16   IOSTANDARD LVCMOS33 DRIVE 16 SLEW FAST } [get_ports { tm1637_dio_0 }]; # Pin 2 JE: DIO Display 4 dígitos
set_property -dict { PACKAGE_PIN J15   IOSTANDARD LVCMOS33 PULLUP true } [get_ports { hall_m1_0 }]; # Pin 3 JE: Sensor Hall M1
set_property -dict { PACKAGE_PIN H15   IOSTANDARD LVCMOS33 PULLUP true } [get_ports { hall_m2_0 }]; # Pin 4 JE: Sensor Hall M2
set_property -dict { PACKAGE_PIN V13   IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports { rst_0 }];   # Pin 7 JE: Reset General
set_property -dict { PACKAGE_PIN W13   IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports { btn_etapa2_0 }]; # Pin 8 JE: Pulsador Etapa 2 (Pesado)


## =========================================================================
