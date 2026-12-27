`timescale 1ns/1ps
module debounce #(
    parameter integer STABLE_CYCLES = 252000
)(
    input clk, input rst, input noisy,
    output reg level, output reg pressed
);
    // A full 10 ms of unchanged input is required at 25.2 MHz.
    (* ASYNC_REG = "TRUE" *) reg sync_meta, sync_value;
    reg [31:0] count;
    always @(posedge clk) begin
        if (rst) begin
            sync_meta <= 0;
            sync_value <= 0;
            count <= 0;
            level <= 0;
            pressed <= 0;
        end else begin
            sync_meta <= noisy;
            sync_value <= sync_meta;
            pressed <= 0;
            if (sync_value == level)
                count <= 0;
            else if (count == STABLE_CYCLES - 1) begin
                level <= sync_value;
                pressed <= sync_value;
                count <= 0;
            end else
                count <= count + 1;
        end
    end
endmodule
