// All seven design modules are included below. Design top: arty_2048_top.

// ==================== arty_2048_top.v ====================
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


// ==================== clock_25m2.v ====================
`timescale 1ns/1ps
// 100 MHz -> 25.2 MHz: PFD=20 MHz, VCO=630 MHz, output divide=25.
// SIMULATION bypasses vendor primitives for portable functional tests only.
module clock_25m2(input clk100, output pixel_clk, output locked);
`ifdef SIMULATION
    reg sim_clk = 0;
    reg sim_locked = 0;
    always #19.841269841 sim_clk = ~sim_clk;
    initial begin
        repeat (20) @(posedge clk100);
        sim_locked = 1;
    end
    assign pixel_clk = sim_clk;
    assign locked = sim_locked;
`else
    wire clk_in, feedback, feedback_buf, pixel_raw;
    IBUF input_buffer (.I(clk100), .O(clk_in));
    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"), .CLKIN1_PERIOD(10.0),
        .DIVCLK_DIVIDE(5), .CLKFBOUT_MULT_F(31.5),
        .CLKOUT0_DIVIDE_F(25.0), .CLKOUT0_DUTY_CYCLE(0.5),
        .CLKOUT0_PHASE(0.0), .STARTUP_WAIT("FALSE")
    ) mmcm (
        .CLKIN1(clk_in), .CLKFBIN(feedback_buf), .CLKFBOUT(feedback),
        .CLKOUT0(pixel_raw), .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0),
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(),
        .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
    );
    BUFG feedback_buffer (.I(feedback), .O(feedback_buf));
    BUFG pixel_buffer (.I(pixel_raw), .O(pixel_clk));
`endif
endmodule


// ==================== debounce.v ====================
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


// ==================== game_2048.v ====================
`timescale 1ns/1ps
// All logic uses clk. move_valid is a one-clock pulse, accepted only when !busy.
// Directions: 0=left, 1=right, 2=up, 3=down.
// board[(row*4+column)*4 +: 4]: 0=empty, 1=2, ... 11=2048.
// The game stops on reaching 2048. Assert synchronous rst to restart.
module game_2048 (
    input  wire        clk,
    input  wire        rst,
    input  wire        move_valid,
    input  wire [1:0]  move_dir,
    output reg  [63:0] board,
    output reg  [31:0] score,
    output reg         won,
    output reg         game_over,
    output wire        busy
);
    localparam [2:0] S_IDLE = 0, S_ROWS = 1, S_AFTER_ROWS = 2,
                     S_SPAWN = 3, S_COMMIT = 4;
    reg [2:0] state;
    reg [63:0] work_board;
    reg [31:0] work_score;
    reg [1:0] direction;
    reg [1:0] line_index;
    reg [1:0] spawn_remaining;
    reg [15:0] rng;
    reg [15:0] line_in;
    wire [15:0] line_out;
    wire [31:0] line_score;
    reg work_won;
    reg work_has_move;
    integer k;
    integer n;
    integer address;

    assign busy = (state != S_IDLE);
    move_2048 collapse_line (.line_in(line_in), .line_out(line_out),
                             .score_delta(line_score));

    // Select the edge-first order; one line is processed per clock.
    always @* begin
        line_in = 0;
        address = 0;
        for (k = 0; k < 4; k = k + 1) begin
            case (direction)
                2'd0: address = line_index*4 + k;
                2'd1: address = line_index*4 + (3-k);
                2'd2: address = k*4 + line_index;
                default: address = (3-k)*4 + line_index;
            endcase
            line_in[k*4 +: 4] = work_board[address*4 +: 4];
        end
    end

    // Status is checked on the completed board, including the newly spawned tile.
    always @* begin
        work_won = 0;
        work_has_move = 0;
        for (n = 0; n < 16; n = n + 1) begin
            if (work_board[n*4 +: 4] >= 11) work_won = 1;
            if (work_board[n*4 +: 4] == 0) work_has_move = 1;
            if ((n % 4) < 3)
                if (work_board[n*4 +: 4] == work_board[(n+1)*4 +: 4])
                    work_has_move = 1;
            if (n < 12)
                if (work_board[n*4 +: 4] == work_board[(n+4)*4 +: 4])
                    work_has_move = 1;
        end
    end

    integer j;
    always @(posedge clk) begin
        if (rst) begin
            board <= 0;
            score <= 0;
            won <= 0;
            game_over <= 0;
            work_board <= 0;
            work_score <= 0;
            direction <= 0;
            line_index <= 0;
            spawn_remaining <= 2;
            state <= S_SPAWN;
            rng <= 16'hACE1;
        end else begin
            // Maximal-length 16-bit LFSR, advanced even while waiting for a player.
            rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};
            case (state)
                S_IDLE: begin
                    if (move_valid && !won && !game_over) begin
                        work_board <= board;
                        work_score <= score;
                        direction <= move_dir;
                        line_index <= 0;
                        state <= S_ROWS;
                    end
                end
                S_ROWS: begin
                    for (j = 0; j < 4; j = j + 1) begin
                        case (direction)
                            2'd0: work_board[(line_index*4+j)*4 +: 4] <= line_out[j*4 +: 4];
                            2'd1: work_board[(line_index*4+3-j)*4 +: 4] <= line_out[j*4 +: 4];
                            2'd2: work_board[(j*4+line_index)*4 +: 4] <= line_out[j*4 +: 4];
                            2'd3: work_board[((3-j)*4+line_index)*4 +: 4] <= line_out[j*4 +: 4];
                        endcase
                    end
                    work_score <= work_score + line_score;
                    if (line_index == 3) state <= S_AFTER_ROWS;
                    else line_index <= line_index + 1'b1;
                end
                S_AFTER_ROWS: begin
                    if (work_board != board) begin
                        spawn_remaining <= 1;
                        state <= S_SPAWN;
                    end else begin
                        // Invalid moves do not create a tile or change the score.
                        // Still refresh status, including a board with no legal move.
                        state <= S_COMMIT;
                    end
                end
                S_SPAWN: begin
                    // Rejection sampling: pick an empty cell and a decimal digit.
                    // Digit 0 creates a 4, digits 1..9 create a 2 (~10% / 90%).
                    // There is always an empty cell when this state is entered.
                    if ((rng[7:4] < 10) && (work_board[rng[3:0]*4 +: 4] == 0)) begin
                        work_board[rng[3:0]*4 +: 4] <= (rng[7:4] == 0) ? 4'd2 : 4'd1;
                        if (spawn_remaining == 1) state <= S_COMMIT;
                        else spawn_remaining <= spawn_remaining - 1'b1;
                    end
                end
                S_COMMIT: begin
                    board <= work_board;
                    score <= work_score;
                    won <= work_won;
                    game_over <= !work_has_move && !work_won;
                    state <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule


// ==================== move_2048.v ====================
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


// ==================== renderer_2048.v ====================
`timescale 1ns / 1ps
// Combinational pixel generator. Latch rgb together with sync/blanking in top.
// Cells are row-major, four bits per cell: 0 = empty, n = 2**n.
module renderer_2048 (
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    input  wire        active,
    input  wire [63:0] board,
    input  wire [31:0] score,
    input  wire        won,
    input  wire        game_over,
    output reg  [11:0] rgb
);
    // Each constant is seven rows, top first, five pixels per row.
    function [34:0] font;
        input [7:0] ch;
        begin
            case (ch)
                "0": font = {5'b01110,5'b10001,5'b10011,5'b10101,5'b11001,5'b10001,5'b01110};
                "1": font = {5'b00100,5'b01100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                "2": font = {5'b01110,5'b10001,5'b00001,5'b00010,5'b00100,5'b01000,5'b11111};
                "3": font = {5'b11110,5'b00001,5'b00001,5'b01110,5'b00001,5'b00001,5'b11110};
                "4": font = {5'b00010,5'b00110,5'b01010,5'b10010,5'b11111,5'b00010,5'b00010};
                "5": font = {5'b11111,5'b10000,5'b10000,5'b11110,5'b00001,5'b00001,5'b11110};
                "6": font = {5'b01110,5'b10000,5'b10000,5'b11110,5'b10001,5'b10001,5'b01110};
                "7": font = {5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b01000,5'b01000};
                "8": font = {5'b01110,5'b10001,5'b10001,5'b01110,5'b10001,5'b10001,5'b01110};
                "9": font = {5'b01110,5'b10001,5'b10001,5'b01111,5'b00001,5'b00001,5'b01110};
                "A": font = {5'b01110,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "B": font = {5'b11110,5'b10001,5'b10001,5'b11110,5'b10001,5'b10001,5'b11110};
                "C": font = {5'b01111,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b01111};
                "D": font = {5'b11110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b11110};
                "E": font = {5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b11111};
                "F": font = {5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b10000};
                "G": font = {5'b01111,5'b10000,5'b10000,5'b10111,5'b10001,5'b10001,5'b01110};
                "H": font = {5'b10001,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "I": font = {5'b01110,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                "J": font = {5'b00111,5'b00010,5'b00010,5'b00010,5'b00010,5'b10010,5'b01100};
                "K": font = {5'b10001,5'b10010,5'b10100,5'b11000,5'b10100,5'b10010,5'b10001};
                "L": font = {5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b11111};
                "M": font = {5'b10001,5'b11011,5'b10101,5'b10101,5'b10001,5'b10001,5'b10001};
                "N": font = {5'b10001,5'b11001,5'b10101,5'b10011,5'b10001,5'b10001,5'b10001};
                "O": font = {5'b01110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "P": font = {5'b11110,5'b10001,5'b10001,5'b11110,5'b10000,5'b10000,5'b10000};
                "Q": font = {5'b01110,5'b10001,5'b10001,5'b10001,5'b10101,5'b10010,5'b01101};
                "R": font = {5'b11110,5'b10001,5'b10001,5'b11110,5'b10100,5'b10010,5'b10001};
                "S": font = {5'b01111,5'b10000,5'b10000,5'b01110,5'b00001,5'b00001,5'b11110};
                "T": font = {5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100};
                "U": font = {5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "V": font = {5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01010,5'b00100};
                "W": font = {5'b10001,5'b10001,5'b10001,5'b10101,5'b10101,5'b10101,5'b01010};
                "X": font = {5'b10001,5'b10001,5'b01010,5'b00100,5'b01010,5'b10001,5'b10001};
                "Y": font = {5'b10001,5'b10001,5'b01010,5'b00100,5'b00100,5'b00100,5'b00100};
                "Z": font = {5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b10000,5'b11111};
                "-": font = {5'b00000,5'b00000,5'b00000,5'b11111,5'b00000,5'b00000,5'b00000};
                ":": font = {5'b00000,5'b00100,5'b00100,5'b00000,5'b00100,5'b00100,5'b00000};
                default: font = 35'b0;
            endcase
        end
    endfunction

    function [11:0] tile_color;
        input [3:0] exponent;
        begin
            case (exponent)
                 0: tile_color = 12'h344;
                 1: tile_color = 12'hEED;
                 2: tile_color = 12'hEDC;
                 3: tile_color = 12'hFBA;
                 4: tile_color = 12'hF98;
                 5: tile_color = 12'hF76;
                 6: tile_color = 12'hF54;
                 7: tile_color = 12'hED7;
                 8: tile_color = 12'hEC6;
                 9: tile_color = 12'hEB4;
                10: tile_color = 12'hEA3;
                11: tile_color = 12'hFD5;
                default: tile_color = 12'h6BA;
            endcase
        end
    endfunction

    // Six decimal digits. No divider or ROM initialization file is needed.
    reg [19:0] bounded_score;
    reg [23:0] score_bcd;
    integer bit_index, digit_index;
    always @* begin
        bounded_score = (score > 32'd999999) ? 20'd999999 : score[19:0];
        score_bcd = 24'b0;
        for (bit_index = 19; bit_index >= 0; bit_index = bit_index - 1) begin
            for (digit_index = 0; digit_index < 6; digit_index = digit_index + 1)
                if (score_bcd[digit_index*4 +: 4] >= 5)
                    score_bcd[digit_index*4 +: 4] = score_bcd[digit_index*4 +: 4] + 4'd3;
            score_bcd = {score_bcd[22:0], bounded_score[bit_index]};
        end
    end

    integer col, row, lx, ly, cell_index;
    reg [3:0] exponent;
    reg [127:0] text;
    integer text_length, text_x, text_y, text_scale;
    reg [9:0] dx, dy;
    reg [7:0] char_index, font_x, font_y;
    integer cell_width;
    reg text_valid;
    reg [11:0] ink;
    reg [7:0] character;
    reg [34:0] glyph;

    always @* begin
        rgb = 12'h122;
        col = 0; row = 0; lx = 0; ly = 0; cell_index = 0;
        exponent = 0;
        text = 0; text_length = 0; text_x = 0; text_y = 0;
        text_scale = 1; text_valid = 0; ink = 12'hEED;
        dx = 0; dy = 0; char_index = 0; font_x = 0; font_y = 0;
        cell_width = 6; character = 0; glyph = 0;

        // Header.
        if (x >= 24 && x < 168 && y >= 16 && y < 58) begin
            text = "2048"; text_length = 4;
            text_x = 24; text_y = 16; text_scale = 6;
            text_valid = 1; ink = 12'hFD5;
        end
        if (x >= 188 && x < 272 && y >= 20 && y < 34) begin
            text = "ARTY A7"; text_length = 7;
            text_x = 188; text_y = 20; text_scale = 2;
            text_valid = 1; ink = 12'hACB;
        end
        if (x >= 188 && x < 284 && y >= 42 && y < 49) begin
            text = "MERGE TO 2048"; text_length = 13;
            text_x = 188; text_y = 42; text_scale = 1;
            text_valid = 1; ink = 12'h789;
        end

        // Board area: four 96-pixel cells in each dimension.
        if (x >= 24 && x < 408 && y >= 72 && y < 456) begin
            rgb = 12'h233;
            if      (x >= 312) col = 3;
            else if (x >= 216) col = 2;
            else if (x >= 120) col = 1;
            if      (y >= 360) row = 3;
            else if (y >= 264) row = 2;
            else if (y >= 168) row = 1;
            lx = x - 24 - col*96;
            ly = y - 72 - row*96;
            cell_index = row*4 + col;
            exponent = board[cell_index*4 +: 4];
            // Small chamfers keep the tiles soft without using a framebuffer.
            if (lx >= 5 && lx < 91 && ly >= 5 && ly < 91 &&
                lx + ly >= 16 && (95-lx) + ly >= 16 &&
                lx + (95-ly) >= 16 && (95-lx) + (95-ly) >= 16)
                rgb = tile_color(exponent);

            text_scale = 3;
            case (exponent)
                 1: begin text = "2";     text_length = 1; end
                 2: begin text = "4";     text_length = 1; end
                 3: begin text = "8";     text_length = 1; end
                 4: begin text = "16";    text_length = 2; end
                 5: begin text = "32";    text_length = 2; end
                 6: begin text = "64";    text_length = 2; end
                 7: begin text = "128";   text_length = 3; end
                 8: begin text = "256";   text_length = 3; end
                 9: begin text = "512";   text_length = 3; end
                10: begin text = "1024";  text_length = 4; end
                11: begin text = "2048";  text_length = 4; end
                12: begin text = "4096";  text_length = 4; end
                13: begin text = "8192";  text_length = 4; end
                14: begin text = "16384"; text_length = 5; text_scale = 2; end
                15: begin text = "32768"; text_length = 5; text_scale = 2; end
                default: begin text = 0; text_length = 0; end
            endcase
            text_x = 24 + col*96 + (96 - text_length*6*text_scale + text_scale)/2;
            text_y = 72 + row*96 + (96 - 7*text_scale)/2;
            text_valid = (exponent != 0);
            ink = (exponent <= 2 || exponent >= 7) ? 12'h432 : 12'hFFF;
        end

        // Sidebar cards.
        if (x >= 432 && x < 616 && y >= 72 && y < 140)
            rgb = 12'h233;
        if (x >= 444 && x < 504 && y >= 82 && y < 96) begin
            text = "SCORE"; text_length = 5;
            text_x = 444; text_y = 82; text_scale = 2;
            text_valid = 1; ink = 12'h9BA;
        end
        if (x >= 444 && x < 552 && y >= 108 && y < 129) begin
            text = {80'b0, (8'h30 + {4'b0,score_bcd[23:20]}),
                           (8'h30 + {4'b0,score_bcd[19:16]}),
                           (8'h30 + {4'b0,score_bcd[15:12]}),
                           (8'h30 + {4'b0,score_bcd[11:8]}),
                           (8'h30 + {4'b0,score_bcd[7:4]}),
                           (8'h30 + {4'b0,score_bcd[3:0]})};
            text_length = 6; text_x = 444; text_y = 108; text_scale = 3;
            text_valid = 1; ink = 12'hFFE;
        end
        if (x >= 432 && x < 616 && y >= 154 && y < 226)
            rgb = won ? 12'h454 : game_over ? 12'h533 : 12'h234;
        if (x >= 444 && x < 606 && y >= 169 && y < 190) begin
            if (won) begin
                text = "YOU WIN"; text_length = 7; text_scale = 3;
                ink = 12'hFD5;
            end else if (game_over) begin
                text = "GAME OVER"; text_length = 9; text_scale = 2;
                ink = 12'hFBA;
            end else begin
                text = "PLAY"; text_length = 4; text_scale = 3;
                ink = 12'hACB;
            end
            text_x = 444; text_y = 169; text_valid = 1;
        end
        if (x >= 444 && x < 606 && y >= 205 && y < 212) begin
            if (won || game_over) begin text = "SW0: RESTART"; text_length = 12; end
            else begin text = "REACH 2048"; text_length = 10; end
            text_x = 444; text_y = 205; text_scale = 1;
            text_valid = 1; ink = 12'hABC;
        end

        if (x >= 432 && x < 528 && y >= 248 && y < 262) begin
            text = "CONTROLS"; text_length = 8;
            text_x = 432; text_y = 248; text_scale = 2;
            text_valid = 1; ink = 12'h9BA;
        end
        if (x >= 432 && x < 552 && y >= 282 && y < 296) begin
            text = "BTN0 LEFT"; text_length = 9;
            text_x = 432; text_y = 282; text_scale = 2; text_valid = 1;
        end
        if (x >= 432 && x < 552 && y >= 310 && y < 324) begin
            text = "BTN1 RIGHT"; text_length = 10;
            text_x = 432; text_y = 310; text_scale = 2; text_valid = 1;
        end
        if (x >= 432 && x < 552 && y >= 338 && y < 352) begin
            text = "BTN2 UP"; text_length = 7;
            text_x = 432; text_y = 338; text_scale = 2; text_valid = 1;
        end
        if (x >= 432 && x < 552 && y >= 366 && y < 380) begin
            text = "BTN3 DOWN"; text_length = 9;
            text_x = 432; text_y = 366; text_scale = 2; text_valid = 1;
        end
        if (x >= 432 && x < 600 && y >= 416 && y < 430) begin
            text = "SW0 NEW GAME"; text_length = 12;
            text_x = 432; text_y = 416; text_scale = 2;
            text_valid = 1; ink = 12'hFD5;
        end
        if (x >= 432 && x < 600 && y >= 440 && y < 447) begin
            text = "ON THEN OFF"; text_length = 11;
            text_x = 432; text_y = 440; text_scale = 1;
            text_valid = 1; ink = 12'h789;
        end

        // One shared glyph lookup for the selected text region.
        dx = x - text_x;
        dy = y - text_y;
        case (text_scale)
            2: begin cell_width = 12; font_y = dy/2; char_index = dx/12; font_x = (dx%12)/2; end
            3: begin cell_width = 18; font_y = dy/3; char_index = dx/18; font_x = (dx%18)/3; end
            6: begin cell_width = 36; font_y = dy/6; char_index = dx/36; font_x = (dx%36)/6; end
            default: begin cell_width = 6; font_y = dy; char_index = dx/6; font_x = dx%6; end
        endcase
        if (text_valid && x >= text_x && y >= text_y &&
            dx < text_length*cell_width && dy < 7*text_scale &&
            char_index < text_length && font_x < 5 && font_y < 7) begin
            character = text[(text_length-1-char_index)*8 +: 8];
            glyph = font(character);
            if (glyph[34 - font_y*5 - font_x]) rgb = ink;
        end
        if (!active) rgb = 12'h000;
    end
endmodule


// ==================== vga_timing.v ====================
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

