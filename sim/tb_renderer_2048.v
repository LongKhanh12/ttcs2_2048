`timescale 1ns / 1ps
module tb_renderer_2048;
    reg test_passed = 0;
    reg [9:0] x;
    reg [9:0] y;
    reg active;
    reg [63:0] board;
    reg [31:0] score;
    reg won;
    reg game_over;
    wire [11:0] rgb;
    integer fd, px, py, trial, k, decimal_value, exponent, ink_pixels;
    reg [23:0] expected_bcd;
    reg [11:0] expected_ink;
    reg [2047:0] ppm_path;
    renderer_2048 dut (x,y,active,board,score,won,game_over,rgb);

    task check_pixel;
        input integer cx, cy;
        input [11:0] expected;
        begin
            x = cx; y = cy; #1;
            if (rgb !== expected) begin
                $display("FAIL renderer pixel (%0d,%0d): got %03h expected %03h", cx,cy,rgb,expected);
                $fatal(1);
            end
        end
    endtask

    // Hand-counted lit pixels of the decimal numeral strings, including scale.
    function integer numeral_pixels;
        input integer e;
        begin
            case (e)
                 1: numeral_pixels = 126; // 2
                 2: numeral_pixels = 126; // 4
                 3: numeral_pixels = 153; // 8
                 4: numeral_pixels = 234; // 16
                 5: numeral_pixels = 261; // 32
                 6: numeral_pixels = 270; // 64
                 7: numeral_pixels = 369; // 128
                 8: numeral_pixels = 423; // 256
                 9: numeral_pixels = 369; // 512
                10: numeral_pixels = 513; // 1024
                11: numeral_pixels = 576; // 2048
                12: numeral_pixels = 585; // 4096
                13: numeral_pixels = 513; // 8192
                14: numeral_pixels = 288; // 16384, 2x glyphs
                15: numeral_pixels = 292; // 32768, 2x glyphs
                default: numeral_pixels = 0;
            endcase
        end
    endfunction

    initial begin
        // Apply initial values after all combinational processes are waiting.
        #1;
        x = 1023; y = 1023; active = 1; board = 0;
        score = 0; won = 0; game_over = 0;
        check_pixel(0,0,12'h122);
        check_pixel(24,72,12'h233);
        check_pixel(40,90,12'h344);
        board[3:0] = 1;
        check_pixel(40,90,12'hEED);
        check_pixel(68,110,12'h432); // top stroke of the centred 2
        check_pixel(64,110,12'hEED); // whitespace just left of that stroke
        active = 0;
        check_pixel(68,110,12'h000);
        active = 1;
        won = 1;
        check_pixel(433,155,12'h454);
        won = 0; game_over = 1;
        check_pixel(433,155,12'h533);
        game_over = 0;
        score = 32'd123456; #1;
        if (dut.score_bcd !== 24'h123456) $fatal(1,"score decimal conversion");
        score = 32'd4294967295; #1;
        if (dut.score_bcd !== 24'h999999) $fatal(1,"score display saturation");
        score = 32'd20480; #1;
        if (dut.score_bcd !== 24'h020480) $fatal(1,"score leading zero");
        // Independent arithmetic reference, unlike RTL's shift/add conversion.
        for (trial = 0; trial < 1000; trial = trial + 1) begin
            score = $random & 32'h000FFFFF;
            decimal_value = (score > 999999) ? 999999 : score;
            expected_bcd = 0;
            for (k = 0; k < 6; k = k + 1) begin
                expected_bcd[k*4 +: 4] = decimal_value % 10;
                decimal_value = decimal_value / 10;
            end
            #1;
            if (dut.score_bcd !== expected_bcd)
                $fatal(1,"score %0d expected BCD %06h got %06h",score,expected_bcd,dut.score_bcd);
        end
        // Check that every supported numeral is present and entirely in its tile.
        for (exponent = 1; exponent <= 15; exponent = exponent + 1) begin
            board = 0; board[3:0] = exponent;
            ink_pixels = 0;
            expected_ink = (exponent <= 2 || exponent >= 7) ? 12'h432 : 12'hFFF;
            for (py = 72; py < 168; py = py + 1) begin
                for (px = 24; px < 120; px = px + 1) begin
                    x = px; y = py; #1;
                    if (rgb == expected_ink) ink_pixels = ink_pixels + 1;
                end
            end
            if (ink_pixels != numeral_pixels(exponent))
                $fatal(1,"numeral 2^%0d expected %0d lit pixels, got %0d",exponent,numeral_pixels(exponent),ink_pixels);
        end
        // Full-frame raster for a visual check, only when +ppm=path is supplied.
        if ($value$plusargs("ppm=%s", ppm_path)) begin
            board = 64'h0BA9876504320121;
            score = 32'd20480;
            won = 1;
            fd = $fopen(ppm_path,"w");
            if (fd == 0) $fatal(1,"cannot open PPM output");
            $fwrite(fd,"P3\n640 480\n255\n");
            for (py = 0; py < 480; py = py + 1) begin
                for (px = 0; px < 640; px = px + 1) begin
                    x = px; y = py; #1;
                    $fwrite(fd,"%0d %0d %0d\n",rgb[11:8]*17,rgb[7:4]*17,rgb[3:0]*17);
                end
            end
            $fclose(fd);
            $display("Wrote renderer preview: %0s", ppm_path);
        end
        test_passed = 1;
        $display("PASS tb_renderer_2048");
        $finish;
    end
endmodule
