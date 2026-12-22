module gba_audio (
    input logic clk,
    input logic reset,
    input logic [15:0] sample_left,
    input logic [15:0] sample_right,
    output logic pwm_left,
    output logic pwm_right
);

    logic [16:0] acc_left, acc_right;
    logic [15:0] level_left, level_right;

    assign level_left = sample_left ^ 16'h8000;
    assign level_right = sample_right ^ 16'h8000;

    always_ff @(posedge clk) begin
        if (reset) begin
            acc_left <= 17'd0;
            acc_right <= 17'd0;
        end else begin
            acc_left <= {1'b0, acc_left[15:0]} 
                      + {1'b0, level_left};

            acc_right <= {1'b0, acc_right[15:0]} 
                       + {1'b0, level_right};
        end
    end

    assign pwm_left = acc_left[16];
    assign pwm_right = acc_right[16];

endmodule