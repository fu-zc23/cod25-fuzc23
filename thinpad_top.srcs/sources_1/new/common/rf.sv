`default_nettype none

module rf #(
    parameter WIDTH = 16
)(
    input  wire clk,
    input  wire reset,

    // Write Port
    input  wire [4:0]       waddr,
    input  wire [WIDTH-1:0] wdata,
    input  wire we,
    
    // Read Port A & B
    input  wire [4:0]       raddr_a,
    output wire [WIDTH-1:0] rdata_a,
    input  wire [4:0]       raddr_b,
    output wire [WIDTH-1:0] rdata_b
);

    logic [WIDTH-1:0] x [31:1];

    always_ff @(posedge clk) begin
        if (reset) begin
            for (int i = 1; i < 32; i = i + 1) begin
                x[i] <= 0;
            end
        end else begin
            if (we && waddr != 0) begin
                x[waddr] <= wdata;
            end
        end
    end

    assign rdata_a = raddr_a == 0 ? 0 : x[raddr_a];
    assign rdata_b = raddr_b == 0 ? 0 : x[raddr_b];

endmodule