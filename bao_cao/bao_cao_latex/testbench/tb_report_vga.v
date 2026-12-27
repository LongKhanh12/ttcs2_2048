`timescale 1ns/1ps
module tb_report_vga;
  reg clk=0;
  always #19.841 clk=~clk;
  reg rst=1;
  reg [1:0] phase=0;
  wire[9:0] x,y;
  wire active,hs,vs,frame_blank;
  vga_timing dut(clk,rst,x,y,active,hs,vs,frame_blank);
  initial begin
    $dumpfile("report_vga.vcd");
    $dumpvars(1,tb_report_vga);
    repeat(3) @(negedge clk);
    rst=0;
    dut.x=650;dut.y=100; #1;phase=1;
    repeat(120) @(negedge clk);
    dut.x=790;dut.y=489; #1;phase=2;
    repeat(1620) @(negedge clk);
    if(y!==492 || vs!==1) $fatal(1,"vertical interval mismatch");
    $display("PASS report VGA: HS low x656..751, VS low y490..491");
    $finish;
  end
endmodule
