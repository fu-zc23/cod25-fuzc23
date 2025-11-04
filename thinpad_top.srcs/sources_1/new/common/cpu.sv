`default_nettype none

module cpu #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter INST_WIDTH = 32
) (
    input wire clk,
    input wire reset,

    // 连接 alu 的信号
    output reg [DATA_WIDTH-1:0] alu_a,
    output reg [DATA_WIDTH-1:0] alu_b,
    output reg [3:0] alu_op,
    input wire [DATA_WIDTH-1:0] alu_y,

    // 连接 regfile 的信号
    output reg [4:0] rf_waddr,
    output reg [DATA_WIDTH-1:0] rf_wdata,
    output reg rf_we,
    output reg [4:0] rf_raddr_a,
    input wire [DATA_WIDTH-1:0] rf_rdata_a,
    output reg [4:0] rf_raddr_b,
    input wire [DATA_WIDTH-1:0] rf_rdata_b,

    // wishbone bus
    output reg wb_cyc_o,
    output reg wb_stb_o,
    input wire wb_ack_i,
    output reg [ADDR_WIDTH-1:0] wb_adr_o,
    output reg [DATA_WIDTH-1:0] wb_dat_o,
    input wire [DATA_WIDTH-1:0] wb_dat_i,
    output reg [DATA_WIDTH/8-1:0] wb_sel_o,
    output reg wb_we_o
);

    /* =========== 指令译码 =========== */

    typedef enum logic [4:0] {
        LUI,
        BEQ,
        LB,
        SB,
        SW,
        ADDI,
        ANDI,
        ADD,
        OTHER
    } inst_t;

    inst_t inst_type;
    logic [INST_WIDTH-1:0] inst;
    logic [DATA_WIDTH-1:0] imm;
    logic [4:0] rs1, rs2, rd;

    always_comb begin
        imm = 0;
        rs1 = 0;
        rs2 = 0;
        rd = 0;
        case (inst[6:0])
            // LUI
            'b0110111: begin
                inst_type = LUI;
                rd = inst[11:7];
                imm = $signed({inst[31:12], 12'b0});
            end
            // BEQ
            'b1100011: begin
                inst_type = BEQ;
                rs1 = inst[19:15];
                rs2 = inst[24:20];
                imm = $signed({inst[31], inst[7], inst[30:25], inst[11:8], 1'b0});
            end
            // LB
            'b0000011: begin
                inst_type = LB;
                rs1 = inst[19:15];
                rd = inst[11:7];
                imm = $signed(inst[31:20]);
            end
            // SB & SW
            'b0100011: begin
                inst_type = (inst[14:12] == 3'b000) ? SB : SW;
                rs1 = inst[19:15];
                rs2 = inst[24:20];
                imm = $signed({inst[31:25], inst[11:7]});
            end
            // ADDI & ANDI
            'b0010011: begin
                inst_type = (inst[14:12] == 3'b000) ? ADDI : ANDI;
                rs1 = inst[19:15];
                rd = inst[11:7];
                imm = $signed(inst[31:20]);
            end
            // ADD
            'b0110011: begin
                inst_type = ADD;
                rs1 = inst[19:15];
                rs2 = inst[24:20];
                rd = inst[11:7];
            end
            // others
            default: begin
                inst_type = OTHER;
            end
        endcase
    end

    /* =========== 状态机 =========== */

    typedef enum logic [2:0] {
        STATE_IF,    // 从 SRAM 中读取指令，更新 pc，寄存当前 pc 。
        STATE_ID,    // 从寄存器中读取对应寄存器的值，同时生成立即数。
        STATE_EXE,   // 做运算
        STATE_MEM,   // 访问内存
        STATE_WB     // 将结果写回寄存器
    } state_t;

    state_t state;
    logic [ADDR_WIDTH-1:0] pc;
    logic [ADDR_WIDTH-1:0] pc_now;
    logic [DATA_WIDTH-1:0] operand1, operand2;
    logic [DATA_WIDTH-1:0] rf_writeback;
    logic [ADDR_WIDTH-1:0] mem_addr;
    logic [DATA_WIDTH-1:0] mem_data;

    always_comb begin

        rf_waddr = 0;
        rf_wdata = 0;
        rf_we = 0;
        rf_raddr_a = 0;
        rf_raddr_b = 0;
        wb_cyc_o = 0;
        wb_stb_o = 0;
        wb_adr_o = 0;
        wb_dat_o = 0;
        wb_sel_o = 0;
        wb_we_o = 0;
        alu_a = 0;
        alu_b = 0;
        alu_op = 0;

        case (state)
            STATE_IF: begin
                alu_a = pc;
                alu_b = 32'h0000_0004;
                alu_op = 4'd01;
                wb_cyc_o = 1;
                wb_stb_o = 1;
                wb_adr_o = pc;
                wb_sel_o = 4'b1111;
                wb_we_o = 0;
            end

            STATE_ID: begin
                rf_raddr_a = rs1;
                rf_raddr_b = rs2;
                rf_we = 0;
                wb_cyc_o = 0;
                wb_stb_o = 0;
            end

            STATE_EXE: begin
                alu_a = operand1;
                alu_b = operand2;
                if (inst_type == BEQ || inst_type == LB || inst_type == SB || inst_type == SW || inst_type == ADDI || inst_type == ADD) begin
                    alu_op = 4'd01;
                end else if (inst_type == ANDI) begin
                    alu_op = 4'd03;
                end else begin
                    alu_op = 4'd00;
                end
            end

            STATE_MEM: begin
                if (inst_type == SB) begin
                    wb_cyc_o = 1;
                    wb_stb_o = 1;
                    wb_adr_o = mem_addr;
                    wb_dat_o = mem_data << (mem_addr[1:0] << 3);
                    wb_sel_o = 4'b0001 << mem_addr[1:0];
                    wb_we_o = 1;
                end else if (inst_type == SW) begin
                    wb_cyc_o = 1;
                    wb_stb_o = 1;
                    wb_adr_o = mem_addr;
                    wb_dat_o = mem_data << (mem_addr[1:0] << 3);
                    wb_sel_o = 4'b1111 << mem_addr[1:0];
                    wb_we_o = 1;
                end else if (inst_type == LB) begin
                    wb_cyc_o = 1;
                    wb_stb_o = 1;
                    wb_adr_o = mem_addr;
                    wb_sel_o = 4'b0001 << mem_addr[1:0];
                    wb_we_o = 0;
                end else begin
                    wb_cyc_o = 0;
                    wb_stb_o = 0;
                end
            end

            STATE_WB: begin
                if (inst_type == LUI || inst_type == ADDI || inst_type == ANDI || inst_type == ADD) begin
                    rf_waddr = rd;
                    rf_wdata = rf_writeback;
                    rf_we = 1;
                end else if (inst_type == LB) begin
                    rf_waddr = rd;
                    rf_wdata = rf_writeback;
                    rf_we = 1;
                    wb_cyc_o = 0;
                    wb_stb_o = 0;
                end else begin
                    wb_cyc_o = 0;
                    wb_stb_o = 0;
                end
            end
        endcase
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= STATE_IF;
            pc <= 32'h8000_0000;
            pc_now <= 32'h0000_0000;
            inst <= 32'h0000_0000;
            operand1 <= 32'h0000_0000;
            operand2 <= 32'h0000_0000;
            rf_writeback <= 32'h0000_0000;
            mem_addr <= 32'h0000_0000;
            mem_data <= 32'h0000_0000;
        end else begin
            case (state)
                STATE_IF: begin
                    inst <= wb_dat_i;
                    pc_now <= pc;
                    if (wb_ack_i) begin
                        pc <= alu_y;
                        state <= STATE_ID;
                    end
                end

                STATE_ID: begin
                    if (inst_type == ADDI || inst_type == ANDI || inst_type == LB) begin
                        operand1 <= rf_rdata_a;
                        operand2 <= imm;
                        state <= STATE_EXE;
                    end else if (inst_type == SB) begin
                        operand1 <= rf_rdata_a;
                        operand2 <= imm;
                        mem_data <= rf_rdata_b & {{(DATA_WIDTH-8){1'b0}}, 8'hFF};
                        state <= STATE_EXE;
                    end else if (inst_type == SW) begin
                        operand1 <= rf_rdata_a;
                        operand2 <= imm;
                        mem_data <= rf_rdata_b;
                        state <= STATE_EXE;
                    end else if (inst_type == ADD) begin
                        operand1 <= rf_rdata_a;
                        operand2 <= rf_rdata_b;
                        state <= STATE_EXE;
                    end else if (inst_type == BEQ) begin
                        if (rf_rdata_a == rf_rdata_b) begin
                            operand1 <= pc_now;
                            operand2 <= imm;
                            state <= STATE_EXE;
                        end else begin
                            state <= STATE_IF;
                        end
                    end else if (inst_type == LUI) begin
                        rf_writeback <= imm;
                        state <= STATE_WB;
                    end
                end

                STATE_EXE: begin
                    if (inst_type == ADDI || inst_type == ANDI || inst_type == ADD) begin
                        rf_writeback <= alu_y;
                        state <= STATE_WB;
                    end else if (inst_type == SB || inst_type == SW) begin
                        mem_addr <= alu_y;
                        state <= STATE_MEM;
                    end else if (inst_type == LB) begin
                        mem_addr <= alu_y;
                        state <= STATE_MEM;
                    end else if (inst_type == BEQ) begin
                        pc <= alu_y;
                        state <= STATE_IF;
                    end
                end

                STATE_MEM: begin
                    if (inst_type == LB) begin
                        if (wb_ack_i) begin
                            rf_writeback <= wb_dat_i >> ({{3{1'b0}}, mem_addr[1:0]} << 3);
                            state <= STATE_WB;
                        end
                    end
                    if (inst_type == SB || inst_type == SW) begin
                        if (wb_ack_i) begin
                            state <= STATE_WB;
                        end
                    end
                end

                STATE_WB: begin
                    state <= STATE_IF;
                end
            endcase
        end
    end

endmodule