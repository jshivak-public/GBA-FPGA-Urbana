//AI Assisted
module gba_keyboard (
    input logic [31:0] keycodes,
    output logic [9:0] keys
);

    always_comb begin
        keys = '0;

        for (int i = 0; i < 4; i++) begin
            case (keycodes[i*8 +: 8])
                8'h0B: keys[0] = 1;
                8'h0D: keys[1] = 1;
                8'h2A: keys[2] = 1;
                8'h28: keys[3] = 1;
                8'h4F: keys[4] = 1;
                8'h50: keys[5] = 1;
                8'h52: keys[6] = 1;
                8'h51: keys[7] = 1;
                8'h0F: keys[8] = 1;
                8'h0E: keys[9] = 1;
                default: ;
            endcase
        end
    end

endmodule