module ddram_to_mig #(
    parameter SWAP_HALVES = 1'b1
)(
    input logic clk,
    input logic reset,

    input logic [28:0] DDRAM_ADDR,
    input logic [7:0] DDRAM_BURSTCNT,
    input logic DDRAM_RD,
    input logic DDRAM_WE,
    input logic [63:0] DDRAM_DIN,
    input logic [7:0] DDRAM_BE,

    output logic DDRAM_BUSY,
    output logic [63:0] DDRAM_DOUT,
    output logic DDRAM_DOUT_READY,

    output logic [26:0] app_addr,
    output logic [2:0] app_cmd,
    output logic app_en,
    input logic app_rdy,

    output logic [63:0] app_wdf_data,
    output logic [7:0] app_wdf_mask,
    output logic app_wdf_wren,
    output logic app_wdf_end,
    input logic app_wdf_rdy,

    input logic [63:0] app_rd_data,
    input logic app_rd_data_valid,
    input logic app_rd_data_end
);

    typedef enum logic [2:0] {
        IDLE,
        READ_CMD,
        READ_DATA,
        READ_RETURN,
        WRITE_DATA_0,
        WRITE_DATA_1,
        WRITE_CMD
    } state_t;

    state_t state;

    logic [24:0] word_addr;
    logic [7:0] remaining;

    logic [63:0] beat0;
    logic [63:0] beat1;

    logic [63:0] write_data;
    logic [7:0] write_be;

    logic first_half;

    assign first_half = (word_addr[0] == SWAP_HALVES);

    assign DDRAM_BUSY = reset ||
        (state != IDLE && state != READ_RETURN);

    assign DDRAM_DOUT_READY =
        !reset && state == READ_RETURN;

    assign DDRAM_DOUT = first_half ? beat0 : beat1;

    assign app_addr = {word_addr[24:1], 3'b000};

    always_comb begin

        app_cmd = 3'b000;
        app_en = 1'b0;
        app_wdf_data = 64'b0;
        app_wdf_mask = 8'hFF;
        app_wdf_wren = 1'b0;
        app_wdf_end = 1'b0;

        if (!reset) begin

            case (state)

                READ_CMD: begin
                    app_cmd = 3'b001;
                    app_en = 1'b1;
                end

                WRITE_DATA_0: begin
                    app_wdf_wren = 1'b1;

                    if (first_half) begin
                        app_wdf_data = write_data;
                        app_wdf_mask = ~write_be;
                    end
                end

                WRITE_DATA_1: begin
                    app_wdf_wren = 1'b1;
                    app_wdf_end = 1'b1;

                    if (!first_half) begin
                        app_wdf_data = write_data;
                        app_wdf_mask = ~write_be;
                    end
                end

                WRITE_CMD: begin
                    app_cmd = 3'b000;
                    app_en = 1'b1;
                end

                default: begin
                end

            endcase

        end

    end

    always_ff @(posedge clk) begin

        if (reset) begin
            state <= IDLE;
            word_addr <= '0;
            remaining <= '0;
            beat0 <= '0;
            beat1 <= '0;
            write_data <= '0;
            write_be <= '0;
        end

        else begin

            case (state)

                IDLE: begin

                    if (DDRAM_RD && DDRAM_BURSTCNT != 0) begin
                        word_addr <= DDRAM_ADDR[24:0];
                        remaining <= DDRAM_BURSTCNT;
                        state <= READ_CMD;
                    end

                    else if (DDRAM_WE) begin
                        word_addr<= DDRAM_ADDR[24:0];
                        write_data <= DDRAM_DIN;
                        write_be <= DDRAM_BE;
                        state <= WRITE_DATA_0;
                    end

                end

                READ_CMD: begin
                    if (app_rdy)
                        state <= READ_DATA;
                end

                READ_DATA: begin
                    if (app_rd_data_valid) begin
                        if (app_rd_data_end) begin
                            beat1 <= app_rd_data;
                            state <= READ_RETURN;
                        end

                        else begin
                            beat0 <= app_rd_data;
                        end

                    end
                end

                READ_RETURN: begin

                    if (remaining == 1) begin
                        remaining <= '0;
                        state <= IDLE;
                    end

                    else begin
                        remaining <= remaining - 1;
                        word_addr <= word_addr + 1;

                        if (word_addr[0])
                            state <= READ_CMD;
                    end

                end

                WRITE_DATA_0: begin
                    if (app_wdf_rdy)
                        state <= WRITE_DATA_1;
                end

                WRITE_DATA_1: begin
                    if (app_wdf_rdy)
                        state <= WRITE_CMD;
                end

                WRITE_CMD: begin
                    if (app_rdy)
                        state <= IDLE;
                end

                default: state <= IDLE;

            endcase

        end

    end

endmodule