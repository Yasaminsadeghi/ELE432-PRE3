module controller(input  logic       clk, reset,
                  input  logic [6:0] op,
                  input  logic [2:0] funct3,
                  input  logic       funct7b5,
                  input  logic       Zero,
                  output logic       PCWrite, AdrSrc,
                  output logic       MemWrite, IRWrite,
                  output logic [1:0] ResultSrc,
                  output logic [2:0] ALUControl,
                  output logic [1:0] ALUSrcA, ALUSrcB,
                  output logic [1:0] ImmSrc,
                  output logic       RegWrite);

    logic [1:0] ALUOp;

    maindec md(
        .clk(clk),
        .reset(reset),
        .op(op),
        .Zero(Zero),
        .PCWrite(PCWrite),
        .AdrSrc(AdrSrc),
        .MemWrite(MemWrite),
        .IRWrite(IRWrite),
        .ResultSrc(ResultSrc),
        .ALUSrcA(ALUSrcA),
        .ALUSrcB(ALUSrcB),
        .ImmSrc(ImmSrc),
        .RegWrite(RegWrite),
        .ALUOp(ALUOp)
    );

    aludec ad(
        .opb5(op[5]),
        .funct3(funct3),
        .funct7b5(funct7b5),
        .ALUOp(ALUOp),
        .ALUControl(ALUControl)
    );

endmodule


module maindec(input  logic       clk, reset,
               input  logic [6:0] op,
               input  logic       Zero,
               output logic       PCWrite, AdrSrc,
               output logic       MemWrite, IRWrite,
               output logic [1:0] ResultSrc,
               output logic [1:0] ALUSrcA, ALUSrcB,
               output logic [1:0] ImmSrc,
               output logic       RegWrite,
               output logic [1:0] ALUOp);

    typedef enum logic [3:0] {
        S0_FETCH,
        S1_DECODE,
        S2_MEMADR,
        S3_MEMREAD,
        S4_MEMWB,
        S5_MEMWRITE,
        S6_EXECUTER,
        S7_ALUWB,
        S8_EXECUTEI,
        S9_JAL,
        S10_BEQ
    } statetype;

    statetype state, nextstate;

    logic Branch;
    logic PCUpdate;

    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            state <= S0_FETCH;
        else
            state <= nextstate;
    end

    always_comb begin
        case (state)

            S0_FETCH:
                nextstate = S1_DECODE;

            S1_DECODE: begin
                case (op)
                    7'b0000011: nextstate = S2_MEMADR;    // lw
                    7'b0100011: nextstate = S2_MEMADR;    // sw
                    7'b0110011: nextstate = S6_EXECUTER;  // R-type
                    7'b0010011: nextstate = S8_EXECUTEI;  // I-type ALU, addi
                    7'b1101111: nextstate = S9_JAL;       // jal
                    7'b1100011: nextstate = S10_BEQ;      // beq
                    default:    nextstate = S0_FETCH;
                endcase
            end

            S2_MEMADR: begin
                if (op == 7'b0000011)
                    nextstate = S3_MEMREAD;
                else
                    nextstate = S5_MEMWRITE;
            end

            S3_MEMREAD:
                nextstate = S4_MEMWB;

            S4_MEMWB:
                nextstate = S0_FETCH;

            S5_MEMWRITE:
                nextstate = S0_FETCH;

            S6_EXECUTER:
                nextstate = S7_ALUWB;

            S7_ALUWB:
                nextstate = S0_FETCH;

            S8_EXECUTEI:
                nextstate = S7_ALUWB;

            S9_JAL:
                nextstate = S7_ALUWB;

            S10_BEQ:
                nextstate = S0_FETCH;

            default:
                nextstate = S0_FETCH;

        endcase
    end

    always_comb begin
        AdrSrc    = 1'b0;
        IRWrite   = 1'b0;
        MemWrite  = 1'b0;
        RegWrite  = 1'b0;
        ALUSrcA   = 2'b00;
        ALUSrcB   = 2'b00;
        ResultSrc = 2'b00;
        ImmSrc    = 2'b00;
        ALUOp     = 2'b00;
        Branch    = 1'b0;
        PCUpdate  = 1'b0;

        case (state)

            S0_FETCH: begin
                AdrSrc    = 1'b0;
                IRWrite   = 1'b1;
                ALUSrcA   = 2'b00;   // PC
                ALUSrcB   = 2'b10;   // 4
                ResultSrc = 2'b10;   // ALUResult
                ALUOp     = 2'b00;   // add
                PCUpdate  = 1'b1;
            end

            S1_DECODE: begin
                ALUSrcA = 2'b01;     // OldPC
                ALUSrcB = 2'b01;     // ImmExt
                ALUOp   = 2'b00;     // add

                case (op)
                    7'b0100011: ImmSrc = 2'b01; // sw
                    7'b1100011: ImmSrc = 2'b10; // beq
                    7'b1101111: ImmSrc = 2'b11; // jal
                    default:    ImmSrc = 2'b00; // lw, addi
                endcase
            end

            S2_MEMADR: begin
                ALUSrcA = 2'b10;     // A register
                ALUSrcB = 2'b01;     // ImmExt
                ALUOp   = 2'b00;     // add

                if (op == 7'b0100011)
                    ImmSrc = 2'b01;  // sw immediate
                else
                    ImmSrc = 2'b00;  // lw immediate
            end

            S3_MEMREAD: begin
                AdrSrc = 1'b1;       // address from ALUOut
            end

            S4_MEMWB: begin
                ResultSrc = 2'b01;   // Data register
                RegWrite  = 1'b1;
            end

            S5_MEMWRITE: begin
                AdrSrc   = 1'b1;     // address from ALUOut
                MemWrite = 1'b1;
            end

            S6_EXECUTER: begin
                ALUSrcA = 2'b10;     // A register
                ALUSrcB = 2'b00;     // WriteData / B register
                ALUOp   = 2'b10;     // use funct fields
            end

            S7_ALUWB: begin
                ResultSrc = 2'b00;   // ALUOut
                RegWrite  = 1'b1;
            end

            S8_EXECUTEI: begin
                ALUSrcA = 2'b10;     // A register
                ALUSrcB = 2'b01;     // ImmExt
                ALUOp   = 2'b10;     // use funct3
                ImmSrc  = 2'b00;     // I-type immediate
            end

            S9_JAL: begin
                ALUSrcA   = 2'b01;   // OldPC
                ALUSrcB   = 2'b10;   // 4
                ResultSrc = 2'b00;   // ALUOut
                ALUOp     = 2'b00;   // add
                PCUpdate  = 1'b1;
                ImmSrc    = 2'b11;   // J-type immediate
            end

            S10_BEQ: begin
                ALUSrcA = 2'b10;     // A register
                ALUSrcB = 2'b00;     // WriteData / B register
                ALUOp   = 2'b01;     // subtract
                Branch  = 1'b1;
                ImmSrc  = 2'b10;     // B-type immediate
            end

        endcase
    end

    assign PCWrite = PCUpdate | (Branch & Zero);

endmodule


module aludec(input  logic       opb5,
              input  logic [2:0] funct3,
              input  logic       funct7b5,
              input  logic [1:0] ALUOp,
              output logic [2:0] ALUControl);

    logic RtypeSub;

    assign RtypeSub = funct7b5 & opb5;

    always_comb begin
        case (ALUOp)

            2'b00:
                ALUControl = 3'b000; // add

            2'b01:
                ALUControl = 3'b001; // subtract

            default: begin
                case (funct3)

                    3'b000: begin
                        if (RtypeSub)
                            ALUControl = 3'b001; // sub
                        else
                            ALUControl = 3'b000; // add / addi
                    end

                    3'b010:
                        ALUControl = 3'b101;     // slt

                    3'b110:
                        ALUControl = 3'b011;     // or

                    3'b111:
                        ALUControl = 3'b010;     // and

                    3'b100:
                        ALUControl = 3'b100;     // xor

                    default:
                        ALUControl = 3'b000;

                endcase
            end

        endcase
    end

endmodule