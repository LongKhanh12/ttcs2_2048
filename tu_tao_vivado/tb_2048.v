// Simulation only. Default simulation top: tb_2048.
// Define SIMULATION in sim_1, not in sources_1.

// ==================== tb_top.v ====================
`timescale 1ns/1ps
module tb_2048;
    reg test_passed = 0;
    reg clk100=0;
    always #5 clk100=~clk100;
    reg [3:0] btn=0;
    reg sw0=0;
    wire [3:0] led,r,g,b;
    wire hs,vs;
    integer pulses=0;
    integer i;
    reg [63:0] held_board;
    reg [11:0] expected_rgb;
    reg expected_hs,expected_vs;
    arty_2048_top #(.DEBOUNCE_CYCLES(4)) dut(clk100,btn,sw0,led,r,g,b,hs,vs);
    always @(posedge dut.clk) if (!dut.rst && dut.btn_pressed[0]) pulses=pulses+1;
    task tick;
        input integer n;
        integer k;
        begin for(k=0;k<n;k=k+1) @(negedge dut.clk); end
    endtask
    initial begin
        wait(dut.locked===1); wait(dut.rst===0); wait(dut.busy===0); tick(2);
        if(led[0]!==1 || dut.board===0) $fatal(1,"Startup failed");
        // A short glitch must not become a move.
        btn[0]=1; tick(1); btn[0]=0; tick(10);
        if(pulses!=0) $fatal(1,"Debouncer accepted bounce");
        // A stable hold generates precisely one pulse.
        btn[0]=1; tick(30);
        if(pulses!=1) $fatal(1,"Held button repeats or misses");
        btn[0]=0; tick(10);
        btn[0]=1; tick(15); btn[0]=0; tick(10);
        if(pulses!=2) $fatal(1,"Release/repress failed");
        wait(dut.busy===0); tick(2);
        // Exercise snapshot boundary without simulating an entire video frame.
        held_board=dut.board;
        dut.timing.x=0; dut.timing.y=480;
        tick(1);
        if(dut.display_board!==held_board) $fatal(1,"Blanking snapshot failed");
        // Compare registered outputs to all inputs at the preceding rising edge.
        dut.timing.x=50; dut.timing.y=90;
        #1;
        for(i=0;i<170;i=i+1) begin
            expected_rgb=dut.active ? dut.rgb : 12'h000;
            expected_hs=dut.hs; expected_vs=dut.vs;
            @(posedge dut.clk); #1;
            if({r,g,b}!==expected_rgb || hs!==expected_hs || vs!==expected_vs)
                $fatal(1,"RGB/sync pipeline mismatch");
            @(negedge dut.clk);
        end
        dut.timing.x=650; dut.timing.y=490;
        #1;
        for(i=0;i<170;i=i+1) begin
            expected_rgb=dut.active ? dut.rgb : 12'h000;
            expected_hs=dut.hs; expected_vs=dut.vs;
            @(posedge dut.clk); #1;
            if({r,g,b}!==expected_rgb || hs!==expected_hs || vs!==expected_vs)
                $fatal(1,"Blanking/sync pipeline mismatch");
            @(negedge dut.clk);
        end
        sw0=1; tick(12);
        if(!dut.new_game || dut.score!==0 || dut.won || dut.game_over)
            $fatal(1,"SW0 reset failed");
        sw0=0; tick(12); wait(dut.busy===0); tick(1);
        if(dut.board===0) $fatal(1,"SW0 did not restart game");
        test_passed = 1;
        $display("PASS tb_2048: startup, bounce, one-pulse hold, snapshot, sync pipeline, restart");
        $finish;
    end
    initial begin #5000000; $fatal(1,"Top test timeout"); end
endmodule


// ==================== tb_move_2048.v ====================
`timescale 1ns/1ps
module tb_move_2048;
    reg test_passed = 0;
    reg [15:0] line_in;
    wire [15:0] line_out;
    wire [31:0] score_delta;
    move_2048 dut (.line_in(line_in), .line_out(line_out), .score_delta(score_delta));
    integer a, b, c, d, i, used, position, expected_score, checks;
    integer compact [0:3];
    reg [15:0] expected;

    task check_line;
        begin
            // Independent reference: compact first, then consume pairs.
            used = 0;
            expected = 0;
            expected_score = 0;
            for (i = 0; i < 4; i = i + 1) compact[i] = 0;
            for (i = 0; i < 4; i = i + 1) begin
                if (line_in[i*4 +: 4] != 0) begin
                    compact[used] = line_in[i*4 +: 4];
                    used = used + 1;
                end
            end
            position = 0;
            i = 0;
            while (i < used) begin
                if ((i+1 < used) && (compact[i] == compact[i+1])) begin
                    expected[position*4 +: 4] = compact[i] + 1;
                    expected_score = expected_score + (1 << (compact[i]+1));
                    i = i + 2;
                end else begin
                    expected[position*4 +: 4] = compact[i];
                    i = i + 1;
                end
                position = position + 1;
            end
            #1;
            if ((line_out !== expected) || (score_delta !== expected_score))
                $fatal(1, "line %h: got %h score=%0d, expected %h score=%0d",
                       line_in, line_out, score_delta, expected, expected_score);
            checks = checks + 1;
        end
    endtask

    initial begin
        checks = 0;
        // Every four-cell combination of empty and 2..2048: 12^4 = 20736.
        for (a = 0; a < 12; a = a + 1)
            for (b = 0; b < 12; b = b + 1)
                for (c = 0; c < 12; c = c + 1)
                    for (d = 0; d < 12; d = d + 1) begin
                        line_in = {d[3:0], c[3:0], b[3:0], a[3:0]};
                        check_line;
                    end
        test_passed = 1;
        $display("PASS tb_move_2048: %0d exhaustive line cases", checks);
        $finish;
    end
endmodule


// ==================== tb_game_2048.v ====================
`timescale 1ns/1ps
module tb_game_2048;
    reg test_passed = 0;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;
    reg move_valid = 0;
    reg [1:0] move_dir = 0;
    wire [63:0] board;
    wire [31:0] score;
    wire won, game_over, busy;
    game_2048 dut (.clk(clk), .rst(rst), .move_valid(move_valid), .move_dir(move_dir),
                   .board(board), .score(score), .won(won), .game_over(game_over), .busy(busy));

    integer checks = 0;
    integer seed = 32'h12345678;
    integer iteration, direction_test, cell_test, count_test;
    reg [63:0] fixture, frozen;
    reg [31:0] frozen_score;

    task wait_ready;
        integer cycles;
        begin
            cycles = 0;
            while (busy && cycles < 70000) begin
                @(negedge clk);
                cycles = cycles + 1;
            end
            if (busy) $fatal(1, "game timed out waiting for ready");
        end
    endtask

    task reset_and_check;
        integer i, occupied;
        begin
            @(negedge clk); rst = 1; move_valid = 0;
            repeat (3) @(negedge clk);
            rst = 0;
            wait_ready;
            occupied = 0;
            for (i = 0; i < 16; i = i + 1) begin
                if (board[i*4 +: 4] != 0) begin
                    occupied = occupied + 1;
                    if ((board[i*4 +: 4] != 1) && (board[i*4 +: 4] != 2))
                        $fatal(1, "initial tile is not 2 or 4");
                end
            end
            if ((occupied != 2) || (score != 0) || won || game_over)
                $fatal(1, "reset did not produce a playable two-tile board");
            checks = checks + 1;
        end
    endtask

    // Deliberately deposit a fixture only when the public interface is idle.
    task set_board;
        input [63:0] fixture_board;
        begin
            wait_ready;
            @(negedge clk);
            dut.board = fixture_board;
            dut.score = 100;
            dut.won = 0;
            dut.game_over = 0;
            // Allow output-port/net propagation before the reference reads board
            // and score. XSim schedules this separately from the deposit.
            #1;
        end
    endtask

    task check_move;
        input [1:0] requested_direction;
        reg [63:0] original, expected;
        reg [31:0] original_score;
        reg expected_won, has_move;
        integer comp [0:3];
        integer result_line [0:3];
        integer row, p, idx, used, target, delta, added, value;
        begin
            original = board;
            original_score = score;
            expected = 0;
            delta = 0;
            // Reference consumes compacted pairs in edge-first order.
            for (row = 0; row < 4; row = row + 1) begin
                used = 0;
                for (p = 0; p < 4; p = p + 1) begin
                    comp[p] = 0;
                    result_line[p] = 0;
                end
                for (p = 0; p < 4; p = p + 1) begin
                    case (requested_direction)
                        0: idx = 4*row+p;
                        1: idx = 4*row+3-p;
                        2: idx = 4*p+row;
                        3: idx = 4*(3-p)+row;
                    endcase
                    value = original[idx*4 +: 4];
                    if (value != 0) begin comp[used] = value; used = used + 1; end
                end
                p = 0;
                target = 0;
                while (p < used) begin
                    if ((p+1 < used) && (comp[p] == comp[p+1])) begin
                        result_line[target] = comp[p] + 1;
                        delta = delta + (1 << (comp[p]+1));
                        p = p + 2;
                    end else begin result_line[target] = comp[p]; p = p + 1; end
                    target = target + 1;
                end
                for (p = 0; p < 4; p = p + 1) begin
                    case (requested_direction)
                        0: idx = 4*row+p;
                        1: idx = 4*row+3-p;
                        2: idx = 4*p+row;
                        3: idx = 4*(3-p)+row;
                    endcase
                    expected[idx*4 +: 4] = result_line[p];
                end
            end
            @(negedge clk); move_valid = 1; move_dir = requested_direction;
            @(negedge clk); move_valid = 0;
            wait_ready;
            if (score !== original_score + delta)
                $fatal(1, "wrong score: got %0d, expected %0d", score, original_score+delta);
            added = 0;
            for (p = 0; p < 16; p = p + 1) begin
                if (expected[p*4 +: 4] != 0) begin
                    if (board[p*4 +: 4] !== expected[p*4 +: 4])
                        $fatal(1, "wrong tile at %0d dir=%0d original=%h expected=%h got=%h",
                               p, requested_direction, original, expected, board);
                end else if (board[p*4 +: 4] != 0) begin
                    added = added + 1;
                    if ((board[p*4 +: 4] != 1) && (board[p*4 +: 4] != 2))
                        $fatal(1, "spawned tile is not 2 or 4");
                end
            end
            if ((expected == original) && ((board !== original) || added != 0))
                $fatal(1, "a no-op spawned a tile or changed the board");
            if ((expected != original) && (added != 1))
                $fatal(1, "a valid move must spawn exactly one tile; got %0d", added);
            expected_won = 0;
            has_move = 0;
            for (p = 0; p < 16; p = p + 1) begin
                if (board[p*4 +: 4] >= 11) expected_won = 1;
                if (board[p*4 +: 4] == 0) has_move = 1;
                if ((p%4 != 3) && (board[p*4 +: 4] == board[(p+1)*4 +: 4])) has_move = 1;
                if ((p<12) && (board[p*4 +: 4] == board[(p+4)*4 +: 4])) has_move = 1;
            end
            if ((won !== expected_won) || (game_over !== (!has_move && !expected_won)))
                $fatal(1, "incorrect win/loss flags");
            checks = checks + 1;
        end
    endtask

    initial begin
        reset_and_check;
        // Pair handling, gaps and no chain: [2,2,2,2], [2,2,4,0], [2,0,2,2], [4,4,8,8].
        for (direction_test = 0; direction_test < 4; direction_test = direction_test + 1) begin
            set_board(64'h3322_1101_0211_1111);
            check_move(direction_test[1:0]);
        end
        set_board(64'h0000_0000_0000_0321); // Already packed left, no merge.
        check_move(0);
        set_board(64'h2121_1212_2121_1212); // Full checkerboard, no legal move.
        check_move(0);
        if (!game_over) $fatal(1, "full checkerboard should lose");
        frozen = board;
        @(negedge clk); move_valid = 1; move_dir = 3;
        @(negedge clk); move_valid = 0;
        repeat (20) @(negedge clk);
        if (busy || board !== frozen) $fatal(1, "game-over board accepted a move");

        // Filling the final empty cell leaves no available move regardless of 2/4 spawn.
        set_board(64'h3434_4343_3434_3430);
        check_move(0);
        if (!game_over) $fatal(1, "final spawn should have caused game over");

        set_board(64'h0000_0000_0000_00AA); // 1024 + 1024 wins and scores 2048.
        check_move(0);
        if (!won || score != 2148) $fatal(1, "2048 win or score missing");
        frozen = board; frozen_score = score;
        @(negedge clk); move_valid = 1; move_dir = 1;
        @(negedge clk); move_valid = 0;
        repeat (20) @(negedge clk);
        if (busy || board !== frozen || score !== frozen_score)
            $fatal(1, "won board accepted a move");
        reset_and_check;

        // 1000 deterministic random boards, each checked in all four directions.
        for (iteration = 0; iteration < 1000; iteration = iteration + 1) begin
            fixture = 0;
            for (cell_test = 0; cell_test < 16; cell_test = cell_test + 1)
                fixture[cell_test*4 +: 4] = ($random(seed) & 32'h7fffffff) % 9;
            for (direction_test = 0; direction_test < 4; direction_test = direction_test + 1) begin
                set_board(fixture);
                check_move(direction_test[1:0]);
            end
        end
        test_passed = 1;
        $display("PASS tb_game_2048: %0d reset/directed/random move checks", checks);
        $finish;
    end

    initial begin
        #1000000000;
        $fatal(1, "testbench timeout");
    end
endmodule


// ==================== tb_vga_timing.v ====================
`timescale 1ns/1ps
module tb_vga_timing;
    reg test_passed = 0;
    reg clk=0, rst=1;
    always #5 clk=~clk;
    wire [9:0] x,y;
    wire active,hs,vs,frame_blank;
    integer i, j, visible_count, hs_count, vs_count, blank_count;
    vga_timing dut(clk,rst,x,y,active,hs,vs,frame_blank);
    initial begin
        repeat(2) @(negedge clk);
        rst=0;
        visible_count=0; hs_count=0; vs_count=0; blank_count=0;
        for (j=0;j<525;j=j+1) begin
            for (i=0;i<800;i=i+1) begin
                if (x!==i || y!==j) $fatal(1,"Counter mismatch at %0d,%0d",i,j);
                if (active!==(i<640 && j<480)) $fatal(1,"Visible region mismatch");
                if (hs!==!(i>=656 && i<752)) $fatal(1,"Horizontal sync mismatch");
                if (vs!==!(j>=490 && j<492)) $fatal(1,"Vertical sync mismatch");
                if(active) visible_count=visible_count+1;
                if(!hs) hs_count=hs_count+1;
                if(!vs) vs_count=vs_count+1;
                if(frame_blank) blank_count=blank_count+1;
                @(negedge clk);
            end
        end
        if(x!==0 || y!==0) $fatal(1,"Frame did not wrap");
        if(visible_count!=307200 || hs_count!=50400 || vs_count!=1600 || blank_count!=1)
            $fatal(1,"Frame totals incorrect");
        test_passed = 1;
        $display("PASS tb_vga_timing: 420000 pixels, sync widths, blanking, frame wrap");
        $finish;
    end
    initial begin #5000000; $fatal(1,"Timing test timeout"); end
endmodule


// ==================== tb_renderer_2048.v ====================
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

