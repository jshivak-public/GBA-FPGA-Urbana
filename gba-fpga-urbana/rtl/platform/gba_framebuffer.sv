//We used ChatGPT to help us write this module.
module gba_framebuffer (
    input logic wr_clk,
    input logic wr_en,
    input logic [15:0] wr_addr,
    input logic [17:0] wr_data,

    input logic rd_clk,
    input logic [15:0] rd_addr,
    output logic [17:0] rd_data
);

    wire [8:0] bank_data [0:18];
    wire [8:0] pixel;
    logic [4:0] rd_bank;
    logic rd_valid;

    generate
        for (genvar b = 0; b < 19; b++) begin : banks

            wire bank_wr;
            wire bank_rd;

            assign bank_wr = wr_en &&
                             wr_addr < 38400 &&
                             wr_addr[15:11] == b;

            assign bank_rd = rd_addr[15:11] == b;

            xpm_memory_sdpram #(
                .ADDR_WIDTH_A(11),
                .ADDR_WIDTH_B(11),
                .BYTE_WRITE_WIDTH_A(9),
                .CLOCKING_MODE("independent_clock"),
                .ECC_MODE("no_ecc"),
                .MEMORY_PRIMITIVE("block"),
                .MEMORY_SIZE(18432),
                .READ_DATA_WIDTH_B(9),
                .WRITE_DATA_WIDTH_A(9),
                .READ_LATENCY_B(1),
                .WRITE_MODE_B("no_change"),
                .MEMORY_INIT_FILE("none"),
                .MEMORY_INIT_PARAM("0")
            ) ram (
                .clka(wr_clk),
                .ena(bank_wr),
                .wea(bank_wr),
                .addra(wr_addr[10:0]),
                .dina({wr_data[17:15], wr_data[11:9], wr_data[5:3]}),

                .clkb(rd_clk),
                .enb(bank_rd),
                .addrb(rd_addr[10:0]),
                .doutb(bank_data[b]),

                .rstb(1'b0),
                .regceb(1'b1),
                .sleep(1'b0),
                .injectsbiterra(1'b0),
                .injectdbiterra(1'b0),
                .sbiterrb(),
                .dbiterrb()
            );

        end
    endgenerate

    always_ff @(posedge rd_clk) begin
        rd_bank <= rd_addr[15:11];
        rd_valid <= rd_addr < 38400;
    end

    assign pixel = bank_data[rd_bank];

    assign rd_data = rd_valid ?
        {pixel[8:6], pixel[8:6],
         pixel[5:3], pixel[5:3],
         pixel[2:0], pixel[2:0]} : 18'b0;

endmodule