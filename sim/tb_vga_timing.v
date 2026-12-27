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
