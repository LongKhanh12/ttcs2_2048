`timescale 1ns/1ps
// 640x480, 800x525 total, 25.2 MHz -> exactly 60 Hz nominal.
// Front porch/sync/back porch: H=16/96/48, V=10/2/33.
module vga_timing(
    input clk, input rst,
    output reg [9:0] x, output reg [9:0] y,
    output active, output hs, output vs, output frame_blank
);
    always @(posedge clk) begin
        if (rst) begin x <= 0; y <= 0; end
        else if (x == 799) begin
            x <= 0;
            if (y == 524) y <= 0;
            else y <= y + 1'b1;
        end else x <= x + 1'b1;
    end
    assign active = x < 640 && y < 480;
    assign hs = !(x >= 656 && x < 752);
    assign vs = !(y >= 490 && y < 492);
    assign frame_blank = (x == 0 && y == 480);
endmodule
