`timescale 1ns/1ps

module tb_gba_keyboard;
    logic [31:0] keycodes;
    wire [9:0] keys;

    gba_keyboard dut (.keycodes(keycodes), .keys(keys));

    task automatic check(input logic [31:0] codes, input logic [9:0] expected);
        keycodes = codes;
        #1;
        if (keys !== expected)
            $fatal(1, "keycodes=%08h expected=%03h actual=%03h", codes, expected, keys);
    endtask

    initial begin
        check(32'h00000000, 10'b0);
        check(32'h0000000b, 10'b0000000001); // H (A)
        check(32'h0000000d, 10'b0000000010); // J (B)
        check(32'h0000002a, 10'b0000000100); // Backspace
        check(32'h00000028, 10'b0000001000); // Enter
        check(32'h0000004f, 10'b0000010000); // Right
        check(32'h00000050, 10'b0000100000); // Left
        check(32'h00000052, 10'b0001000000); // Up
        check(32'h00000051, 10'b0010000000); // Down
        check(32'h0000000f, 10'b0100000000); // L (R)
        check(32'h0000000e, 10'b1000000000); // K (L)
        check(32'h0b0d4f52, 10'b0001010011); // A + B + Right + Up
        check(32'hff0b0b00, 10'b0000000001); // ignored and duplicate usage codes
        check(32'h00000000, 10'b0);
        $display("PASS: keyboard mapping");
        $finish;
    end
endmodule
