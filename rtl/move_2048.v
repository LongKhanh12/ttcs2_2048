`timescale 1ns/1ps
// Collapse one four-cell line towards cell 0 (line_in[3:0]).
// Cells contain log2(tile value), with zero reserved for an empty cell.
// A freshly merged cell is never merged again during this move.
module move_2048 (
    input  wire [15:0] line_in,
    output reg  [15:0] line_out,
    output reg  [31:0] score_delta
);
    reg [3:0] cells [0:3];
    reg [3:0] value;
    reg last_merged;
    integer i;
    integer used;

    always @* begin
        for (i = 0; i < 4; i = i + 1) cells[i] = 0;
        score_delta = 0;
        line_out = 0;
        value = 0;
        used = 0;
        last_merged = 0;
        for (i = 0; i < 4; i = i + 1) begin
            value = line_in[i*4 +: 4];
            if (value != 0) begin
                if (used == 0) begin
                    cells[0] = value;
                    used = 1;
                    last_merged = 0;
                end else if ((cells[used-1] == value) && !last_merged && (value < 15)) begin
                    cells[used-1] = value + 1'b1;
                    score_delta = score_delta + (32'd1 << (value + 1'b1));
                    last_merged = 1;
                end else begin
                    cells[used] = value;
                    used = used + 1;
                    last_merged = 0;
                end
            end
        end
        for (i = 0; i < 4; i = i + 1)
            line_out[i*4 +: 4] = cells[i];
    end
endmodule
