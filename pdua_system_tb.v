`timescale 1ns/1ps
module pdua_system_tb();

    reg clk, rst, INT;

    // Salidas de monitoreo del DUT
    wire [4:0] ir_to_cu;
    wire [7:0] AddressBus, BusDataOut, monitor_busC;
    wire C, N, Z, P;

    // Instancia del sistema
    pdua_system DUT (
        .clk(clk),
        .rst(rst),
        .INT(INT),
        .ir_to_cu(ir_to_cu),
        .AddressBus(AddressBus),
        .BusDataOut(BusDataOut),
        .monitor_busC(monitor_busC),
        .C(C), .N(N), .Z(Z), .P(P)
    );

    // Reloj: periodo 10ns
    always #5 clk = ~clk;

    // ----------------------------------------------------------------
    // MONITOR CONTINUO
    // Columnas:
    //   TIEMPO   : tiempo de simulacion en ns
    //   ST       : estado de la FSM de la CU
    //   PC       : Program Counter (registro 0)
    //   ACC      : Acumulador (registro 7)
    //   A        : Registro A (registro 3)
    //   DPTR     : Registro DPTR (registro 2)
    //   TEMP     : Registro TEMP/LR (registro 5, usado por CALL/RET)
    //   MAR      : Memory Address Register
    //   MDR→BusC : Valor en BusC (salida del MDR hacia registros)
    //   RAM@MAR  : Dato que la RAM expone en la direccion actual
    //   WR       : Señal de escritura en RAM (1=write)
    //   OP       : Opcode en el IR (5 bits)
    //   CNZP     : Flags Carry Negative Zero Parity
    //   A_reg    : Contenido de @F2 en RAM (acumulador de Booth)
    //   Q        : Contenido de @F1 en RAM (multiplicador)
    //   Qm1      : Contenido de @F3 en RAM (Q_menos1)
    //   CNT      : Contenido de @F4 en RAM (contador de iteraciones)
    //   M        : Contenido de @F0 en RAM (multiplicando, no cambia)
    // ----------------------------------------------------------------
    initial begin
        $display("===================================================================================================================================================");
        $display(" TIEMPO  | ST | PC | ACC |  A | DPTR| TEMP| MAR | BusC| RAM | WR | OP    | C N Z P | A_reg |  Q  | Qm1 | CNT |  M  ");
        $display("===================================================================================================================================================");
        forever begin
            @(posedge clk); #1;
            $display("%8t | %2d | %2h |  %2h | %2h |  %2h |  %2h |  %2h |  %2h |  %2h |  %b | %05b | %b %b %b %b |   %2h  |  %2h |  %2h |  %2h |  %2h",
                $time,
                DUT.CU.state,
                DUT.RB.registers[0],   // PC
                DUT.RB.registers[7],   // ACC
                DUT.RB.registers[3],   // A
                DUT.RB.registers[2],   // DPTR
                DUT.RB.registers[5],   // TEMP (dir. retorno de CALL)
                AddressBus,            // MAR
                monitor_busC,          // BusC
                DUT.RAM.r_data,        // RAM salida
                DUT.CU.wr_rdn,         // write enable RAM
                ir_to_cu,              // opcode [4:0]
                C, N, Z, P,
                DUT.RAM.memory[8'hF2], // A_reg (resultado Booth)
                DUT.RAM.memory[8'hF1], // Q
                DUT.RAM.memory[8'hF3], // Q_menos1
                DUT.RAM.memory[8'hF4], // count
                DUT.RAM.memory[8'hF0]  // M (no cambia)
            );
        end
    end

    // ----------------------------------------------------------------
    // CONTROL DE SIMULACION
    // ----------------------------------------------------------------
    initial begin
        clk = 0; rst = 1; INT = 0;
        #20 rst = 0;

        $display("\n---> [BOOTH INICIADO: M=%0d x Q=%0d] <---\n",
            DUT.RAM.memory[8'hF0],
            DUT.RAM.memory[8'hF1]);

        // Tiempo generoso para que Booth complete las 8 iteraciones
        #500000;

        $display("\n===================================================================================================================================================");
        $display(" SIMULACION FINALIZADA POR TIMEOUT");
        $display("===================================================================================================================================================");
        $display(" RESULTADO FINAL:");
        $display("   M        (@F0) = %3d (0x%2h)", DUT.RAM.memory[8'hF0], DUT.RAM.memory[8'hF0]);
        $display("   Q        (@F1) = %3d (0x%2h)", DUT.RAM.memory[8'hF1], DUT.RAM.memory[8'hF1]);
        $display("   A_reg    (@F2) = %3d (0x%2h)  <-- RESULTADO", DUT.RAM.memory[8'hF2], DUT.RAM.memory[8'hF2]);
        $display("   Q_menos1 (@F3) = %3d (0x%2h)", DUT.RAM.memory[8'hF3], DUT.RAM.memory[8'hF3]);
        $display("   count    (@F4) = %3d (0x%2h)", DUT.RAM.memory[8'hF4], DUT.RAM.memory[8'hF4]);
        $display("   Esperado: M x Q = %0d x %0d = %0d",
            DUT.RAM.memory[8'hF0],
            DUT.RAM.memory[8'hF1],  // Q inicial era 2, esto ya cambio
            10);  // 5x2=10 hardcodeado para verificacion rapida
        $display("===================================================================================================================================================");
        $stop;
    end

    // ----------------------------------------------------------------
    // DETECTOR DE HALT: para cuando llegue al estado 47
    // imprime el resultado inmediatamente sin esperar el timeout
    // ----------------------------------------------------------------
    always @(posedge clk) begin
        if (DUT.CU.state == 47) begin
            #1;
            $display("\n===================================================================================================================================================");
            $display(" *** HALT DETECTADO en t=%0t ***", $time);
            $display("===================================================================================================================================================");
            $display(" RESULTADO FINAL:");
            $display("   M        (@F0) = %3d (0x%2h)", DUT.RAM.memory[8'hF0], DUT.RAM.memory[8'hF0]);
            $display("   Q_inicio       =   2 (0x02)  [Q se modifica durante Booth]");
            $display("   A_reg    (@F2) = %3d (0x%2h)  <-- RESULTADO", DUT.RAM.memory[8'hF2], DUT.RAM.memory[8'hF2]);
            $display("   Q_final  (@F1) = %3d (0x%2h)", DUT.RAM.memory[8'hF1], DUT.RAM.memory[8'hF1]);
            $display("   Q_menos1 (@F3) = %3d (0x%2h)", DUT.RAM.memory[8'hF3], DUT.RAM.memory[8'hF3]);
            $display("   count    (@F4) = %3d (0x%2h)", DUT.RAM.memory[8'hF4], DUT.RAM.memory[8'hF4]);
            $display("===================================================================================================================================================");
            $stop;
        end
    end

endmodule
