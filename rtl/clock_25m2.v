`timescale 1ns/1ps
// 100 MHz -> 25.2 MHz: PFD=20 MHz, VCO=630 MHz, output divide=25.
// SIMULATION bypasses vendor primitives for portable functional tests only.
module clock_25m2(input clk100, output pixel_clk, output locked);
`ifdef SIMULATION
    reg sim_clk = 0;
    reg sim_locked = 0;
    always #19.841269841 sim_clk = ~sim_clk;
    initial begin
        repeat (20) @(posedge clk100);
        sim_locked = 1;
    end
    assign pixel_clk = sim_clk;
    assign locked = sim_locked;
`else
    wire clk_in, feedback, feedback_buf, pixel_raw;
    IBUF input_buffer (.I(clk100), .O(clk_in));
    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"), .CLKIN1_PERIOD(10.0),
        .DIVCLK_DIVIDE(5), .CLKFBOUT_MULT_F(31.5),
        .CLKOUT0_DIVIDE_F(25.0), .CLKOUT0_DUTY_CYCLE(0.5),
        .CLKOUT0_PHASE(0.0), .STARTUP_WAIT("FALSE")
    ) mmcm (
        .CLKIN1(clk_in), .CLKFBIN(feedback_buf), .CLKFBOUT(feedback),
        .CLKOUT0(pixel_raw), .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0),
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(),
        .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
    );
    BUFG feedback_buffer (.I(feedback), .O(feedback_buf));
    BUFG pixel_buffer (.I(pixel_raw), .O(pixel_clk));
`endif
endmodule
