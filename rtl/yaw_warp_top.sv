module yaw_warp_top #(
    parameter IMG_W = 1280,
    parameter IMG_H = 1024,
    parameter PIX_W = 16,
    parameter LINEBUF_LINES = 64,
    parameter COORD_FRAC = 12,
    parameter WEIGHT_FRAC = 12,
    parameter HOMO_FRAC = 24,
    parameter COEFF_W = 32,
    parameter ACC_W = 48,
    parameter XY_W = 12,
    parameter PREFETCH_LINES = 23,
    parameter signed [COEFF_W-1:0] LEFT_H11_QCOEF  = 32'sd16454964,
    parameter signed [COEFF_W-1:0] LEFT_H12_QCOEF  = 32'sd0,
    parameter signed [COEFF_W-1:0] LEFT_H13_QCOEF  = 32'sd902163783,
    parameter signed [COEFF_W-1:0] LEFT_H21_QCOEF  = -32'sd249576,
    parameter signed [COEFF_W-1:0] LEFT_H22_QCOEF  = 32'sd16777216,
    parameter signed [COEFF_W-1:0] LEFT_H23_QCOEF  = 32'sd154376438,
    parameter signed [COEFF_W-1:0] LEFT_H31_QCOEF  = -32'sd488,
    parameter signed [COEFF_W-1:0] LEFT_H32_QCOEF  = 32'sd0,
    parameter signed [COEFF_W-1:0] LEFT_H33_QCOEF  = 32'sd17079027,
    parameter signed [COEFF_W-1:0] RIGHT_H11_QCOEF = 32'sd17079027,
    parameter signed [COEFF_W-1:0] RIGHT_H12_QCOEF = 32'sd0,
    parameter signed [COEFF_W-1:0] RIGHT_H13_QCOEF = -32'sd902163783,
    parameter signed [COEFF_W-1:0] RIGHT_H21_QCOEF = 32'sd249576,
    parameter signed [COEFF_W-1:0] RIGHT_H22_QCOEF = 32'sd16777216,
    parameter signed [COEFF_W-1:0] RIGHT_H23_QCOEF = -32'sd164831730,
    parameter signed [COEFF_W-1:0] RIGHT_H31_QCOEF = 32'sd488,
    parameter signed [COEFF_W-1:0] RIGHT_H32_QCOEF = 32'sd0,
    parameter signed [COEFF_W-1:0] RIGHT_H33_QCOEF = 32'sd16454964
) (
    input                           clk,
    input                           rst_n,
    input                           in_valid,
    input                           in_sof,
    input                           in_eol,
    input      [PIX_W-1:0]          in_pixel,
    input                           cfg_load,
    input      signed [COEFF_W-1:0] cfg_left_h11,
    input      signed [COEFF_W-1:0] cfg_left_h12,
    input      signed [COEFF_W-1:0] cfg_left_h13,
    input      signed [COEFF_W-1:0] cfg_left_h21,
    input      signed [COEFF_W-1:0] cfg_left_h22,
    input      signed [COEFF_W-1:0] cfg_left_h23,
    input      signed [COEFF_W-1:0] cfg_left_h31,
    input      signed [COEFF_W-1:0] cfg_left_h32,
    input      signed [COEFF_W-1:0] cfg_left_h33,
    input      signed [COEFF_W-1:0] cfg_right_h11,
    input      signed [COEFF_W-1:0] cfg_right_h12,
    input      signed [COEFF_W-1:0] cfg_right_h13,
    input      signed [COEFF_W-1:0] cfg_right_h21,
    input      signed [COEFF_W-1:0] cfg_right_h22,
    input      signed [COEFF_W-1:0] cfg_right_h23,
    input      signed [COEFF_W-1:0] cfg_right_h31,
    input      signed [COEFF_W-1:0] cfg_right_h32,
    input      signed [COEFF_W-1:0] cfg_right_h33,
    output                          in_ready,
    output reg                      out_valid,
    output reg                      out_sof,
    output reg                      out_eol,
    output reg                      out_eof,
    output reg [XY_W-1:0]           out_x,
    output reg [XY_W-1:0]           out_y,
    output reg [PIX_W-1:0]          out_pixel_left,
    output reg [PIX_W-1:0]          out_pixel_right,
    output reg                      out_pixel_valid_left,
    output reg                      out_pixel_valid_right,
    output reg                      in_sof_error,
    output reg                      in_eol_error,
    output                          busy,
    output reg [31:0]               frame_in_count,
    output reg [31:0]               frame_out_count
);

    localparam IMG_PIX = IMG_W * IMG_H;
    localparam FULL_ADDR_W = $clog2(IMG_PIX);
    localparam LINE_MOD_W = $clog2(LINEBUF_LINES);
    localparam LB_ADDR_W = $clog2(IMG_W * LINEBUF_LINES);

    reg                    write_active;
    reg                    wr_bank;
    wire                   wr_bank_sel;
    reg                    free_bank;
    reg                    free_bank_valid;
    reg [1:0]              bank_ready_latched;
    reg [1:0]              bank_proc_started;
    reg [1:0]              bank_write_done;
    reg [XY_W-1:0]         wr_x;
    reg [XY_W-1:0]         wr_y;
    reg [LINE_MOD_W-1:0]   wr_line_mod;
    wire [FULL_ADDR_W-1:0] wr_addr;
    wire [1:0]             bank_ready;

    reg [XY_W:0]           bank_lines_complete0;
    reg [XY_W:0]           bank_lines_complete1;
    reg [31:0]             bank_frame_id0;
    reg [31:0]             bank_frame_id1;

    function [FULL_ADDR_W-1:0] calc_full_addr;
        input [XY_W-1:0] x_i;
        input [XY_W-1:0] y_i;
        reg [31:0] tmp;
        begin
            tmp = (y_i * IMG_W) + x_i;
            calc_full_addr = tmp[FULL_ADDR_W-1:0];
        end
    endfunction

    function choose_oldest_bank;
        input [1:0] bank_mask;
        begin
            if (bank_mask == 2'b01) begin
                choose_oldest_bank = 1'b0;
            end else if (bank_mask == 2'b10) begin
                choose_oldest_bank = 1'b1;
            end else if (bank_mask == 2'b11) begin
                choose_oldest_bank = (bank_frame_id0 <= bank_frame_id1) ? 1'b0 : 1'b1;
            end else begin
                choose_oldest_bank = 1'b0;
            end
        end
    endfunction

    wire                   in_fire;
    wire                   wr_frame_done;

    reg                    proc_active;
    reg                    proc_warmup;
    reg                    proc_bank;
    reg [FULL_ADDR_W-1:0]  proc_count;
    reg                    coord_start;
    wire                   coord_advance;
    wire                   proc_issue;
    wire                   proc_row_ready;
    reg                    start_proc;
    reg                    start_proc_bank;
    reg [1:0]              bank_start_mask;
    reg                    write_bank_cur;

    reg signed [COEFF_W-1:0] left_h11_reg;
    reg signed [COEFF_W-1:0] left_h12_reg;
    reg signed [COEFF_W-1:0] left_h13_reg;
    reg signed [COEFF_W-1:0] left_h21_reg;
    reg signed [COEFF_W-1:0] left_h22_reg;
    reg signed [COEFF_W-1:0] left_h23_reg;
    reg signed [COEFF_W-1:0] left_h31_reg;
    reg signed [COEFF_W-1:0] left_h32_reg;
    reg signed [COEFF_W-1:0] left_h33_reg;
    reg signed [COEFF_W-1:0] right_h11_reg;
    reg signed [COEFF_W-1:0] right_h12_reg;
    reg signed [COEFF_W-1:0] right_h13_reg;
    reg signed [COEFF_W-1:0] right_h21_reg;
    reg signed [COEFF_W-1:0] right_h22_reg;
    reg signed [COEFF_W-1:0] right_h23_reg;
    reg signed [COEFF_W-1:0] right_h31_reg;
    reg signed [COEFF_W-1:0] right_h32_reg;
    reg signed [COEFF_W-1:0] right_h33_reg;

    wire [XY_W-1:0]         coord_x_left;
    wire [XY_W-1:0]         coord_y_left;
    wire signed [ACC_W-1:0] u_l_qcoef;
    wire signed [ACC_W-1:0] v_l_qcoef;
    wire signed [ACC_W-1:0] w_l_qcoef;
    wire signed [ACC_W-1:0] x_l_q12_12;
    wire signed [ACC_W-1:0] y_l_q12_12;
    wire                    div0_l;
    wire                    w_positive_l;

    wire [XY_W-1:0]         coord_x_right;
    wire [XY_W-1:0]         coord_y_right;
    wire signed [ACC_W-1:0] u_r_qcoef;
    wire signed [ACC_W-1:0] v_r_qcoef;
    wire signed [ACC_W-1:0] w_r_qcoef;
    wire signed [ACC_W-1:0] x_r_q12_12;
    wire signed [ACC_W-1:0] y_r_q12_12;
    wire                    div0_r;
    wire                    w_positive_r;

    wire                    border_valid_l;
    wire                    valid_l;
    wire [XY_W-1:0]         x1_l;
    wire [XY_W-1:0]         y1_l;
    wire [XY_W-1:0]         x2_l;
    wire [XY_W-1:0]         y2_l;
    wire [COORD_FRAC-1:0]   dx_l;
    wire [COORD_FRAC-1:0]   dy_l;

    wire                    border_valid_r;
    wire                    valid_r;
    wire [XY_W-1:0]         x1_r;
    wire [XY_W-1:0]         y1_r;
    wire [XY_W-1:0]         x2_r;
    wire [XY_W-1:0]         y2_r;
    wire [COORD_FRAC-1:0]   dx_r;
    wire [COORD_FRAC-1:0]   dy_r;

    wire [LB_ADDR_W-1:0]    addr_l00;
    wire [LB_ADDR_W-1:0]    addr_l10;
    wire [LB_ADDR_W-1:0]    addr_l01;
    wire [LB_ADDR_W-1:0]    addr_l11;
    wire [LB_ADDR_W-1:0]    addr_r00;
    wire [LB_ADDR_W-1:0]    addr_r10;
    wire [LB_ADDR_W-1:0]    addr_r01;
    wire [LB_ADDR_W-1:0]    addr_r11;

    wire [PIX_W-1:0]        pix_l00;
    wire [PIX_W-1:0]        pix_l10;
    wire [PIX_W-1:0]        pix_l01;
    wire [PIX_W-1:0]        pix_l11;
    wire [PIX_W-1:0]        pix_r00;
    wire [PIX_W-1:0]        pix_r10;
    wire [PIX_W-1:0]        pix_r01;
    wire [PIX_W-1:0]        pix_r11;

    reg                     s1_valid;
    reg                     s1_sof;
    reg                     s1_eol;
    reg                     s1_eof;
    reg                     s1_bank;
    reg [XY_W-1:0]          s1_x;
    reg [XY_W-1:0]          s1_y;
    reg                     s1_valid_l;
    reg                     s1_valid_r;
    reg [COORD_FRAC-1:0]    s1_dx_l;
    reg [COORD_FRAC-1:0]    s1_dy_l;
    reg [COORD_FRAC-1:0]    s1_dx_r;
    reg [COORD_FRAC-1:0]    s1_dy_r;

    reg                     s2_valid;
    reg                     s2_sof;
    reg                     s2_eol;
    reg                     s2_eof;
    reg                     s2_bank;
    reg [XY_W-1:0]          s2_x;
    reg [XY_W-1:0]          s2_y;

    reg                     s3_valid;
    reg                     s3_sof;
    reg                     s3_eol;
    reg                     s3_eof;
    reg                     s3_bank;
    reg [XY_W-1:0]          s3_x;
    reg [XY_W-1:0]          s3_y;

    wire                    bilinear_valid_l;
    wire                    bilinear_valid_r;
    wire                    bilinear_mask_l;
    wire                    bilinear_mask_r;
    wire [PIX_W-1:0]        pixel_l_calc;
    wire [PIX_W-1:0]        pixel_r_calc;

    assign wr_addr = calc_full_addr(wr_x, wr_y);
    assign in_fire = in_valid && in_ready;
    assign wr_frame_done = in_fire && write_active && (wr_addr == IMG_PIX - 1);
    assign bank_ready = {
        bank_ready_latched[1] || bank_write_done[1] || bank_proc_started[1] || (write_active && (wr_bank == 1'b1)),
        bank_ready_latched[0] || bank_write_done[0] || bank_proc_started[0] || (write_active && (wr_bank == 1'b0))
    };
    assign busy = write_active || proc_active || s1_valid || s2_valid || s3_valid ||
                  (bank_lines_complete0 != 0) || (bank_lines_complete1 != 0) ||
                  bank_write_done[0] || bank_write_done[1] ||
                  (bank_ready_latched != 2'b00) || (bank_proc_started != 2'b00);
    assign wr_bank_sel = write_active ? wr_bank : free_bank;
    assign in_ready = write_active || free_bank_valid;
    assign proc_row_ready = proc_bank ?
                            (bank_write_done[1] || (bank_lines_complete1 > (coord_y_left + PREFETCH_LINES))) :
                            (bank_write_done[0] || (bank_lines_complete0 > (coord_y_left + PREFETCH_LINES)));
    assign proc_issue = proc_active && !proc_warmup && proc_row_ready;
    assign coord_advance = proc_issue;
    assign valid_l = border_valid_l && w_positive_l && !div0_l;
    assign valid_r = border_valid_r && w_positive_r && !div0_r;

    always @* begin
        if ((bank_lines_complete0 == 0) && !bank_write_done[0] &&
            !bank_ready_latched[0] && !bank_proc_started[0] &&
            !(write_active && (wr_bank == 1'b0))) begin
            free_bank_valid = 1'b1;
            free_bank = 1'b0;
        end else if ((bank_lines_complete1 == 0) && !bank_write_done[1] &&
                     !bank_ready_latched[1] && !bank_proc_started[1] &&
                     !(write_active && (wr_bank == 1'b1))) begin
            free_bank_valid = 1'b1;
            free_bank = 1'b1;
        end else begin
            free_bank_valid = 1'b0;
            free_bank = 1'b0;
        end
    end

    always @* begin
        bank_start_mask = bank_ready_latched;
        start_proc = !proc_active && (bank_start_mask != 2'b00);
        start_proc_bank = choose_oldest_bank(bank_start_mask);
    end

    yaw_homo_coord_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .XY_W(XY_W),
        .COEFF_W(COEFF_W),
        .ACC_W(ACC_W),
        .HOMO_FRAC(HOMO_FRAC),
        .COORD_FRAC(COORD_FRAC)
    ) u_coord_left (
        .clk(clk),
        .rst_n(rst_n),
        .frame_start(coord_start),
        .advance(coord_advance),
        .h11_i(left_h11_reg),
        .h12_i(left_h12_reg),
        .h13_i(left_h13_reg),
        .h21_i(left_h21_reg),
        .h22_i(left_h22_reg),
        .h23_i(left_h23_reg),
        .h31_i(left_h31_reg),
        .h32_i(left_h32_reg),
        .h33_i(left_h33_reg),
        .x_idx(coord_x_left),
        .y_idx(coord_y_left),
        .u_acc_qcoef(u_l_qcoef),
        .v_acc_qcoef(v_l_qcoef),
        .w_acc_qcoef(w_l_qcoef),
        .x_q12_12(x_l_q12_12),
        .y_q12_12(y_l_q12_12),
        .div_zero(div0_l),
        .w_positive(w_positive_l)
    );

    yaw_homo_coord_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .XY_W(XY_W),
        .COEFF_W(COEFF_W),
        .ACC_W(ACC_W),
        .HOMO_FRAC(HOMO_FRAC),
        .COORD_FRAC(COORD_FRAC)
    ) u_coord_right (
        .clk(clk),
        .rst_n(rst_n),
        .frame_start(coord_start),
        .advance(coord_advance),
        .h11_i(right_h11_reg),
        .h12_i(right_h12_reg),
        .h13_i(right_h13_reg),
        .h21_i(right_h21_reg),
        .h22_i(right_h22_reg),
        .h23_i(right_h23_reg),
        .h31_i(right_h31_reg),
        .h32_i(right_h32_reg),
        .h33_i(right_h33_reg),
        .x_idx(coord_x_right),
        .y_idx(coord_y_right),
        .u_acc_qcoef(u_r_qcoef),
        .v_acc_qcoef(v_r_qcoef),
        .w_acc_qcoef(w_r_qcoef),
        .x_q12_12(x_r_q12_12),
        .y_q12_12(y_r_q12_12),
        .div_zero(div0_r),
        .w_positive(w_positive_r)
    );

    border_mask_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .COORD_W(ACC_W),
        .COORD_FRAC(COORD_FRAC),
        .XY_W(XY_W)
    ) u_border_left (
        .x_q12_12(x_l_q12_12),
        .y_q12_12(y_l_q12_12),
        .pixel_valid(border_valid_l),
        .x1(x1_l),
        .y1(y1_l),
        .x2(x2_l),
        .y2(y2_l),
        .dx(dx_l),
        .dy(dy_l)
    );

    border_mask_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .COORD_W(ACC_W),
        .COORD_FRAC(COORD_FRAC),
        .XY_W(XY_W)
    ) u_border_right (
        .x_q12_12(x_r_q12_12),
        .y_q12_12(y_r_q12_12),
        .pixel_valid(border_valid_r),
        .x1(x1_r),
        .y1(y1_r),
        .x2(x2_r),
        .y2(y2_r),
        .dx(dx_r),
        .dy(dy_r)
    );

    sample_fetch #(
        .IMG_W(IMG_W),
        .XY_W(XY_W),
        .ADDR_W(LB_ADDR_W),
        .SLOT_W(LINE_MOD_W)
    ) u_sample_fetch (
        .x1_p(x1_l),
        .y1_p(y1_l),
        .x2_p(x2_l),
        .y2_p(y2_l),
        .x1_n(x1_r),
        .y1_n(y1_r),
        .x2_n(x2_r),
        .y2_n(y2_r),
        .addr_p00(addr_l00),
        .addr_p10(addr_l10),
        .addr_p01(addr_l01),
        .addr_p11(addr_l11),
        .addr_n00(addr_r00),
        .addr_n10(addr_r10),
        .addr_n01(addr_r01),
        .addr_n11(addr_r11)
    );

    line_buffer_mgr #(
        .IMG_W(IMG_W),
        .PIX_W(PIX_W),
        .XY_W(XY_W),
        .LINE_MOD_W(LINE_MOD_W),
        .ADDR_W(LB_ADDR_W),
        .LINEBUF_LINES(LINEBUF_LINES)
    ) u_linebuf (
        .clk(clk),
        .wr_en(in_fire),
        .wr_bank(wr_bank_sel),
        .wr_x(wr_x),
        .wr_line_mod(wr_line_mod),
        .wr_data(in_pixel),
        .rd_en(proc_issue),
        .rd_bank(proc_bank),
        .rd_addr_p00(addr_l00),
        .rd_addr_p10(addr_l10),
        .rd_addr_p01(addr_l01),
        .rd_addr_p11(addr_l11),
        .rd_addr_n00(addr_r00),
        .rd_addr_n10(addr_r10),
        .rd_addr_n01(addr_r01),
        .rd_addr_n11(addr_r11),
        .rd_data_p00(pix_l00),
        .rd_data_p10(pix_l10),
        .rd_data_p01(pix_l01),
        .rd_data_p11(pix_l11),
        .rd_data_n00(pix_r00),
        .rd_data_n10(pix_r10),
        .rd_data_n01(pix_r01),
        .rd_data_n11(pix_r11)
    );

    bilinear_core #(
        .PIX_W(PIX_W),
        .WEIGHT_FRAC(WEIGHT_FRAC)
    ) u_bilinear_left (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(s1_valid),
        .q11(pix_l00),
        .q21(pix_l10),
        .q12(pix_l01),
        .q22(pix_l11),
        .dx(s1_dx_l),
        .dy(s1_dy_l),
        .pixel_valid_i(s1_valid_l),
        .out_valid(bilinear_valid_l),
        .pixel_valid_o(bilinear_mask_l),
        .pixel_out(pixel_l_calc)
    );

    bilinear_core #(
        .PIX_W(PIX_W),
        .WEIGHT_FRAC(WEIGHT_FRAC)
    ) u_bilinear_right (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(s1_valid),
        .q11(pix_r00),
        .q21(pix_r10),
        .q12(pix_r01),
        .q22(pix_r11),
        .dx(s1_dx_r),
        .dy(s1_dy_r),
        .pixel_valid_i(s1_valid_r),
        .out_valid(bilinear_valid_r),
        .pixel_valid_o(bilinear_mask_r),
        .pixel_out(pixel_r_calc)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            left_h11_reg <= LEFT_H11_QCOEF;
            left_h12_reg <= LEFT_H12_QCOEF;
            left_h13_reg <= LEFT_H13_QCOEF;
            left_h21_reg <= LEFT_H21_QCOEF;
            left_h22_reg <= LEFT_H22_QCOEF;
            left_h23_reg <= LEFT_H23_QCOEF;
            left_h31_reg <= LEFT_H31_QCOEF;
            left_h32_reg <= LEFT_H32_QCOEF;
            left_h33_reg <= LEFT_H33_QCOEF;
            right_h11_reg <= RIGHT_H11_QCOEF;
            right_h12_reg <= RIGHT_H12_QCOEF;
            right_h13_reg <= RIGHT_H13_QCOEF;
            right_h21_reg <= RIGHT_H21_QCOEF;
            right_h22_reg <= RIGHT_H22_QCOEF;
            right_h23_reg <= RIGHT_H23_QCOEF;
            right_h31_reg <= RIGHT_H31_QCOEF;
            right_h32_reg <= RIGHT_H32_QCOEF;
            right_h33_reg <= RIGHT_H33_QCOEF;

            write_active <= 1'b0;
            wr_bank <= 1'b0;
            wr_x <= {XY_W{1'b0}};
            wr_y <= {XY_W{1'b0}};
            wr_line_mod <= {LINE_MOD_W{1'b0}};
            bank_lines_complete0 <= {(XY_W+1){1'b0}};
            bank_lines_complete1 <= {(XY_W+1){1'b0}};
            bank_frame_id0 <= 32'd0;
            bank_frame_id1 <= 32'd0;
            bank_ready_latched <= 2'b00;
            bank_proc_started <= 2'b00;
            bank_write_done <= 2'b00;
            in_sof_error <= 1'b0;
            in_eol_error <= 1'b0;
            frame_in_count <= 32'd0;
            frame_out_count <= 32'd0;

            proc_active <= 1'b0;
            proc_warmup <= 1'b0;
            proc_bank <= 1'b0;
            proc_count <= {FULL_ADDR_W{1'b0}};
            coord_start <= 1'b0;

            s1_valid <= 1'b0;
            s1_sof <= 1'b0;
            s1_eol <= 1'b0;
            s1_eof <= 1'b0;
            s1_bank <= 1'b0;
            s1_x <= {XY_W{1'b0}};
            s1_y <= {XY_W{1'b0}};
            s1_valid_l <= 1'b0;
            s1_valid_r <= 1'b0;
            s1_dx_l <= {COORD_FRAC{1'b0}};
            s1_dy_l <= {COORD_FRAC{1'b0}};
            s1_dx_r <= {COORD_FRAC{1'b0}};
            s1_dy_r <= {COORD_FRAC{1'b0}};

            s2_valid <= 1'b0;
            s2_sof <= 1'b0;
            s2_eol <= 1'b0;
            s2_eof <= 1'b0;
            s2_bank <= 1'b0;
            s2_x <= {XY_W{1'b0}};
            s2_y <= {XY_W{1'b0}};

            s3_valid <= 1'b0;
            s3_sof <= 1'b0;
            s3_eol <= 1'b0;
            s3_eof <= 1'b0;
            s3_bank <= 1'b0;
            s3_x <= {XY_W{1'b0}};
            s3_y <= {XY_W{1'b0}};

            out_valid <= 1'b0;
            out_sof <= 1'b0;
            out_eol <= 1'b0;
            out_eof <= 1'b0;
            out_x <= {XY_W{1'b0}};
            out_y <= {XY_W{1'b0}};
            out_pixel_left <= {PIX_W{1'b0}};
            out_pixel_right <= {PIX_W{1'b0}};
            out_pixel_valid_left <= 1'b0;
            out_pixel_valid_right <= 1'b0;
        end else begin
            if (cfg_load) begin
                left_h11_reg <= cfg_left_h11;
                left_h12_reg <= cfg_left_h12;
                left_h13_reg <= cfg_left_h13;
                left_h21_reg <= cfg_left_h21;
                left_h22_reg <= cfg_left_h22;
                left_h23_reg <= cfg_left_h23;
                left_h31_reg <= cfg_left_h31;
                left_h32_reg <= cfg_left_h32;
                left_h33_reg <= cfg_left_h33;
                right_h11_reg <= cfg_right_h11;
                right_h12_reg <= cfg_right_h12;
                right_h13_reg <= cfg_right_h13;
                right_h21_reg <= cfg_right_h21;
                right_h22_reg <= cfg_right_h22;
                right_h23_reg <= cfg_right_h23;
                right_h31_reg <= cfg_right_h31;
                right_h32_reg <= cfg_right_h32;
                right_h33_reg <= cfg_right_h33;
            end

            coord_start <= 1'b0;
            out_valid <= 1'b0;
            out_sof <= 1'b0;
            out_eol <= 1'b0;
            out_eof <= 1'b0;
            s1_valid <= 1'b0;
            s2_valid <= 1'b0;
            s3_valid <= 1'b0;

            if (s2_valid) begin
                s3_valid <= 1'b1;
                s3_sof <= s2_sof;
                s3_eol <= s2_eol;
                s3_eof <= s2_eof;
                s3_bank <= s2_bank;
                s3_x <= s2_x;
                s3_y <= s2_y;
            end

            if (s1_valid) begin
                s2_valid <= 1'b1;
                s2_sof <= s1_sof;
                s2_eol <= s1_eol;
                s2_eof <= s1_eof;
                s2_bank <= s1_bank;
                s2_x <= s1_x;
                s2_y <= s1_y;
            end

            if (s3_valid) begin
                out_valid <= 1'b1;
                out_sof <= s3_sof;
                out_eol <= s3_eol;
                out_eof <= s3_eof;
                out_x <= s3_x;
                out_y <= s3_y;
                out_pixel_left <= pixel_l_calc;
                out_pixel_right <= pixel_r_calc;
                out_pixel_valid_left <= bilinear_mask_l;
                out_pixel_valid_right <= bilinear_mask_r;

                if (s3_eof) begin
                    if (s3_bank == 1'b0) begin
                        bank_lines_complete0 <= {(XY_W+1){1'b0}};
                        bank_ready_latched[0] <= 1'b0;
                        bank_proc_started[0] <= 1'b0;
                        bank_write_done[0] <= 1'b0;
                    end else begin
                        bank_lines_complete1 <= {(XY_W+1){1'b0}};
                        bank_ready_latched[1] <= 1'b0;
                        bank_proc_started[1] <= 1'b0;
                        bank_write_done[1] <= 1'b0;
                    end
                    frame_out_count <= frame_out_count + 1'b1;
                end
            end

            if (in_fire) begin
                write_bank_cur = wr_bank_sel;

                if (in_sof != !write_active) begin
                    in_sof_error <= 1'b1;
                end
                if (in_eol != (wr_x == IMG_W - 1)) begin
                    in_eol_error <= 1'b1;
                end

                if (!write_active) begin
                    write_active <= 1'b1;
                    wr_bank <= write_bank_cur;
                    if (write_bank_cur == 1'b0) begin
                        bank_lines_complete0 <= {(XY_W+1){1'b0}};
                        bank_ready_latched[0] <= 1'b0;
                        bank_proc_started[0] <= 1'b0;
                        bank_write_done[0] <= 1'b0;
                        bank_frame_id0 <= frame_in_count;
                    end else begin
                        bank_lines_complete1 <= {(XY_W+1){1'b0}};
                        bank_ready_latched[1] <= 1'b0;
                        bank_proc_started[1] <= 1'b0;
                        bank_write_done[1] <= 1'b0;
                        bank_frame_id1 <= frame_in_count;
                    end
                    wr_x <= {XY_W{1'b0}};
                    wr_y <= {XY_W{1'b0}};
                    wr_line_mod <= {LINE_MOD_W{1'b0}};
                end

                if (wr_x == IMG_W - 1) begin
                    if (write_bank_cur == 1'b0) begin
                        bank_lines_complete0 <= wr_y + 1'b1;
                    end else begin
                        bank_lines_complete1 <= wr_y + 1'b1;
                    end
                    if (wr_y == IMG_H - 1) begin
                        write_active <= 1'b0;
                        if (write_bank_cur == 1'b0) begin
                            if (!bank_proc_started[0]) begin
                                bank_ready_latched[0] <= 1'b1;
                            end
                            bank_write_done[0] <= 1'b1;
                        end else begin
                            if (!bank_proc_started[1]) begin
                                bank_ready_latched[1] <= 1'b1;
                            end
                            bank_write_done[1] <= 1'b1;
                        end
                        frame_in_count <= frame_in_count + 1'b1;
                        wr_x <= {XY_W{1'b0}};
                        wr_y <= {XY_W{1'b0}};
                        wr_line_mod <= {LINE_MOD_W{1'b0}};
                    end else begin
                        if (wr_y >= PREFETCH_LINES) begin
                            if ((write_bank_cur == 1'b0) && !bank_proc_started[0]) begin
                                bank_ready_latched[0] <= 1'b1;
                            end else if ((write_bank_cur == 1'b1) && !bank_proc_started[1]) begin
                                bank_ready_latched[1] <= 1'b1;
                            end
                        end
                        wr_x <= {XY_W{1'b0}};
                        wr_y <= wr_y + 1'b1;
                        wr_line_mod <= wr_line_mod + 1'b1;
                    end
                end else begin
                    wr_x <= wr_x + 1'b1;
                end
            end

            if (start_proc) begin
                proc_active <= 1'b1;
                proc_warmup <= 1'b1;
                proc_bank <= start_proc_bank;
                proc_count <= {FULL_ADDR_W{1'b0}};
                coord_start <= 1'b1;
                if (start_proc_bank == 1'b0) begin
                    bank_ready_latched[0] <= 1'b0;
                    bank_proc_started[0] <= 1'b1;
                end else begin
                    bank_ready_latched[1] <= 1'b0;
                    bank_proc_started[1] <= 1'b1;
                end
            end else if (proc_active) begin
                if (proc_warmup) begin
                    proc_warmup <= 1'b0;
                end else if (proc_issue) begin
                    s1_valid <= 1'b1;
                    s1_sof <= (proc_count == 0);
                    s1_eol <= (coord_x_left == IMG_W - 1);
                    s1_eof <= (proc_count == IMG_PIX - 1);
                    s1_bank <= proc_bank;
                    s1_x <= coord_x_left;
                    s1_y <= coord_y_left;
                    s1_valid_l <= valid_l;
                    s1_valid_r <= valid_r;
                    s1_dx_l <= dx_l;
                    s1_dy_l <= dy_l;
                    s1_dx_r <= dx_r;
                    s1_dy_r <= dy_r;

                    if (proc_count == IMG_PIX - 1) begin
                        proc_active <= 1'b0;
                    end else begin
                        proc_count <= proc_count + 1'b1;
                    end
                end
            end
        end
    end

endmodule
