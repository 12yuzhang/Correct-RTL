module fixed_recip_or_div #(
    parameter IN_W = 48,
    parameter OUT_W = 48,
    parameter OUT_FRAC = 12,
    parameter SCALED_W = 80
) (
    input  signed [IN_W-1:0]     num0_i,
    input  signed [IN_W-1:0]     num1_i,
    input  signed [IN_W-1:0]     den_i,
    output reg signed [OUT_W-1:0] quot0_o,
    output reg signed [OUT_W-1:0] quot1_o,
    output reg                   den_zero_o
);

    function [SCALED_W-1:0] abs_extend;
        input signed [IN_W-1:0] value_i;
        begin
            if (value_i < 0) begin
                abs_extend = -value_i;
            end else begin
                abs_extend = value_i;
            end
        end
    endfunction

    function signed [OUT_W-1:0] div_round_nearest;
        input signed [IN_W-1:0] num_i;
        input signed [IN_W-1:0] den_i;

        reg [SCALED_W-1:0] num_abs_ext;
        reg [SCALED_W-1:0] den_abs_ext;
        reg [SCALED_W-1:0] scaled_num_ext;
        reg [SCALED_W-1:0] round_bias_ext;
        reg [SCALED_W-1:0] quot_abs_ext;
        reg                 neg_result;
        begin
            if (den_i == 0) begin
                div_round_nearest = {OUT_W{1'b0}};
            end else begin
                num_abs_ext = abs_extend(num_i);
                den_abs_ext = abs_extend(den_i);
                scaled_num_ext = num_abs_ext << OUT_FRAC;
                round_bias_ext = den_abs_ext >> 1;
                quot_abs_ext = (scaled_num_ext + round_bias_ext) / den_abs_ext;
                neg_result = ((num_i < 0) && (den_i >= 0)) || ((num_i >= 0) && (den_i < 0));

                if (neg_result) begin
                    div_round_nearest = -$signed(quot_abs_ext[OUT_W-1:0]);
                end else begin
                    div_round_nearest = $signed(quot_abs_ext[OUT_W-1:0]);
                end
            end
        end
    endfunction

    always @* begin
        den_zero_o = (den_i == 0);
        quot0_o = div_round_nearest(num0_i, den_i);
        quot1_o = div_round_nearest(num1_i, den_i);
    end

endmodule
