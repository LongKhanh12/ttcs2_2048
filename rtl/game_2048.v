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
