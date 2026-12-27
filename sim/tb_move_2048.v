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
