  module lab4_master #(
      parameter ADDR_WIDTH = 32,
      parameter DATA_WIDTH = 32
  ) (
      input wire clk_i,
      input wire rst_i,

      // 添加需要的控制信号，例如按键开关？
      input wire [ADDR_WIDTH-1:0] dip_sw,
      // wishbone master
      output reg wb_cyc_o,
      output reg wb_stb_o,
      input wire wb_ack_i,
      output reg [ADDR_WIDTH-1:0] wb_adr_o,
      output reg [DATA_WIDTH-1:0] wb_dat_o,
      input wire [DATA_WIDTH-1:0] wb_dat_i,
      output reg [DATA_WIDTH/8-1:0] wb_sel_o,
      output reg wb_we_o
  );

    // 实现实验 4 的内存+串口 Master
    typedef enum logic [4:0] { 

      ST_IDLE,

      // 读串口
      ST_READ_WAIT_ACTION,  // 正在读取状态寄存器
      ST_READ_WAIT_CHECK,   // 检查是否可读
      ST_READ_DATA_ACTION,  // 正在读取数据寄存器
      ST_READ_DATA_DONE,    // 完成读取数据寄存器

      // 写内存
      ST_WRITE_SRAM_ACTION, // 正在写入 SRAM
      ST_WRITE_SRAM_DONE,   // 完成写入 SRAM

      // 写串口
      ST_WRITE_WAIT_ACTION, // 正在读取状态寄存器
      ST_WRITE_WAIT_CHECK,  // 检查是否可写
      ST_WRITE_DATA_ACTION // 正在写入数据寄存器
      // ST_WRITE_DATA_DONE    // 完成写入数据寄存器

     } state_t;

    state_t state;
    logic [ADDR_WIDTH-1:0] addr;
    logic [DATA_WIDTH-1:0] data;

    always_ff @(posedge clk_i) begin
      if (rst_i) begin
        addr <= dip_sw & 32'hFFFF_FFFC;
        data <= 0;
        wb_cyc_o <= 1'b0;
        wb_stb_o <= 1'b0;
        wb_adr_o <= 0;
        wb_dat_o <= 0;
        wb_sel_o <= 0;
        wb_we_o <= 1'b0;
        state <= ST_IDLE;
      end else begin
        case (state)
          ST_IDLE: begin
            wb_cyc_o <= 1'b1;
            wb_stb_o <= 1'b1;
            wb_adr_o <= 32'h1000_0005;
            wb_sel_o <= 4'b0010;
            wb_we_o <= 1'b0;
            state <= ST_READ_WAIT_ACTION;
          end

          ST_READ_WAIT_ACTION: begin
            if (wb_ack_i) begin
              wb_cyc_o <= 1'b0;
              wb_stb_o <= 1'b0;
              state <= ST_READ_WAIT_CHECK;
            end
          end

          ST_READ_WAIT_CHECK: begin
            if (wb_dat_i[8]) begin
              wb_cyc_o <= 1'b1;
              wb_stb_o <= 1'b1;
              wb_adr_o <= 32'h1000_0000;
              wb_sel_o <= 4'b0001;
              wb_we_o <= 1'b0;
              state <= ST_READ_DATA_ACTION;
            end else begin
              wb_cyc_o <= 1'b1;
              wb_stb_o <= 1'b1;
              wb_adr_o <= 32'h1000_0005;
              wb_sel_o <= 4'b0010;
              wb_we_o <= 1'b0;
              state <= ST_READ_WAIT_ACTION;
            end
          end

          ST_READ_DATA_ACTION: begin
            if (wb_ack_i) begin
              wb_cyc_o <= 1'b0;
              wb_stb_o <= 1'b0;
              data <= wb_dat_i & 32'h0000_00FF;
              state <= ST_READ_DATA_DONE;
            end
          end

          ST_READ_DATA_DONE: begin
            wb_cyc_o <= 1'b1;
            wb_stb_o <= 1'b1;
            wb_adr_o <= addr;
            wb_dat_o <= data;
            wb_sel_o <= 4'b0001;
            wb_we_o <= 1'b1;
            state <= ST_WRITE_SRAM_ACTION;
          end

          ST_WRITE_SRAM_ACTION: begin
            if (wb_ack_i) begin
              wb_cyc_o <= 1'b0;
              wb_stb_o <= 1'b0;
              wb_we_o <= 1'b0;
              state <= ST_WRITE_SRAM_DONE;
            end
          end

          ST_WRITE_SRAM_DONE: begin
            wb_cyc_o <= 1'b1;
            wb_stb_o <= 1'b1;
            wb_adr_o <= 32'h1000_0005;
            wb_sel_o <= 4'b0010;
            wb_we_o <= 1'b0;
            state <= ST_WRITE_WAIT_ACTION;
          end

          ST_WRITE_WAIT_ACTION: begin
            if (wb_ack_i) begin
              wb_cyc_o <= 1'b0;
              wb_stb_o <= 1'b0;
              state <= ST_WRITE_WAIT_CHECK;
            end
          end

          ST_WRITE_WAIT_CHECK: begin
            if (wb_dat_i[13]) begin
              wb_cyc_o <= 1'b1;
              wb_stb_o <= 1'b1;
              wb_adr_o <= 32'h1000_0000;
              wb_dat_o <= data;
              wb_sel_o <= 4'b0001;
              wb_we_o <= 1'b1;
              state <= ST_WRITE_DATA_ACTION;
            end else begin
              wb_cyc_o <= 1'b1;
              wb_stb_o <= 1'b1;
              wb_adr_o <= 32'h1000_0005;
              wb_sel_o <= 4'b0010;
              wb_we_o <= 1'b0;
              state <= ST_WRITE_WAIT_ACTION;
            end
          end

          ST_WRITE_DATA_ACTION: begin
            if (wb_ack_i) begin
              addr <= addr + 4;
              wb_cyc_o <= 1'b0;
              wb_stb_o <= 1'b0;
              wb_we_o <= 1'b0;
              state <= ST_IDLE;
            end
          end

          // ST_WRITE_DATA_DONE: begin
          //   addr <= addr + 4;
          //   state <= ST_IDLE;
          // end
        endcase
      end
    end

  endmodule
