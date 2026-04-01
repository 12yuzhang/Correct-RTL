module bilinear_core #(
    parameter int PIX_W = 16,
    parameter int WEIGHT_FRAC = 12
) (
    input  logic                     clk,
    input  logic                     rst_n,
    input  logic                     in_valid,
    input  logic [PIX_W-1:0]         q11,
    input  logic [PIX_W-1:0]         q21,
    input  logic [PIX_W-1:0]         q12,
    input  logic [PIX_W-1:0]         q22,
    input  logic [WEIGHT_FRAC-1:0]   dx,
    input  logic [WEIGHT_FRAC-1:0]   dy,
    input  logic                     pixel_valid_i,
    output logic                     out_valid,
    output logic                     pixel_valid_o,
    output logic [PIX_W-1:0]         pixel_out
);

    localparam int ONE_Q = 1 << WEIGHT_FRAC;
    localparam int PROD_W = (WEIGHT_FRAC + 1) * 2;
    localparam int TERM_W = PIX_W + PROD_W;
    localparam int ACC_W = TERM_W + 2;

    logic [WEIGHT_FRAC:0] wx0_c;
    logic [WEIGHT_FRAC:0] wy0_c;
    logic [PROD_W-1:0]    w00_c;
    logic [PROD_W-1:0]    w10_c;
    logic [PROD_W-1:0]    w01_c;
    logic [PROD_W-1:0]    w11_c;

    logic                 s1_valid;
    logic                 s1_pixel_valid;
    logic [PIX_W-1:0]     s1_q11;
    logic [PIX_W-1:0]     s1_q21;
    logic [PIX_W-1:0]     s1_q12;
    logic [PIX_W-1:0]     s1_q22;
    logic [PROD_W-1:0]    s1_w00;
    logic [PROD_W-1:0]    s1_w10;
    logic [PROD_W-1:0]    s1_w01;
    logic [PROD_W-1:0]    s1_w11;

    logic                 s2_valid;
    logic                 s2_pixel_valid;
    logic [TERM_W-1:0]    s2_t00;
    logic [TERM_W-1:0]    s2_t10;
    logic [TERM_W-1:0]    s2_t01;
    logic [TERM_W-1:0]    s2_t11;

    logic [ACC_W-1:0]     acc_c;
    logic [ACC_W-1:0]     acc_round_c;
    logic [ACC_W-1:0]     pix_full_c;

    always_comb begin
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

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1_valid       <= 1'b0;
            s1_pixel_valid <= 1'b0;
            s1_q11         <= '0;
            s1_q21         <= '0;
            s1_q12         <= '0;
            s1_q22         <= '0;
            s1_w00         <= '0;
            s1_w10         <= '0;
            s1_w01         <= '0;
            s1_w11         <= '0;

            s2_valid       <= 1'b0;
            s2_pixel_valid <= 1'b0;
            s2_t00         <= '0;
            s2_t10         <= '0;
            s2_t01         <= '0;
            s2_t11         <= '0;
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
    assign pixel_out = (s2_valid && s2_pixel_valid) ? pix_full_c[PIX_W-1:0] : '0;

endmodule
