module datapath(input  logic        clk, reset,
                input  logic        AdrSrc,
                input  logic        PCWrite,
                input  logic        IRWrite,
                input  logic        RegWrite,
                input  logic [1:0]  ResultSrc,
                input  logic [2:0]  ALUControl,
                input  logic [1:0]  ALUSrcA, ALUSrcB,
                input  logic [1:0]  ImmSrc,
                output logic        Zero,
                output logic [31:0] Adr,
                output logic [31:0] WriteData,
                input  logic [31:0] ReadData,
                output logic [31:0] Instr);

    logic [31:0] PC, OldPC;
    logic [31:0] Data;
    logic [31:0] RD1, RD2;
    logic [31:0] A;
    logic [31:0] ImmExt;
    logic [31:0] SrcA, SrcB;
    logic [31:0] ALUResult;
    logic [31:0] ALUOut;
    logic [31:0] Result;

    // PC register
    flopenr #(32) pcreg(
        .clk(clk),
        .reset(reset),
        .en(PCWrite),
        .d(Result),
        .q(PC)
    );

    // Memory address mux
    // AdrSrc = 0 -> PC is used for instruction fetch
    // AdrSrc = 1 -> ALUOut is used for data memory access
    mux2 #(32) adrmux(
        .d0(PC),
        .d1(ALUOut),
        .s(AdrSrc),
        .y(Adr)
    );

    // Instruction register
    flopenr #(32) instrreg(
        .clk(clk),
        .reset(reset),
        .en(IRWrite),
        .d(ReadData),
        .q(Instr)
    );

    // Old PC register
    flopenr #(32) oldpcreg(
        .clk(clk),
        .reset(reset),
        .en(IRWrite),
        .d(PC),
        .q(OldPC)
    );

    // Data register
    flopr #(32) datareg(
        .clk(clk),
        .reset(reset),
        .d(ReadData),
        .q(Data)
    );

    // Register file
    regfile rf(
        .clk(clk),
        .we3(RegWrite),
        .a1(Instr[19:15]),
        .a2(Instr[24:20]),
        .a3(Instr[11:7]),
        .wd3(Result),
        .rd1(RD1),
        .rd2(RD2)
    );

    // A register
    flopr #(32) areg(
        .clk(clk),
        .reset(reset),
        .d(RD1),
        .q(A)
    );

    // B register / WriteData
    flopr #(32) breg(
        .clk(clk),
        .reset(reset),
        .d(RD2),
        .q(WriteData)
    );

    // Immediate extension
    extend ext(
        .instr(Instr[31:7]),
        .immsrc(ImmSrc),
        .immext(ImmExt)
    );

    // ALU source A mux
    mux3 #(32) srcamux(
        .d0(PC),
        .d1(OldPC),
        .d2(A),
        .s(ALUSrcA),
        .y(SrcA)
    );

    // ALU source B mux
    mux3 #(32) srcbmux(
        .d0(WriteData),
        .d1(ImmExt),
        .d2(32'd4),
        .s(ALUSrcB),
        .y(SrcB)
    );

    // ALU
    alu alu(
        .a(SrcA),
        .b(SrcB),
        .alucontrol(ALUControl),
        .result(ALUResult),
        .zero(Zero)
    );

    // ALUOut register
    flopr #(32) aluoutreg(
        .clk(clk),
        .reset(reset),
        .d(ALUResult),
        .q(ALUOut)
    );

    // Result mux
    // ResultSrc = 00 -> ALUOut
    // ResultSrc = 01 -> Data register
    // ResultSrc = 10 -> ALUResult
    mux3 #(32) resultmux(
        .d0(ALUOut),
        .d1(Data),
        .d2(ALUResult),
        .s(ResultSrc),
        .y(Result)
    );

endmodule