module rot_coord_gen #(
    parameter int IMG_W = 1280,
    parameter int IMG_H = 1024,
    parameter int ACC_W = 40,
    parameter int XY_W = 12,
    parameter int COORD_DN_SHIFT = 4,
    parameter logic signed [31:0] A_Q4_16 = 32'sd65496,
    parameter logic signed [31:0] B_Q4_16 = 32'sd2287,
    parameter logic signed [ACC_W-1:0] C_Q12_16 = -40'sd1144220,
    parameter logic signed [31:0] D_Q4_16 = -32'sd2287,
    parameter logic signed [31:0] E_Q4_16 = 32'sd65496,
    parameter logic signed [ACC_W-1:0] F_Q12_16 = 40'sd1482997
) (
    input  logic                     clk,
    input  logic                     rst_n,
    input  logic                     frame_start,
    input  logic                     advance,
    output logic [XY_W-1:0]          x_idx,
    output logic [XY_W-1:0]          y_idx,
    output logic signed [ACC_W-1:0]  x_acc_q12_16,
    output logic signed [ACC_W-1:0]  y_acc_q12_16,
    output logic signed [ACC_W-1:0]  x_q12_12,
    output logic signed [ACC_W-1:0]  y_q12_12
);

    logic signed [ACC_W-1:0] x_row_base_q12_16;
    logic signed [ACC_W-1:0] y_row_base_q12_16;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_idx            <= '0;
            y_idx            <= '0;
            x_row_base_q12_16 <= C_Q12_16;
            y_row_base_q12_16 <= F_Q12_16;
            x_acc_q12_16      <= C_Q12_16;
            y_acc_q12_16      <= F_Q12_16;
        end else if (frame_start) begin
            x_idx            <= '0;
            y_idx            <= '0;
            x_row_base_q12_16 <= C_Q12_16;
            y_row_base_q12_16 <= F_Q12_16;
            x_acc_q12_16      <= C_Q12_16;
            y_acc_q12_16      <= F_Q12_16;
        end else if (advance) begin
            if (x_idx == IMG_W - 1) begin
                x_idx <= '0;
                if (y_idx == IMG_H - 1) begin
                    y_idx            <= '0;
                    x_row_base_q12_16 <= C_Q12_16;
                    y_row_base_q12_16 <= F_Q12_16;
                    x_acc_q12_16      <= C_Q12_16;
                    y_acc_q12_16      <= F_Q12_16;
                end else begin
                    y_idx <= y_idx + 1'b1;
                    x_row_base_q12_16 <= x_row_base_q12_16 + B_Q4_16;
                    y_row_base_q12_16 <= y_row_base_q12_16 + E_Q4_16;
                    x_acc_q12_16      <= x_row_base_q12_16 + B_Q4_16;
                    y_acc_q12_16      <= y_row_base_q12_16 + E_Q4_16;
                end
            end else begin
                x_idx       <= x_idx + 1'b1;
                x_acc_q12_16 <= x_acc_q12_16 + A_Q4_16;
                y_acc_q12_16 <= y_acc_q12_16 + D_Q4_16;
            end
        end
    end

    assign x_q12_12 = x_acc_q12_16 >>> COORD_DN_SHIFT;
    assign y_q12_12 = y_acc_q12_16 >>> COORD_DN_SHIFT;

endmodule
