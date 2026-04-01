module yaw_homo_coord_gen #(
    parameter IMG_W = 1280,
    parameter IMG_H = 1024,
    parameter XY_W = 12,
    parameter COEFF_W = 32,
    parameter ACC_W = 48,
    parameter HOMO_FRAC = 18,
    parameter COORD_FRAC = 12
) (
    input                         clk,
    input                         rst_n,
    input                         frame_start,
    input                         advance,
    input  signed [COEFF_W-1:0]   h11_i,
    input  signed [COEFF_W-1:0]   h12_i,
    input  signed [COEFF_W-1:0]   h13_i,
    input  signed [COEFF_W-1:0]   h21_i,
    input  signed [COEFF_W-1:0]   h22_i,
    input  signed [COEFF_W-1:0]   h23_i,
    input  signed [COEFF_W-1:0]   h31_i,
    input  signed [COEFF_W-1:0]   h32_i,
    input  signed [COEFF_W-1:0]   h33_i,
    output reg [XY_W-1:0]         x_idx,
    output reg [XY_W-1:0]         y_idx,
    output reg signed [ACC_W-1:0] u_acc_qcoef,
    output reg signed [ACC_W-1:0] v_acc_qcoef,
    output reg signed [ACC_W-1:0] w_acc_qcoef,
    output signed [ACC_W-1:0]     x_q12_12,
    output signed [ACC_W-1:0]     y_q12_12,
    output                        div_zero,
    output                        w_positive
);

    reg signed [ACC_W-1:0] u_row_base_qcoef;
    reg signed [ACC_W-1:0] v_row_base_qcoef;
    reg signed [ACC_W-1:0] w_row_base_qcoef;

    wire signed [ACC_W-1:0] h11_ext;
    wire signed [ACC_W-1:0] h12_ext;
    wire signed [ACC_W-1:0] h13_ext;
    wire signed [ACC_W-1:0] h21_ext;
    wire signed [ACC_W-1:0] h22_ext;
    wire signed [ACC_W-1:0] h23_ext;
    wire signed [ACC_W-1:0] h31_ext;
    wire signed [ACC_W-1:0] h32_ext;
    wire signed [ACC_W-1:0] h33_ext;

    assign h11_ext = {{(ACC_W-COEFF_W){h11_i[COEFF_W-1]}}, h11_i};
    assign h12_ext = {{(ACC_W-COEFF_W){h12_i[COEFF_W-1]}}, h12_i};
    assign h13_ext = {{(ACC_W-COEFF_W){h13_i[COEFF_W-1]}}, h13_i};
    assign h21_ext = {{(ACC_W-COEFF_W){h21_i[COEFF_W-1]}}, h21_i};
    assign h22_ext = {{(ACC_W-COEFF_W){h22_i[COEFF_W-1]}}, h22_i};
    assign h23_ext = {{(ACC_W-COEFF_W){h23_i[COEFF_W-1]}}, h23_i};
    assign h31_ext = {{(ACC_W-COEFF_W){h31_i[COEFF_W-1]}}, h31_i};
    assign h32_ext = {{(ACC_W-COEFF_W){h32_i[COEFF_W-1]}}, h32_i};
    assign h33_ext = {{(ACC_W-COEFF_W){h33_i[COEFF_W-1]}}, h33_i};

    fixed_recip_or_div #(
        .IN_W(ACC_W),
        .OUT_W(ACC_W),
        .OUT_FRAC(COORD_FRAC),
        .SCALED_W(ACC_W + COORD_FRAC + 20)
    ) u_fixed_div (
        .num0_i(u_acc_qcoef),
        .num1_i(v_acc_qcoef),
        .den_i(w_acc_qcoef),
        .quot0_o(x_q12_12),
        .quot1_o(y_q12_12),
        .den_zero_o(div_zero)
    );

    assign w_positive = (w_acc_qcoef > 0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_idx <= {XY_W{1'b0}};
            y_idx <= {XY_W{1'b0}};
            u_row_base_qcoef <= h13_ext;
            v_row_base_qcoef <= h23_ext;
            w_row_base_qcoef <= h33_ext;
            u_acc_qcoef <= h13_ext;
            v_acc_qcoef <= h23_ext;
            w_acc_qcoef <= h33_ext;
        end else if (frame_start) begin
            x_idx <= {XY_W{1'b0}};
            y_idx <= {XY_W{1'b0}};
            u_row_base_qcoef <= h13_ext;
            v_row_base_qcoef <= h23_ext;
            w_row_base_qcoef <= h33_ext;
            u_acc_qcoef <= h13_ext;
            v_acc_qcoef <= h23_ext;
            w_acc_qcoef <= h33_ext;
        end else if (advance) begin
            if (x_idx == (IMG_W - 1)) begin
                x_idx <= {XY_W{1'b0}};
                if (y_idx == (IMG_H - 1)) begin
                    y_idx <= {XY_W{1'b0}};
                    u_row_base_qcoef <= h13_ext;
                    v_row_base_qcoef <= h23_ext;
                    w_row_base_qcoef <= h33_ext;
                    u_acc_qcoef <= h13_ext;
                    v_acc_qcoef <= h23_ext;
                    w_acc_qcoef <= h33_ext;
                end else begin
                    y_idx <= y_idx + 1'b1;
                    u_row_base_qcoef <= u_row_base_qcoef + h12_ext;
                    v_row_base_qcoef <= v_row_base_qcoef + h22_ext;
                    w_row_base_qcoef <= w_row_base_qcoef + h32_ext;
                    u_acc_qcoef <= u_row_base_qcoef + h12_ext;
                    v_acc_qcoef <= v_row_base_qcoef + h22_ext;
                    w_acc_qcoef <= w_row_base_qcoef + h32_ext;
                end
            end else begin
                x_idx <= x_idx + 1'b1;
                u_acc_qcoef <= u_acc_qcoef + h11_ext;
                v_acc_qcoef <= v_acc_qcoef + h21_ext;
                w_acc_qcoef <= w_acc_qcoef + h31_ext;
            end
        end
    end

endmodule
