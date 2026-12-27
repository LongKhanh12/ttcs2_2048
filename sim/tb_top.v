`timescale 1ns/1ps
module tb_top;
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
        $display("PASS tb_top: startup, bounce, one-pulse hold, snapshot, sync pipeline, restart");
        $finish;
    end
    initial begin #5000000; $fatal(1,"Top test timeout"); end
endmodule
