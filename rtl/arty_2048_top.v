`timescale 1ns/1ps
module arty_2048_top #(
    parameter integer DEBOUNCE_CYCLES = 252000
)(
    input CLK100MHZ, input [3:0] btn, input sw0,
    output [3:0] led,
    output reg [3:0] vga_r, output reg [3:0] vga_g,
    output reg [3:0] vga_b, output reg vga_hs, output reg vga_vs
);
    wire clk, locked;
    clock_25m2 clock_generator (.clk100(CLK100MHZ), .pixel_clk(clk), .locked(locked));
    // Asynchronously assert, synchronously release the startup reset.
    (* ASYNC_REG = "TRUE" *) reg [3:0] reset_pipe = 4'b1111;
    always @(posedge clk or negedge locked)
        if (!locked) reset_pipe <= 4'b1111;
        else reset_pipe <= {reset_pipe[2:0], 1'b0};
    wire rst = reset_pipe[3];
    wire [3:0] btn_level, btn_pressed;
    wire new_game, unused_press;
    genvar b;
    generate for (b=0; b<4; b=b+1) begin: buttons
        debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) filter (
            .clk(clk), .rst(rst), .noisy(btn[b]),
            .level(btn_level[b]), .pressed(btn_pressed[b]));
    end endgenerate
    debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) switch_filter (
        .clk(clk), .rst(rst), .noisy(sw0),
        .level(new_game), .pressed(unused_press));
    // Simultaneous presses have fixed priority: left, right, up, down.
    wire [1:0] direction = btn_pressed[0] ? 2'd0 :
                           btn_pressed[1] ? 2'd1 :
                           btn_pressed[2] ? 2'd2 : 2'd3;
    wire [63:0] board;
    wire [31:0] score;
    wire won, game_over, busy;
    game_2048 game (
        .clk(clk), .rst(rst | new_game),
        .move_valid(|btn_pressed), .move_dir(direction),
        .board(board), .score(score), .won(won),
        .game_over(game_over), .busy(busy));
    wire [9:0] x, y;
    wire active, hs, vs, frame_blank;
    vga_timing timing (.clk(clk), .rst(rst), .x(x), .y(y),
        .active(active), .hs(hs), .vs(vs), .frame_blank(frame_blank));
    // Copy the completed game state only during vertical blanking.
    reg [63:0] display_board;
    reg [31:0] display_score;
    reg display_won, display_game_over;
    always @(posedge clk) begin
        if (rst) begin
            display_board <= 0; display_score <= 0;
            display_won <= 0; display_game_over <= 0;
        end else if (frame_blank && !busy) begin
            display_board <= board; display_score <= score;
            display_won <= won; display_game_over <= game_over;
        end
    end
    wire [11:0] rgb;
    renderer_2048 renderer (.x(x), .y(y), .active(active),
        .board(display_board), .score(display_score),
        .won(display_won), .game_over(display_game_over), .rgb(rgb));
    // Register RGB and both syncs together: exactly one pixel latency.
    always @(posedge clk) begin
        if (rst) begin
            vga_r <= 0; vga_g <= 0; vga_b <= 0;
            vga_hs <= 1; vga_vs <= 1;
        end else begin
            {vga_r, vga_g, vga_b} <= active ? rgb : 12'h000;
            vga_hs <= hs; vga_vs <= vs;
        end
    end
    assign led = {game_over, won, busy, locked};
endmodule
