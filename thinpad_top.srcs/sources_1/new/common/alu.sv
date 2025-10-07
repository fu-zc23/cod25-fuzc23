`default_nettype none

module alu #(
    parameter WIDTH = 16
)(
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    input  wire [3:0]       op,
    output wire [WIDTH-1:0] y
);

    logic [WIDTH-1:0] y_comb;

    always_comb begin
        case (op)
            4'd01: y_comb = a + b;
            4'd02: y_comb = a - b;
            4'd03: y_comb = a & b;
            4'd04: y_comb = a | b;
            4'd05: y_comb = a ^ b;
            4'd06: y_comb = ~a;
            4'd07: y_comb = a << (b & (WIDTH-1));
            4'd08: y_comb = a >> (b & (WIDTH-1));
            4'd09: y_comb = $signed(a) >>> (b & (WIDTH-1));
            4'd10: y_comb = (a << (b & (WIDTH-1))) | (a >> (WIDTH - b & (WIDTH-1)));
            default: y_comb = {WIDTH{1'b0}};
        endcase
    end

    assign y = y_comb;

endmodule