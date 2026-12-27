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
