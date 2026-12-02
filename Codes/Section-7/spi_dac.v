`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
/*
Copyright (c) 2025 Namaste FPGA Technologies

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
*/
//////////////////////////////////////////////////////////////////////////////////

module spi_dac(
    // General usage
    input  wire        sys_clk,
    input  wire        rst_n,

    // Pmod interface signals
    output wire        mosi1,
    output wire        sclk,
    output wire        cs_n,

    // User interface signals
    input  wire [11:0] dac_in1,
    input  wire        start,
    output wire        done
);

// -----------------------------------------------------------------------------
// Clock Divider: Output frequency = sys_clk / 10
// -----------------------------------------------------------------------------

reg [2:0] clk_count;
reg       clk_12mhz;

always @(posedge sys_clk or negedge rst_n) begin
    if (!rst_n) begin
        clk_count <= 3'd0;
        clk_12mhz <= 1'b0;
    end
    else begin
        if (clk_count == 3'd4) begin
            clk_count <= 3'd0;
            clk_12mhz <= ~clk_12mhz;
        end
        else begin
            clk_count <= clk_count + 1'b1;
        end
    end
end

assign sclk = clk_12mhz;

// -----------------------------------------------------------------------------
// Signal Declarations
// -----------------------------------------------------------------------------

reg [3:0]  shiftCounter;
reg [15:0] temp1,temp2;

// State Machine Parameters
parameter IDLE        = 2'd0,
          CHECK_START = 2'd1,
          SAMPLE      = 2'd2,
          SHIFT_DATA  = 2'd3;

reg [1:0] state, nstate;

// -----------------------------------------------------------------------------
// Data Register: Parallel Load
// -----------------------------------------------------------------------------

always @(posedge clk_12mhz or negedge rst_n) begin
    if (!rst_n)
        temp1 <= 16'h0000;
    else if (state == SAMPLE)
        temp1 <= {4'b0000, dac_in1};
end

// Serial Output
assign mosi1 = temp1[15-shiftCounter];

// -----------------------------------------------------------------------------
// Shift Counter
// -----------------------------------------------------------------------------

always @(posedge clk_12mhz or negedge rst_n) begin
    if (!rst_n)
        shiftCounter <= 4'b0000;
    else if (state == SAMPLE)
        shiftCounter <= 4'b0000;
    else if (state == SHIFT_DATA)
        shiftCounter <= shiftCounter + 1'b1;
    else
        shiftCounter <= 4'b0000;
end

// -----------------------------------------------------------------------------
// State Register
// -----------------------------------------------------------------------------

always @(posedge clk_12mhz or negedge rst_n) begin
    if (!rst_n)
        state = IDLE;
    else
        state = nstate;
end

// -----------------------------------------------------------------------------
// Next-State Logic
// -----------------------------------------------------------------------------

always @(*) begin
    case (state)
        IDLE: begin
            nstate = CHECK_START;
        end

        CHECK_START: begin
            if (start)
                nstate = SAMPLE;
            else
                nstate = CHECK_START;
        end

        SAMPLE: begin
            nstate = SHIFT_DATA;
        end

        SHIFT_DATA: begin
            if (done)
                nstate = CHECK_START;
            else
                nstate = SHIFT_DATA;
        end

        default: nstate = IDLE;
    endcase
end
