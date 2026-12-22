module gba_fps (
    input logic clk, reset, pixel_we,
    input logic [15:0] pixel_addr,
    output logic [15:0] fps
);

    logic [25:0] timer;
    logic [15:0] frames;
    logic armed;

    always_ff @(posedge clk) begin
        if (reset) begin
            timer <= 0;
            frames <= 0;
            fps <= 0;
            armed <= 0;
        end else begin
            if (pixel_we && pixel_addr == 0)
                armed <= 1;

            if (pixel_we && pixel_addr == 38399 && armed)
                armed <= 0;

            if (timer == 26'd49999999) begin
                timer <= 0;
                fps <= frames + {15'b0, pixel_we && pixel_addr == 38399 && armed};
                frames <= 0;
            end else begin
                timer <= timer + 1'b1;

                if (pixel_we && pixel_addr == 38399 && armed)
                    frames <= frames + 1'b1;
            end
        end
    end

endmodule