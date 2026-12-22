`timescale 1ns/1ps

module tb_ddram_to_mig;
    logic clk = 1'b0;
    always #5 clk = ~clk;

    logic reset = 1;
    logic [28:0] DDRAM_ADDR = 0;
    logic [7:0] DDRAM_BURSTCNT = 0;
    logic DDRAM_RD = 0, DDRAM_WE = 0;
    logic [63:0] DDRAM_DIN = 0;
    logic [7:0] DDRAM_BE = 0;
    wire DDRAM_BUSY, DDRAM_DOUT_READY;
    wire [63:0] DDRAM_DOUT;
    wire [26:0] app_addr;
    wire [2:0] app_cmd;
    wire app_en;
    logic app_rdy = 0;
    wire [63:0] app_wdf_data;
    wire [7:0] app_wdf_mask;
    wire app_wdf_wren, app_wdf_end;
    logic app_wdf_rdy = 0;
    logic [63:0] app_rd_data = 0;
    logic app_rd_data_valid = 0, app_rd_data_end = 0;

    ddram_to_mig #(.SWAP_HALVES(1'b1)) dut (.*);

    task automatic verify(input logic ok, input string description);
        if (ok !== 1'b1)
            $fatal(1, "Failed: %s", description);
    endtask

    initial begin
        repeat (3) @(negedge clk);
        verify(DDRAM_BUSY && !app_en && !app_wdf_wren, "reset gates transactions");
        reset = 0;
        #1;
        verify(!DDRAM_BUSY, "idle after reset");

        // Two consecutive words within the same aligned MIG burst.
        @(negedge clk);
        DDRAM_ADDR = 29'd2;
        DDRAM_BURSTCNT = 8'd2;
        DDRAM_RD = 1;
        @(negedge clk);
        DDRAM_RD = 0;
        verify(app_en && app_cmd == 3'b001 && app_addr == 27'd8, "aligned read command");
        repeat (2) begin
            @(negedge clk);
            verify(app_en && app_addr == 27'd8, "read command holds while stalled");
        end
        app_rdy = 1;
        @(negedge clk);
        app_rdy = 0;
        verify(!app_en, "read command accepted");

        app_rd_data = 64'h1122334455667788;
        app_rd_data_valid = 1;
        app_rd_data_end = 0;
        @(negedge clk);
        app_rd_data = 64'h8877665544332211;
        app_rd_data_end = 1;
        @(negedge clk);
        app_rd_data_valid = 0;
        app_rd_data_end = 0;
        verify(DDRAM_DOUT_READY && DDRAM_DOUT == 64'h8877665544332211, "even word uses second beat");
        @(negedge clk);
        verify(DDRAM_DOUT_READY && DDRAM_DOUT == 64'h1122334455667788, "odd word uses first beat");
        @(negedge clk);
        verify(!DDRAM_BUSY && !DDRAM_DOUT_READY, "read burst completes");

        // Odd-address partial write uses beat zero with SWAP_HALVES enabled.
        DDRAM_ADDR = 29'd3;
        DDRAM_DIN = 64'hDEADBEEF01234567;
        DDRAM_BE = 8'h35;
        DDRAM_WE = 1;
        @(negedge clk);
        DDRAM_WE = 0;
        verify(app_wdf_wren && !app_wdf_end && app_wdf_data == 64'hDEADBEEF01234567
            && app_wdf_mask == 8'hca, "write data and inverted byte enables");
        @(negedge clk);
        verify(app_wdf_wren && !app_wdf_end && app_wdf_mask == 8'hca, "write beat holds while stalled");
        app_wdf_rdy = 1;
        @(negedge clk);
        verify(app_wdf_wren && app_wdf_end && app_wdf_mask == 8'hff, "unused beat fully masked");
        @(negedge clk);
        app_wdf_rdy = 0;
        verify(app_en && app_cmd == 3'b000 && app_addr == 27'd8, "aligned write command");
        @(negedge clk);
        app_rdy = 1;
        @(negedge clk);
        app_rdy = 0;
        verify(!DDRAM_BUSY && !app_en && !app_wdf_wren, "write completes");

        $display("PASS: DDR3/MIG adapter");
        $finish;
    end

    initial begin
        #10000;
        $fatal(1, "Timed out");
    end
endmodule
