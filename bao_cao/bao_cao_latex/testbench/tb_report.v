`timescale 1ns/1ps
module tb_report;
  reg clk=0;
  always #19.841 clk=~clk; // functional simulation, approximately 25.2 MHz
  reg rst=1, move_valid=0;
  reg [1:0] move_dir=0;
  wire [63:0] board;
  wire [31:0] score;
  wire won,game_over,busy;
  reg [15:0] line_in=0;
  wire [15:0] line_out;
  wire [31:0] delta;
  reg [1:0] phase=0;
  wire [2:0] state=game.state;
  wire [1:0] line_index=game.line_index;
  game_2048 game(clk,rst,move_valid,move_dir,board,score,won,game_over,busy);
  move_2048 line_unit(line_in,line_out,delta);
  integer i, occupied;
  initial begin
    $dumpfile("report_game.vcd");
    $dumpvars(1,tb_report);
    line_in=16'h1111; #1;
    if(line_out!==16'h0022 || delta!==8) $fatal(1,"2222 merge failed");
    #78; line_in=16'h0211; #1;
    if(line_out!==16'h0022 || delta!==4) $fatal(1,"224 no-chain failed");
    #79; line_in=16'h1101; #1;
    if(line_out!==16'h0012 || delta!==4) $fatal(1,"gap failed");
    #79; line_in=16'h0321; #1;
    if(line_out!==16'h0321 || delta!==0) $fatal(1,"no-op failed");
    repeat(3) @(negedge clk);
    rst=0;
    wait(busy===0);
    @(negedge clk);
    game.board=64'h0000_0000_0000_1111;
    game.score=0; game.won=0;game.game_over=0;
    #1; phase=1;
    repeat(2) @(negedge clk);
    move_valid=1;
    @(negedge clk); move_valid=0;
    wait(busy===0); #1;
    if(score!==8 || board[7:0]!==8'h22) $fatal(1,"game merge failed");
    occupied=0;
    for(i=0;i<16;i=i+1) if(board[i*4+:4]!=0) occupied=occupied+1;
    if(occupied!=3) $fatal(1,"must spawn one new tile");
    $display("PASS report game: board=%h score=%0d",board,score);
    repeat(3) @(negedge clk);
    $finish;
  end
  initial begin #10000000; $fatal(1,"report timeout");end
endmodule
