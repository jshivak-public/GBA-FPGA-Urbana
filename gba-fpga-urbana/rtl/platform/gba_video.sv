module gba_video (
    input logic gba_clk,
    input logic pixel_clk,
    input logic reset,

    input logic [15:0] pixel_addr,
    input logic [17:0] pixel_data,
    input logic pixel_we,

    output logic [5:0] red,
    output logic [5:0] green,
    output logic [5:0] blue,

    output logic hs,
    output logic vs,
    output logic vde
);

    logic [9:0] drawX, drawY;
    logic raw_hs, raw_vs, raw_vde;
    logic inside_image, inside_image_d;

    logic [9:0] gba_x, gba_y;
    logic [15:0] read_addr;
    logic [17:0] read_data;

    vga_controller vga (
        .pixel_clk(pixel_clk),
        .reset(reset),
        .hs(raw_hs),
        .vs(raw_vs),
        .active_nblank(raw_vde),
        .sync(),
        .drawX(drawX),
        .drawY(drawY)
    );

    always_comb begin
        inside_image = raw_vde &&
                       drawX >= 80 && drawX < 560 &&
                       drawY >= 80 && drawY < 400;

        gba_x = '0;
        gba_y = '0;
        read_addr = '0;

        if (inside_image) begin
            gba_x = (drawX - 80) >> 1;
            gba_y = (drawY - 80) >> 1;
            read_addr = gba_y * 240 + gba_x;
        end
    end

    gba_framebuffer fb (
        .wr_clk(gba_clk),
        .wr_en(pixel_we),
        .wr_addr(pixel_addr),
        .wr_data(pixel_data),
        .rd_clk(pixel_clk),
        .rd_addr(read_addr),
        .rd_data(read_data)
    );

    always_ff @(posedge pixel_clk) begin
        if (reset) begin
            inside_image_d <= 1'b0;
            hs <= 1'b1;
            vs <= 1'b1;
            vde <= 1'b0;
        end
        else begin
            inside_image_d <= inside_image;
            hs <= raw_hs;
            vs <= raw_vs;
            vde <= raw_vde;
        end
    end

    assign red = inside_image_d ? read_data[17:12] : 6'b0;
    assign green = inside_image_d ? read_data[11:6] : 6'b0;
    assign blue = inside_image_d ? read_data[5:0] : 6'b0;

endmodule