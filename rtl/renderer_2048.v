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
