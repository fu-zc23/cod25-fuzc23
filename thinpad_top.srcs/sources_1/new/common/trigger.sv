`default_nettype none

module trigger (
    input wire clk,
    input wire reset,
    input wire btn,
    output reg trigger_r
);

    reg prev_btn_r;

    always_ff @(posedge clk) begin
        if (reset) begin
            prev_btn_r <= 1'b0;
            trigger_r <= 1'b0;
        end else begin
            prev_btn_r <= btn;
            if (!prev_btn_r && btn) begin
                trigger_r <= 1'b1;
            end else begin
                trigger_r <= 1'b0;
            end
        end
    end

endmodule