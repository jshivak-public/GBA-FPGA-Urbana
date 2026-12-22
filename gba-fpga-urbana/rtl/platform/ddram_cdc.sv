module ddram_cdc (
    input logic gba_clk,
    input logic gba_reset,

    input logic mig_clk,
    input logic mig_reset,

    input logic [28:0] g_addr,
    input logic [7:0] g_burst,
    input logic g_rd,
    input logic g_we,
    input logic [63:0] g_din,
    input logic [7:0] g_be,

    output logic g_busy,
    output logic [63:0] g_dout,
    output logic g_ready,

    output logic [28:0] m_addr,
    output logic [7:0] m_burst,
    output logic m_rd,
    output logic m_we,
    output logic [63:0] m_din,
    output logic [7:0] m_be,

    input logic m_busy,
    input logic [63:0] m_dout,
    input logic m_ready
);

    logic [109:0] req_in, req_out;
    logic req_full, req_empty;
    logic req_push, req_pop;
    logic req_wr_busy, req_rd_busy;

    logic [63:0] rsp_in, rsp_out;
    logic rsp_full, rsp_empty;
    logic rsp_push, rsp_pop;
    logic rsp_wr_busy, rsp_rd_busy;

    logic g_active;
    logic g_read;
    logic [7:0] g_left;

    logic req_read;
    logic g_is_read;
    logic g_block, m_block;

    typedef enum logic [1:0] {
        M_IDLE,
        M_READ,
        M_WRITE
    } mig_state_t;

    mig_state_t m_state;

    logic [7:0] m_left;

    assign g_block = gba_reset ||
                     req_wr_busy || rsp_rd_busy;

    assign m_block = mig_reset ||
                     req_rd_busy || rsp_wr_busy;

    assign g_is_read = g_rd && (g_burst != 0);

    assign req_in = {
        g_is_read,
        g_addr,
        g_is_read ? g_burst : 8'd1,
        g_din,
        g_be
    };

    assign req_push = !g_block &&
                      !g_active &&
                      !req_full &&
                      (g_is_read || g_we);

    assign g_ready = !g_block &&
                     g_active &&
                     g_read &&
                     !rsp_empty;

    assign g_busy = g_block ||
                    (g_active ? !g_ready : req_full);

    assign g_dout = rsp_out;

    assign rsp_pop = !g_block &&
                     g_active &&
                     !rsp_empty;

    assign {
        req_read,
        m_addr,
        m_burst,
        m_din,
        m_be
    } = req_out;

    assign req_pop = !m_block &&
                     m_state == M_IDLE &&
                     !req_empty &&
                     !m_busy;

    assign m_rd = req_pop && req_read;
    assign m_we = req_pop && !req_read;

    assign rsp_in = m_state == M_READ ?
                    m_dout : 64'b0;

    assign rsp_push = !m_block &&
                      !rsp_full &&
                      ((m_state == M_READ && m_ready) ||
                       (m_state == M_WRITE && !m_busy));

    always_ff @(posedge gba_clk) begin

        if (gba_reset) begin
            g_active <= 1'b0;
            g_read <= 1'b0;
            g_left <= '0;
        end

        else if (req_push) begin
            g_active <= 1'b1;
            g_read <= g_is_read;
            g_left <= g_is_read ? g_burst : 8'd1;
        end

        else if (rsp_pop) begin

            if (g_left == 1) begin
                g_active <= 1'b0;
                g_left <= '0;
            end

            else begin
                g_left <= g_left - 1'b1;
            end

        end

    end

    always_ff @(posedge mig_clk) begin

        if (mig_reset) begin
            m_state <= M_IDLE;
            m_left <= '0;
        end

        else begin

            case (m_state)

                M_IDLE: begin

                    if (req_pop) begin
                        m_left <= m_burst;

                        if (req_read)
                            m_state <= M_READ;
                        else
                            m_state <= M_WRITE;
                    end

                end

                M_READ: begin

                    if (rsp_push) begin

                        if (m_left == 1) begin
                            m_left <= '0;
                            m_state <= M_IDLE;
                        end

                        else begin
                            m_left <= m_left - 1'b1;
                        end

                    end

                end

                M_WRITE: begin

                    if (rsp_push)
                        m_state <= M_IDLE;

                end

                default: m_state <= M_IDLE;

            endcase

        end

    end

    xpm_fifo_async #(
        .FIFO_MEMORY_TYPE("distributed"),
        .FIFO_WRITE_DEPTH(16),
        .WRITE_DATA_WIDTH(110),
        .READ_DATA_WIDTH(110),
        .READ_MODE("fwft"),
        .FIFO_READ_LATENCY(0),
        .CDC_SYNC_STAGES(2),
        .ECC_MODE("no_ecc"),
        .USE_ADV_FEATURES("0000")
    ) request_fifo (
        .rst(gba_reset),
        .wr_clk(gba_clk),
        .rd_clk(mig_clk),
        .din(req_in),
        .wr_en(req_push),
        .rd_en(req_pop),
        .dout(req_out),
        .full(req_full),
        .empty(req_empty),
        .wr_rst_busy(req_wr_busy),
        .rd_rst_busy(req_rd_busy),
        .sleep(1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );

    xpm_fifo_async #(
        .FIFO_MEMORY_TYPE("distributed"),
        .FIFO_WRITE_DEPTH(16),
        .WRITE_DATA_WIDTH(64),
        .READ_DATA_WIDTH(64),
        .READ_MODE("fwft"),
        .FIFO_READ_LATENCY(0),
        .CDC_SYNC_STAGES(2),
        .ECC_MODE("no_ecc"),
        .USE_ADV_FEATURES("0000")
    ) response_fifo (
        .rst(mig_reset),
        .wr_clk(mig_clk),
        .rd_clk(gba_clk),
        .din(rsp_in),
        .wr_en(rsp_push),
        .rd_en(rsp_pop),
        .dout(rsp_out),
        .full(rsp_full),
        .empty(rsp_empty),
        .wr_rst_busy(rsp_wr_busy),
        .rd_rst_busy(rsp_rd_busy),
        .sleep(1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );

endmodule