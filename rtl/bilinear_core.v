module bilinear_core #(
    parameter PIX_W = 16,
    parameter WEIGHT_FRAC = 12
) (
    input                    clk,
    input                    rst_n,
    input                    in_valid,
    input  [PIX_W-1:0]       q11,
    input  [PIX_W-1:0]       q21,
    input  [PIX_W-1:0]       q12,
    input  [PIX_W-1:0]       q22,
    input  [WEIGHT_FRAC-1:0] dx,
    input  [WEIGHT_FRAC-1:0] dy,
    input                    pixel_valid_i,
    output                   out_valid,
    output                   pixel_valid_o,
    output [PIX_W-1:0]       pixel_out
);

    localparam ONE_Q = 1 << WEIGHT_FRAC;
    localparam PROD_W = (WEIGHT_FRAC + 1) * 2;
    localparam TERM_W = PIX_W + PROD_W;
    localparam ACC_W = TERM_W + 2;

    reg [WEIGHT_FRAC:0] wx0_c;
    reg [WEIGHT_FRAC:0] wy0_c;
    reg [PROD_W-1:0]    w00_c;
    reg [PROD_W-1:0]    w10_c;
    reg [PROD_W-1:0]    w01_c;
    reg [PROD_W-1:0]    w11_c;

    reg                 s1_valid;
    reg                 s1_pixel_valid;
    reg [PIX_W-1:0]     s1_q11;
    reg [PIX_W-1:0]     s1_q21;
    reg [PIX_W-1:0]     s1_q12;
    reg [PIX_W-1:0]     s1_q22;
    reg [PROD_W-1:0]    s1_w00;
    reg [PROD_W-1:0]    s1_w10;
    reg [PROD_W-1:0]    s1_w01;
    reg [PROD_W-1:0]    s1_w11;

    reg                 s2_valid;
    reg                 s2_pixel_valid;
    reg [TERM_W-1:0]    s2_t00;
    reg [TERM_W-1:0]    s2_t10;
    reg [TERM_W-1:0]    s2_t01;
    reg [TERM_W-1:0]    s2_t11;

    reg [ACC_W-1:0]     acc_c;
    reg [ACC_W-1:0]     acc_round_c;
    reg [ACC_W-1:0]     pix_full_c;

    always @* begin
        wx0_c = ONE_Q - dx;
        wy0_c = ONE_Q - dy;

        w00_c = wx0_c * wy0_c;
        w10_c = dx * wy0_c;
        w01_c = wx0_c * dy;
        w11_c = dx * dy;

        acc_c = s2_t00 + s2_t10 + s2_t01 + s2_t11;
        acc_round_c = acc_c + (1 << (2 * WEIGHT_FRAC - 1));
        pix_full_c = acc_round_c >> (2 * WEIGHT_FRAC);
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1_valid       <= 1'b0;
            s1_pixel_valid <= 1'b0;
            s1_q11         <= {PIX_W{1'b0}};
            s1_q21         <= {PIX_W{1'b0}};
            s1_q12         <= {PIX_W{1'b0}};
            s1_q22         <= {PIX_W{1'b0}};
            s1_w00         <= {PROD_W{1'b0}};
            s1_w10         <= {PROD_W{1'b0}};
            s1_w01         <= {PROD_W{1'b0}};
            s1_w11         <= {PROD_W{1'b0}};

            s2_valid       <= 1'b0;
            s2_pixel_valid <= 1'b0;
            s2_t00         <= {TERM_W{1'b0}};
            s2_t10         <= {TERM_W{1'b0}};
            s2_t01         <= {TERM_W{1'b0}};
            s2_t11         <= {TERM_W{1'b0}};

        end else begin
            s1_valid <= in_valid;
            if (in_valid) begin
                s1_pixel_valid <= pixel_valid_i;
                s1_q11         <= q11;
                s1_q21         <= q21;
                s1_q12         <= q12;
                s1_q22         <= q22;
                s1_w00         <= w00_c;
                s1_w10         <= w10_c;
                s1_w01         <= w01_c;
                s1_w11         <= w11_c;
            end

            s2_valid <= s1_valid;
            if (s1_valid) begin
                s2_pixel_valid <= s1_pixel_valid;
                s2_t00         <= s1_q11 * s1_w00;
                s2_t10         <= s1_q21 * s1_w10;
                s2_t01         <= s1_q12 * s1_w01;
                s2_t11         <= s1_q22 * s1_w11;
            end
        end
    end

    assign out_valid = s2_valid;
    assign pixel_valid_o = s2_valid && s2_pixel_valid;
    assign pixel_out = (s2_valid && s2_pixel_valid) ? pix_full_c[PIX_W-1:0] : {PIX_W{1'b0}};

endmodule
