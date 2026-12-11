module test_hc (
    input  wire clk_0,              // Pin K17 (125 MHz)
    input  wire rst_0,              // Pin V13 (Pin 7 JE - Reset General con PULLDOWN)
    input  wire btn_emergencia_0,   // Pin U14 (Pin 7 JD - Paro Etapa 1 con PULLDOWN)
    input  wire btn_paro_general_0, // Pin U15 (Pin 8 JD - Paro General Todo el Proceso con PULLDOWN)
    output wire trig_0,             // Pin V15 (Pin 1 JC)
    input  wire ech_0,              // Pin W15 (Pin 2 JC)
    output wire red_led_0,          // Pin T11 (Pin 3 JC)
    output wire yellow_led_0,       // Pin T10 (Pin 4 JC)
    output wire green_led_0,        // Pin W14 (Pin 7 JC)
    output wire rgb_r_0,            // Pin Y14 (Pin 8 JC)
    output wire rgb_g_0,            // Pin T12 (Pin 9 JC)
    output wire rgb_b_0,            // Pin U12 (Pin 10 JC)
    output wire pwm_ena_0,          // Pin T14 (Pin 1 JD - ENA L298N)
    output wire m1_in1_0,           // Pin P14 (Pin 3 JD - IN1 L298N)
    output wire m1_in2_0,           // Pin R14 (Pin 4 JD - IN2 L298N)
    output wire pwm_enb_0,          // Pin T15 (Pin 2 JD - ENB L298N)
    output wire m2_in3_0,           // Pin V17 (Pin 9 JD - IN3 L298N)
    output wire m2_in4_0,           // Pin V18 (Pin 10 JD - IN4 L298N)
    output wire tm1637_clk_0,       // Pin V12 (Pin 1 JE - CLK Display)
    inout  wire tm1637_dio_0,       // Pin W16 (Pin 2 JE - DIO Display)
    input  wire hall_m1_0,          // Pin J15 (Pin 3 JE - Sensor Hall M1)
    input  wire hall_m2_0,          // Pin H15 (Pin 4 JE - Sensor Hall M2)
    input  wire btn_etapa2_0,       // Pin W13 (Pin 8 JE - Pulsador Etapa 2 con PULLDOWN)
    input  wire ps_paro_in,         // Orden de paro remoto desde el PS (ARM)
    output wire [31:0] ps_estado_out // Bus de 32 bits con toda la telemetría hacia el PS
);


    // =========================================================================
    // 0A. PULSADOR 1: PARO DE ETAPA 1 (JD7) - Antirrebote 50 ms + Toggle
    // =========================================================================
    reg btn_et_s1 = 1'b0, btn_et_s2 = 1'b0;
    always @(posedge clk_0) begin
        btn_et_s1 <= btn_emergencia_0;
        btn_et_s2 <= btn_et_s1;
    end

    reg [22:0] deb_et_cnt   = 23'd0;
    reg        btn_et_est   = 1'b0;
    reg        btn_et_prev  = 1'b0;
    reg        paro_etapa_1 = 1'b0;

    always @(posedge clk_0) begin
        if (rst_0) begin
            deb_et_cnt   <= 23'd0;
            btn_et_est   <= 1'b0;
            btn_et_prev  <= 1'b0;
            paro_etapa_1 <= 1'b0;
        end else begin
            btn_et_prev <= btn_et_est;
            if (btn_et_s2 != btn_et_est) begin
                if (deb_et_cnt >= 23'd6_250_000) begin
                    btn_et_est <= btn_et_s2;
                    deb_et_cnt <= 23'd0;
                end else
                    deb_et_cnt <= deb_et_cnt + 1'b1;
            end else
                deb_et_cnt <= 23'd0;

            if (btn_et_est && !btn_et_prev)
                paro_etapa_1 <= ~paro_etapa_1;
        end
    end

    // =========================================================================
    // 0B. PULSADOR 2: PARO GENERAL DEL PROCESO (JD8) - Antirrebote 50 ms + Toggle
    // =========================================================================
    reg btn_pg_s1 = 1'b0, btn_pg_s2 = 1'b0;
    always @(posedge clk_0) begin
        btn_pg_s1 <= btn_paro_general_0;
        btn_pg_s2 <= btn_pg_s1;
    end

    reg [22:0] deb_pg_cnt          = 23'd0;
    reg        btn_pg_est          = 1'b0;
    reg        btn_pg_prev         = 1'b0;
    reg        paro_general_activo = 1'b0;

    always @(posedge clk_0) begin
        if (rst_0) begin
            deb_pg_cnt          <= 23'd0;
            btn_pg_est          <= 1'b0;
            btn_pg_prev         <= 1'b0;
            paro_general_activo <= 1'b0;
        end else begin
            btn_pg_prev <= btn_pg_est;
            if (btn_pg_s2 != btn_pg_est) begin
                if (deb_pg_cnt >= 23'd6_250_000) begin
                    btn_pg_est <= btn_pg_s2;
                    deb_pg_cnt <= 23'd0;
                end else
                    deb_pg_cnt <= deb_pg_cnt + 1'b1;
            end else
                deb_pg_cnt <= 23'd0;

            if (btn_pg_est && !btn_pg_prev)
                paro_general_activo <= ~paro_general_activo;
        end
    end

    wire detener_etapa1 = paro_etapa_1 || paro_general_activo || ps_paro_in;

        // =========================================================================
    // 1. SENSOR ULTRASÓNICO HC-SR04 (Detección de café <= 15 cm)
    // =========================================================================
    reg ech_s1 = 1'b0, ech_s2 = 1'b0, ech_prev = 1'b0;
    always @(posedge clk_0) begin
        ech_s1   <= ech_0;
        ech_s2   <= ech_s1;
        ech_prev <= ech_s2;
    end

    reg [24:0] timer_ciclo = 25'd0;
    always @(posedge clk_0) begin
        if (rst_0 || detener_etapa1 || timer_ciclo >= 25'd7_500_000)
            timer_ciclo <= 25'd0;
        else
            timer_ciclo <= timer_ciclo + 1'b1;
    end

    assign trig_0 = (!detener_etapa1) && (timer_ciclo < 25'd1250);

    reg [23:0] contador_echo = 24'd0;
    reg [13:0] distancia_cm  = 14'd400;

    always @(posedge clk_0) begin
        if (rst_0 || detener_etapa1 || timer_ciclo == 25'd0) begin
            contador_echo <= 24'd0;
            if (rst_0 || detener_etapa1)
                distancia_cm <= 14'd400;
        end else if (ech_s2) begin
            if (contador_echo < 24'd4_000_000)
                contador_echo <= contador_echo + 1'b1;
        end else if (ech_prev && !ech_s2) begin
            distancia_cm <= contador_echo / 24'd7250;
        end
    end

    wire hay_cafe = (!detener_etapa1) && (distancia_cm > 14'd0 && distancia_cm <= 14'd15);

    // =========================================================================
    // 2. PWM MOTORES A y B (1 kHz como Arduino, 60% Duty Cycle, Sincronizados)
    // =========================================================================
    // 125 MHz / 125,000 = 1 kHz. El 60% de 125,000 es 75,000.
    reg [16:0] pwm_cnt = 17'd0;
    always @(posedge clk_0) begin
        if (rst_0 || detener_etapa1 || pwm_cnt >= 17'd124_999)
            pwm_cnt <= 17'd0;
        else
            pwm_cnt <= pwm_cnt + 1'b1;
    end

    wire orden_motor = hay_cafe && (!rst_0) && (!detener_etapa1);
    wire pwm_60      = orden_motor ? (pwm_cnt < 17'd75_000) : 1'b0;

    // Motor A (Sentido normal: IN1=1, IN2=0)
    assign pwm_ena_0 = pwm_60;
    assign m1_in1_0  = orden_motor;
    assign m1_in2_0  = 1'b0;

    // Motor B (Sentido invertido: IN3=0, IN4=1)
    assign pwm_enb_0 = pwm_60;
    assign m2_in3_0  = 1'b0;
    assign m2_in4_0  = orden_motor;

     // =========================================================================
    // 3B. DETECCIÓN DE GIRO EN AMBOS SENSORES HALL (M1 y M2) Y RPM
    // =========================================================================
    // Filtro antirebote Hall M1 (JE3)
    reg hall1_s1 = 1'b0, hall1_s2 = 1'b0;
    reg [19:0] hall1_deb = 20'd0;
    reg hall1_clean = 1'b0, hall1_prev = 1'b0;

    // Filtro antirebote Hall M2 (JE4)
    reg hall2_s1 = 1'b0, hall2_s2 = 1'b0;
    reg [19:0] hall2_deb = 20'd0;
    reg hall2_clean = 1'b0, hall2_prev = 1'b0;

    always @(posedge clk_0) begin
        // M1
        hall1_s1 <= hall_m1_0;
        hall1_s2 <= hall1_s1;
        if (hall1_s2 != hall1_clean) begin
            if (hall1_deb >= 20'd250_000) begin
                hall1_clean <= hall1_s2;
                hall1_deb   <= 20'd0;
            end else
                hall1_deb <= hall1_deb + 1'b1;
        end else
            hall1_deb <= 20'd0;
        hall1_prev <= hall1_clean;

        // M2
        hall2_s1 <= hall_m2_0;
        hall2_s2 <= hall2_s1;
        if (hall2_s2 != hall2_clean) begin
            if (hall2_deb >= 20'd250_000) begin
                hall2_clean <= hall2_s2;
                hall2_deb   <= 20'd0;
            end else
                hall2_deb <= hall2_deb + 1'b1;
        end else
            hall2_deb <= 20'd0;
        hall2_prev <= hall2_clean;
    end

    // Flanco de bajada (1 por vuelta para cálculo exacto de RPM)
    wire pulso_m1 = (hall1_prev && !hall1_clean);
    wire pulso_m2 = (hall2_prev && !hall2_clean);

    // Cualquier cambio magnético (2 por vuelta para detección rápida de giro)
    wire mov_m1 = (hall1_prev != hall1_clean);
    wire mov_m2 = (hall2_prev != hall2_clean);

    // Watchdog de giro (0.4 segundos = 50,000,000 ciclos a 125 MHz)
    reg [25:0] wd_m1 = 26'd0;
    reg [25:0] wd_m2 = 26'd0;

    always @(posedge clk_0) begin
        if (rst_0 || detener_etapa1) begin
            wd_m1 <= 26'd0;
            wd_m2 <= 26'd0;
        end else begin
            if (mov_m1)             wd_m1 <= 26'd50_000_000;
            else if (wd_m1 > 26'd0) wd_m1 <= wd_m1 - 1'b1;

            if (mov_m2)             wd_m2 <= 26'd50_000_000;
            else if (wd_m2 > 26'd0) wd_m2 <= wd_m2 - 1'b1;
        end
    end

    // Tambor girando (si cualquiera de los dos sensores detecta movimiento)
    wire motores_girando = (wd_m1 > 26'd0) || (wd_m2 > 26'd0);

    // Cálculo de RPM (usando M1 como referencia)
    reg [26:0] timer_1s   = 27'd0;
    reg [7:0]  pulsos_1s  = 8'd0;
    reg [13:0] rpm_actual = 14'd0;

    always @(posedge clk_0) begin
        if (rst_0 || detener_etapa1) begin
            timer_1s   <= 27'd0;
            pulsos_1s  <= 8'd0;
            rpm_actual <= 14'd0;
        end else if (timer_1s >= 27'd124_999_999) begin
            timer_1s   <= 27'd0;
            rpm_actual <= pulsos_1s * 14'd60;
            pulsos_1s  <= pulso_m1 ? 8'd1 : 8'd0;
        end else begin
            timer_1s <= timer_1s + 1'b1;
            if (pulso_m1)
                pulsos_1s <= pulsos_1s + 1'b1;
        end
    end

         // =========================================================================
    // 3. SEMÁFORO DE ESTADO REAL (Tolva vs Giro Real en Hall)
    // =========================================================================
    assign red_led_0    = (~hay_cafe) && (~motores_girando);
    assign yellow_led_0 = (hay_cafe ^ motores_girando);
    assign green_led_0  = (hay_cafe && motores_girando);

     // =========================================================================
    // 3C. CONTROL DE RGB POR ETAPA (Cian = Etapa 1, Naranja = Etapa 2, Alterna)
    // =========================================================================
    reg btn_e2_s1 = 1'b0, btn_e2_s2 = 1'b0;
    always @(posedge clk_0) begin
        btn_e2_s1 <= btn_etapa2_0;
        btn_e2_s2 <= btn_e2_s1;
    end

    reg [22:0] deb_e2_cnt    = 23'd0;
    reg        btn_e2_est    = 1'b0;
    reg        btn_e2_prev   = 1'b0;
    reg        etapa2_activa = 1'b0;

    always @(posedge clk_0) begin
        if (rst_0 || paro_general_activo) begin
            deb_e2_cnt    <= 23'd0;
            btn_e2_est    <= 1'b0;
            btn_e2_prev   <= 1'b0;
            etapa2_activa <= 1'b0;
        end else begin
            btn_e2_prev <= btn_e2_est;
            if (btn_e2_s2 != btn_e2_est) begin
                if (deb_e2_cnt >= 23'd6_250_000) begin
                    btn_e2_est <= btn_e2_s2;
                    deb_e2_cnt <= 23'd0;
                end else
                    deb_e2_cnt <= deb_e2_cnt + 1'b1;
            end else
                deb_e2_cnt <= 23'd0;

            if (btn_e2_est && !btn_e2_prev)
                etapa2_activa <= ~etapa2_activa;
        end
    end

    wire etapa1_activa = hay_cafe || motores_girando;

    // Temporizador de alternancia (0.5 segundos = 62,500,000 ciclos a 125 MHz)
    reg [25:0] rgb_alt_cnt = 26'd0;
    reg        rgb_turno   = 1'b0; // 0 = Cian, 1 = Naranja

    always @(posedge clk_0) begin
        if (rst_0) begin
            rgb_alt_cnt <= 26'd0;
            rgb_turno   <= 1'b0;
        end else if (rgb_alt_cnt >= 26'd62_499_999) begin
            rgb_alt_cnt <= 26'd0;
            rgb_turno   <= ~rgb_turno;
        end else begin
            rgb_alt_cnt <= rgb_alt_cnt + 1'b1;
        end
    end

    // PWM para mezclar Verde tenue (~20%) con Rojo para lograr Naranja
    reg [9:0] rgb_pwm_cnt = 10'd0;
    always @(posedge clk_0) begin
        rgb_pwm_cnt <= rgb_pwm_cnt + 1'b1;
    end
    wire verde_naranja_on = (rgb_pwm_cnt < 10'd200);

    // 0 = Mostrar Cian | 1 = Mostrar Naranja
    wire mostrar_naranja = (etapa1_activa && etapa2_activa) ? rgb_turno : etapa2_activa;

    // Compensación de pines físicos (R y B invertidos en protoboard, Ánodo común)
    assign rgb_r_0 = mostrar_naranja ? 1'b1 : 1'b0;                     // Va al Azul físico
    assign rgb_g_0 = mostrar_naranja ? (~verde_naranja_on) : 1'b0;      // Va al Verde físico
    assign rgb_b_0 = mostrar_naranja ? 1'b0 : 1'b1;                     // Va al Rojo físico


    // Dígitos para el display TM1637
    wire [13:0] rpm_ver = (rpm_actual > 14'd9999) ? 14'd9999 : rpm_actual;
    wire [3:0] dig0 = (rpm_ver / 14'd1000) % 14'd10;
    wire [3:0] dig1 = (rpm_ver / 14'd100)  % 14'd10;
    wire [3:0] dig2 = (rpm_ver / 14'd10)   % 14'd10;
    wire [3:0] dig3 =  rpm_ver             % 14'd10;


     // =========================================================================
    // 4. CONTROLADOR DISPLAY 7 SEGMENTOS 4 DÍGITOS (TM1637) - CORREGIDO
    // =========================================================================
   
    function [7:0] seg7;
        input [3:0] num;
        begin
            case (num)
                4'd0: seg7 = 8'h3F; 4'd1: seg7 = 8'h06; 4'd2: seg7 = 8'h5B;
                4'd3: seg7 = 8'h4F; 4'd4: seg7 = 8'h66; 4'd5: seg7 = 8'h6D;
                4'd6: seg7 = 8'h7D; 4'd7: seg7 = 8'h07; 4'd8: seg7 = 8'h7F;
                4'd9: seg7 = 8'h6F; default: seg7 = 8'h00;
            endcase
        end
    endfunction

    reg [11:0] clk_div = 12'd0;
    reg        tick_tm = 1'b0;
    always @(posedge clk_0) begin
        if (clk_div >= 12'd2499) begin clk_div <= 12'd0; tick_tm <= 1'b1; end
        else begin clk_div <= clk_div + 1'b1; tick_tm <= 1'b0; end
    end

    reg [5:0]  tm_step      = 6'd0;
    reg [7:0]  shift_byte   = 8'd0;
    reg [3:0]  bit_idx      = 4'd0;
    reg [2:0]  sub_phase    = 3'd0;
    reg        clk_reg      = 1'b1;
    reg        dio_out      = 1'b1;
    reg        dio_drive_en = 1'b1;
    reg [15:0] refresh_wait = 16'd0;

    assign tm1637_clk_0 = clk_reg;
    assign tm1637_dio_0 = dio_drive_en ? dio_out : 1'bz;

    always @(posedge clk_0) begin
        if (rst_0) begin
            tm_step <= 6'd0; sub_phase <= 3'd0; clk_reg <= 1'b1;
            dio_out <= 1'b1; dio_drive_en <= 1'b1; refresh_wait <= 16'd0;
        end else if (tick_tm) begin
            case (tm_step)
                // Paquete 1: Comando 0x40 (Auto-incremento)
                6'd0: begin clk_reg <= 1'b1; dio_out <= 1'b1; dio_drive_en <= 1'b1; tm_step <= 6'd1; end
                6'd1: begin dio_out <= 1'b0; tm_step <= 6'd2; end
                6'd2: begin clk_reg <= 1'b0; shift_byte <= 8'h40; bit_idx <= 0; sub_phase <= 0; tm_step <= 6'd3; end
                6'd3: begin
                    if (bit_idx < 4'd8) begin
                        case (sub_phase)
                            3'd0: begin dio_drive_en <= 1'b1; dio_out <= shift_byte[bit_idx]; sub_phase <= 3'd1; end
                            3'd1: begin clk_reg <= 1'b1; sub_phase <= 3'd2; end
                            3'd2: begin clk_reg <= 1'b0; bit_idx <= bit_idx + 1'b1; sub_phase <= 3'd0; end
                        endcase
                    end else begin
                        case (sub_phase)
                            3'd0: begin dio_drive_en <= 1'b0; sub_phase <= 3'd1; end
                            3'd1: begin clk_reg <= 1'b1; sub_phase <= 3'd2; end
                            3'd2: begin clk_reg <= 1'b0; dio_drive_en <= 1'b1; dio_out <= 1'b0; sub_phase <= 3'd3; end
                            3'd3: begin clk_reg <= 1'b1; sub_phase <= 3'd4; end
                            3'd4: begin dio_out <= 1'b1; tm_step <= 6'd4; end
                        endcase
                    end
                end

                // Paquete 2: Dirección 0xC0 + 4 dígitos (dig0, dig1, dig2, dig3)
                6'd4: begin dio_out <= 1'b0; tm_step <= 6'd5; end
                6'd5: begin clk_reg <= 1'b0; shift_byte <= 8'hC0; bit_idx <= 0; sub_phase <= 0; tm_step <= 6'd6; end
                6'd6, 6'd7, 6'd8, 6'd9, 6'd10: begin
                    if (bit_idx < 4'd8) begin
                        case (sub_phase)
                            3'd0: begin dio_drive_en <= 1'b1; dio_out <= shift_byte[bit_idx]; sub_phase <= 3'd1; end
                            3'd1: begin clk_reg <= 1'b1; sub_phase <= 3'd2; end
                            3'd2: begin clk_reg <= 1'b0; bit_idx <= bit_idx + 1'b1; sub_phase <= 3'd0; end
                        endcase
                    end else begin
                        case (sub_phase)
                            3'd0: begin dio_drive_en <= 1'b0; sub_phase <= 3'd1; end
                            3'd1: begin clk_reg <= 1'b1; sub_phase <= 3'd2; end
                            3'd2: begin
                                clk_reg <= 1'b0; dio_drive_en <= 1'b1; bit_idx <= 4'd0; sub_phase <= 3'd0;
                                case (tm_step)
                                    6'd6:  begin shift_byte <= seg7(dig0); tm_step <= 6'd7; end
                                    6'd7:  begin shift_byte <= seg7(dig1); tm_step <= 6'd8; end
                                    6'd8:  begin shift_byte <= seg7(dig2); tm_step <= 6'd9; end
                                    6'd9:  begin shift_byte <= seg7(dig3); tm_step <= 6'd10; end
                                    6'd10: begin dio_out <= 1'b0; tm_step <= 6'd11; end
                                endcase
                            end
                        endcase
                    end
                end
                6'd11: begin clk_reg <= 1'b1; tm_step <= 6'd12; end
                6'd12: begin dio_out <= 1'b1; tm_step <= 6'd13; end

                // Paquete 3: Brillo máximo 0x8F
                6'd13: begin dio_out <= 1'b0; tm_step <= 6'd14; end
                6'd14: begin clk_reg <= 1'b0; shift_byte <= 8'h8F; bit_idx <= 0; sub_phase <= 0; tm_step <= 6'd15; end
                6'd15: begin
                    if (bit_idx < 4'd8) begin
                        case (sub_phase)
                            3'd0: begin dio_drive_en <= 1'b1; dio_out <= shift_byte[bit_idx]; sub_phase <= 3'd1; end
                            3'd1: begin clk_reg <= 1'b1; sub_phase <= 3'd2; end
                            3'd2: begin clk_reg <= 1'b0; bit_idx <= bit_idx + 1'b1; sub_phase <= 3'd0; end
                        endcase
                    end else begin
                        case (sub_phase)
                            3'd0: begin dio_drive_en <= 1'b0; sub_phase <= 3'd1; end
                            3'd1: begin clk_reg <= 1'b1; sub_phase <= 3'd2; end
                            3'd2: begin clk_reg <= 1'b0; dio_drive_en <= 1'b1; dio_out <= 1'b0; sub_phase <= 3'd3; end
                            3'd3: begin clk_reg <= 1'b1; sub_phase <= 3'd4; end
                            3'd4: begin dio_out <= 1'b1; refresh_wait <= 0; tm_step <= 6'd16; end
                        endcase
                    end
                end

                6'd16: begin
                                        if (refresh_wait >= 16'd500) tm_step <= 6'd0;
                    else refresh_wait <= refresh_wait + 1'b1;
                end
                default: tm_step <= 6'd0;
            endcase
        end
    end
    // =========================================================================
    // 5. TELEMETRÍA HACIA EL PROCESADOR ARM (PS) - BUS DE 32 BITS
    // =========================================================================
    assign ps_estado_out = {
        etapa2_activa,      // Bit 31: 1 = Etapa 2 (Pesado) activa
        detener_etapa1,     // Bit 30: 1 = Máquina detenida por paro
        motores_girando,    // Bit 29: 1 = Sensores Hall confirman giro real
        hay_cafe,           // Bit 28: 1 = HC-SR04 detecta café en tolva
        distancia_cm,       // Bits [27:14]: Distancia medida en cm (14 bits)
        rpm_actual          // Bits [13:0]: Velocidad del tambor en RPM (14 bits)
    };

endmodule
