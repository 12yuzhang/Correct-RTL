module rot2d_top #(
    parameter IMG_W = 1280,
    parameter IMG_H = 1024,
    parameter PIX_W = 16,
    parameter LINEBUF_LINES = 64,
    parameter COORD_FRAC = 12,
    parameter WEIGHT_FRAC = 12,
    parameter ACC_W = 40
) (
    input                   clk,
    input                   rst_n,
    input                   in_valid,
    input                   in_sof,
    input  [PIX_W-1:0]      in_pixel,
    output                  in_ready,
    output reg              out_valid,
    output reg              out_frame_start,
    output reg              out_frame_end,
    output reg [11:0]       out_x,
    output reg [11:0]       out_y,
    output reg [PIX_W-1:0]  out_pixel_p2,
    output reg [PIX_W-1:0]  out_pixel_n2,
    output reg              out_pixel_valid_p2,
    output reg              out_pixel_valid_n2,
    output reg              in_sof_error,
    output                  busy,
    output reg [31:0]       frame_in_count,
    output reg [31:0]       frame_out_count
);

    localparam IMG_PIX = IMG_W * IMG_H;
    localparam FULL_ADDR_W = 21;
    localparam LB_ADDR_W = 17;
    localparam XY_W = 12;
    localparam LINE_MOD_W = 6;
    localparam PREFETCH_LINES = 23;

    localparam signed [31:0] COS_2DEG_Q4_16 = 32'sd65496;
    localparam signed [31:0] SIN_2DEG_Q4_16 = 32'sd2287;

    localparam signed [ACC_W-1:0] C_POS_Q12_16 = -40'sd1144220;
    localparam signed [ACC_W-1:0] F_POS_Q12_16 =  40'sd1482997;
    localparam signed [ACC_W-1:0] C_NEG_Q12_16 =  40'sd1195381;
    localparam signed [ACC_W-1:0] F_NEG_Q12_16 = -40'sd1442076;

    reg                   write_active;
    reg                   wr_bank;
    wire                  wr_bank_sel;
    reg                   free_bank;
    reg                   free_bank_valid;
    wire [1:0]            bank_ready;
    reg [1:0]             bank_ready_latched;
    reg [1:0]             bank_proc_started;
    reg [1:0]             bank_write_done;
    reg [XY_W-1:0]        wr_x;
    reg [XY_W-1:0]        wr_y;
    reg [LINE_MOD_W-1:0]  wr_line_mod;
    wire [FULL_ADDR_W-1:0] wr_addr;

    reg [XY_W:0]          bank_lines_complete0;
    reg [XY_W:0]          bank_lines_complete1;
    reg [31:0]            bank_frame_id0;
    reg [31:0]            bank_frame_id1;

    wire                  in_fire;
    wire                  wr_frame_done;

    reg                   proc_active;
    reg                   proc_warmup;
    reg                   proc_bank;
    reg [FULL_ADDR_W-1:0] proc_count;
    reg                   coord_start;
    wire                  coord_advance;
    wire                  proc_issue;
    wire                  proc_row_ready;
    reg                   start_proc;
    reg                   start_proc_bank;
    reg [1:0]             bank_start_mask;
    reg                   write_bank_cur;

    wire [XY_W-1:0]       coord_x_p;
    wire [XY_W-1:0]       coord_y_p;
    wire signed [ACC_W-1:0] x_p_q12_12;
    wire signed [ACC_W-1:0] y_p_q12_12;

    wire [XY_W-1:0]       coord_x_n;
    wire [XY_W-1:0]       coord_y_n;
    wire signed [ACC_W-1:0] x_n_q12_12;
    wire signed [ACC_W-1:0] y_n_q12_12;

    wire                  valid_p;
    wire [XY_W-1:0]       x1_p;
    wire [XY_W-1:0]       y1_p;
    wire [XY_W-1:0]       x2_p;
    wire [XY_W-1:0]       y2_p;
    wire [COORD_FRAC-1:0] dx_p;
    wire [COORD_FRAC-1:0] dy_p;

    wire                  valid_n;
    wire [XY_W-1:0]       x1_n;
    wire [XY_W-1:0]       y1_n;
    wire [XY_W-1:0]       x2_n;
    wire [XY_W-1:0]       y2_n;
    wire [COORD_FRAC-1:0] dx_n;
    wire [COORD_FRAC-1:0] dy_n;

    wire [LB_ADDR_W-1:0]  addr_p00;
    wire [LB_ADDR_W-1:0]  addr_p10;
    wire [LB_ADDR_W-1:0]  addr_p01;
    wire [LB_ADDR_W-1:0]  addr_p11;
    wire [LB_ADDR_W-1:0]  addr_n00;
    wire [LB_ADDR_W-1:0]  addr_n10;
    wire [LB_ADDR_W-1:0]  addr_n01;
    wire [LB_ADDR_W-1:0]  addr_n11;

    wire [PIX_W-1:0]      pix_p00;
    wire [PIX_W-1:0]      pix_p10;
    wire [PIX_W-1:0]      pix_p01;
    wire [PIX_W-1:0]      pix_p11;
    wire [PIX_W-1:0]      pix_n00;
    wire [PIX_W-1:0]      pix_n10;
    wire [PIX_W-1:0]      pix_n01;
    wire [PIX_W-1:0]      pix_n11;

    reg                   s1_valid;
    reg                   s1_frame_start;
    reg                   s1_frame_end;
    reg                   s1_bank;
    reg [XY_W-1:0]        s1_x;
    reg [XY_W-1:0]        s1_y;
    reg                   s1_valid_p;
    reg                   s1_valid_n;
    reg [COORD_FRAC-1:0]  s1_dx_p;
    reg [COORD_FRAC-1:0]  s1_dy_p;
    reg [COORD_FRAC-1:0]  s1_dx_n;
    reg [COORD_FRAC-1:0]  s1_dy_n;

    reg                   s2_valid;
    reg                   s2_frame_start;
    reg                   s2_frame_end;
    reg                   s2_bank;
    reg [XY_W-1:0]        s2_x;
    reg [XY_W-1:0]        s2_y;

    reg                   s3_valid;
    reg                   s3_frame_start;
    reg                   s3_frame_end;
    reg                   s3_bank;
    reg [XY_W-1:0]        s3_x;
    reg [XY_W-1:0]        s3_y;

    wire                  bilinear_valid_p;
    wire                  bilinear_valid_n;
    wire                  bilinear_mask_p;
    wire                  bilinear_mask_n;
    wire [PIX_W-1:0]      pixel_p_calc;
    wire [PIX_W-1:0]      pixel_n_calc;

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

    assign wr_addr = calc_full_addr(wr_x, wr_y);
    assign in_fire = in_valid && in_ready;
    assign wr_frame_done = in_fire && write_active && (wr_addr == (IMG_PIX - 1));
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
                            (bank_write_done[1] || (bank_lines_complete1 > (coord_y_p + PREFETCH_LINES))) :
                            (bank_write_done[0] || (bank_lines_complete0 > (coord_y_p + PREFETCH_LINES)));
    assign proc_issue = proc_active && !proc_warmup && proc_row_ready;
    assign coord_advance = proc_issue;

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

    rot_coord_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .ACC_W(ACC_W),
        .XY_W(XY_W),
        .COORD_DN_SHIFT(4),
        .A_Q4_16(COS_2DEG_Q4_16),
        .B_Q4_16(SIN_2DEG_Q4_16),
        .C_Q12_16(C_POS_Q12_16),
        .D_Q4_16(-SIN_2DEG_Q4_16),
        .E_Q4_16(COS_2DEG_Q4_16),
        .F_Q12_16(F_POS_Q12_16)
    ) u_coord_pos (
        .clk(clk),
        .rst_n(rst_n),
        .frame_start(coord_start),
        .advance(coord_advance),
        .x_idx(coord_x_p),
        .y_idx(coord_y_p),
        .x_acc_q12_16(),
        .y_acc_q12_16(),
        .x_q12_12(x_p_q12_12),
        .y_q12_12(y_p_q12_12)
    );

    rot_coord_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .ACC_W(ACC_W),
        .XY_W(XY_W),
        .COORD_DN_SHIFT(4),
        .A_Q4_16(COS_2DEG_Q4_16),
        .B_Q4_16(-SIN_2DEG_Q4_16),
        .C_Q12_16(C_NEG_Q12_16),
        .D_Q4_16(SIN_2DEG_Q4_16),
        .E_Q4_16(COS_2DEG_Q4_16),
        .F_Q12_16(F_NEG_Q12_16)
    ) u_coord_neg (
        .clk(clk),
        .rst_n(rst_n),
        .frame_start(coord_start),
        .advance(coord_advance),
        .x_idx(coord_x_n),
        .y_idx(coord_y_n),
        .x_acc_q12_16(),
        .y_acc_q12_16(),
        .x_q12_12(x_n_q12_12),
        .y_q12_12(y_n_q12_12)
    );

    border_mask_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .COORD_W(ACC_W),
        .COORD_FRAC(COORD_FRAC),
        .XY_W(XY_W)
    ) u_border_pos (
        .x_q12_12(x_p_q12_12),
        .y_q12_12(y_p_q12_12),
        .pixel_valid(valid_p),
        .x1(x1_p),
        .y1(y1_p),
        .x2(x2_p),
        .y2(y2_p),
        .dx(dx_p),
        .dy(dy_p)
    );

    border_mask_gen #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .COORD_W(ACC_W),
        .COORD_FRAC(COORD_FRAC),
        .XY_W(XY_W)
    ) u_border_neg (
        .x_q12_12(x_n_q12_12),
        .y_q12_12(y_n_q12_12),
        .pixel_valid(valid_n),
        .x1(x1_n),
        .y1(y1_n),
        .x2(x2_n),
        .y2(y2_n),
        .dx(dx_n),
        .dy(dy_n)
    );

    sample_fetch #(
        .IMG_W(IMG_W),
        .XY_W(XY_W),
        .ADDR_W(LB_ADDR_W),
        .SLOT_W(LINE_MOD_W)
    ) u_sample_fetch (
        .x1_p(x1_p),
        .y1_p(y1_p),
        .x2_p(x2_p),
        .y2_p(y2_p),
        .x1_n(x1_n),
        .y1_n(y1_n),
        .x2_n(x2_n),
        .y2_n(y2_n),
        .addr_p00(addr_p00),
        .addr_p10(addr_p10),
        .addr_p01(addr_p01),
        .addr_p11(addr_p11),
        .addr_n00(addr_n00),
        .addr_n10(addr_n10),
        .addr_n01(addr_n01),
        .addr_n11(addr_n11)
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
        .rd_addr_p00(addr_p00),
        .rd_addr_p10(addr_p10),
        .rd_addr_p01(addr_p01),
        .rd_addr_p11(addr_p11),
        .rd_addr_n00(addr_n00),
        .rd_addr_n10(addr_n10),
        .rd_addr_n01(addr_n01),
        .rd_addr_n11(addr_n11),
        .rd_data_p00(pix_p00),
        .rd_data_p10(pix_p10),
        .rd_data_p01(pix_p01),
        .rd_data_p11(pix_p11),
        .rd_data_n00(pix_n00),
        .rd_data_n10(pix_n10),
        .rd_data_n01(pix_n01),
        .rd_data_n11(pix_n11)
    );

    bilinear_core #(
        .PIX_W(PIX_W),
        .WEIGHT_FRAC(WEIGHT_FRAC)
    ) u_bilinear_pos (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(s1_valid),
        .q11(pix_p00),
        .q21(pix_p10),
        .q12(pix_p01),
        .q22(pix_p11),
        .dx(s1_dx_p),
        .dy(s1_dy_p),
        .pixel_valid_i(s1_valid_p),
        .out_valid(bilinear_valid_p),
        .pixel_valid_o(bilinear_mask_p),
        .pixel_out(pixel_p_calc)
    );

    bilinear_core #(
        .PIX_W(PIX_W),
        .WEIGHT_FRAC(WEIGHT_FRAC)
    ) u_bilinear_neg (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(s1_valid),
        .q11(pix_n00),
        .q21(pix_n10),
        .q12(pix_n01),
        .q22(pix_n11),
        .dx(s1_dx_n),
        .dy(s1_dy_n),
        .pixel_valid_i(s1_valid_n),
        .out_valid(bilinear_valid_n),
        .pixel_valid_o(bilinear_mask_n),
        .pixel_out(pixel_n_calc)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            write_active         <= 1'b0;
            wr_bank              <= 1'b0;
            wr_x                 <= {XY_W{1'b0}};
            wr_y                 <= {XY_W{1'b0}};
            wr_line_mod          <= {LINE_MOD_W{1'b0}};
            bank_lines_complete0 <= {(XY_W+1){1'b0}};
            bank_lines_complete1 <= {(XY_W+1){1'b0}};
            bank_frame_id0       <= 32'd0;
            bank_frame_id1       <= 32'd0;
            bank_ready_latched   <= 2'b00;
            bank_proc_started    <= 2'b00;
            bank_write_done      <= 2'b00;
            in_sof_error         <= 1'b0;
            frame_in_count       <= 32'd0;
            frame_out_count      <= 32'd0;

            proc_active          <= 1'b0;
            proc_warmup          <= 1'b0;
            proc_bank            <= 1'b0;
            proc_count           <= {FULL_ADDR_W{1'b0}};
            coord_start          <= 1'b0;

            s1_valid             <= 1'b0;
            s1_frame_start       <= 1'b0;
            s1_frame_end         <= 1'b0;
            s1_bank              <= 1'b0;
            s1_x                 <= {XY_W{1'b0}};
            s1_y                 <= {XY_W{1'b0}};
            s1_valid_p           <= 1'b0;
            s1_valid_n           <= 1'b0;
            s1_dx_p              <= {COORD_FRAC{1'b0}};
            s1_dy_p              <= {COORD_FRAC{1'b0}};
            s1_dx_n              <= {COORD_FRAC{1'b0}};
            s1_dy_n              <= {COORD_FRAC{1'b0}};

            s2_valid             <= 1'b0;
            s2_frame_start       <= 1'b0;
            s2_frame_end         <= 1'b0;
            s2_bank              <= 1'b0;
            s2_x                 <= {XY_W{1'b0}};
            s2_y                 <= {XY_W{1'b0}};

            s3_valid             <= 1'b0;
            s3_frame_start       <= 1'b0;
            s3_frame_end         <= 1'b0;
            s3_bank              <= 1'b0;
            s3_x                 <= {XY_W{1'b0}};
            s3_y                 <= {XY_W{1'b0}};

            out_valid            <= 1'b0;
            out_frame_start      <= 1'b0;
            out_frame_end        <= 1'b0;
            out_x                <= 12'd0;
            out_y                <= 12'd0;
            out_pixel_p2         <= {PIX_W{1'b0}};
            out_pixel_n2         <= {PIX_W{1'b0}};
            out_pixel_valid_p2   <= 1'b0;
            out_pixel_valid_n2   <= 1'b0;
        end else begin
            coord_start        <= 1'b0;
            out_valid          <= 1'b0;
            out_frame_start    <= 1'b0;
            out_frame_end      <= 1'b0;
            s1_valid           <= 1'b0;
            s2_valid           <= 1'b0;
            s3_valid           <= 1'b0;

            if (s2_valid) begin
                s3_valid       <= 1'b1;
                s3_frame_start <= s2_frame_start;
                s3_frame_end   <= s2_frame_end;
                s3_bank        <= s2_bank;
                s3_x           <= s2_x;
                s3_y           <= s2_y;
            end

            if (s1_valid) begin
                s2_valid       <= 1'b1;
                s2_frame_start <= s1_frame_start;
                s2_frame_end   <= s1_frame_end;
                s2_bank        <= s1_bank;
                s2_x           <= s1_x;
                s2_y           <= s1_y;
            end

            if (s3_valid) begin
                out_valid          <= 1'b1;
                out_frame_start    <= s3_frame_start;
                out_frame_end      <= s3_frame_end;
                out_x              <= s3_x;
                out_y              <= s3_y;
                out_pixel_p2       <= pixel_p_calc;
                out_pixel_n2       <= pixel_n_calc;
                out_pixel_valid_p2 <= bilinear_mask_p;
                out_pixel_valid_n2 <= bilinear_mask_n;

                if (s3_frame_end) begin
                    if (s3_bank == 1'b0) begin
                        bank_lines_complete0   <= {(XY_W+1){1'b0}};
                        bank_ready_latched[0]  <= 1'b0;
                        bank_proc_started[0]   <= 1'b0;
                        bank_write_done[0]     <= 1'b0;
                    end else begin
                        bank_lines_complete1   <= {(XY_W+1){1'b0}};
                        bank_ready_latched[1]  <= 1'b0;
                        bank_proc_started[1]   <= 1'b0;
                        bank_write_done[1]     <= 1'b0;
                    end
                    frame_out_count <= frame_out_count + 1'b1;
                end
            end

            if (in_fire) begin
                write_bank_cur = wr_bank_sel;

                if (in_sof != !write_active) begin
                    in_sof_error <= 1'b1;
                end

                if (!write_active) begin
                    write_active <= 1'b1;
                    wr_bank <= write_bank_cur;
                    if (write_bank_cur == 1'b0) begin
                        bank_lines_complete0  <= {(XY_W+1){1'b0}};
                        bank_ready_latched[0] <= 1'b0;
                        bank_proc_started[0]  <= 1'b0;
                        bank_write_done[0]    <= 1'b0;
                        bank_frame_id0        <= frame_in_count;
                    end else begin
                        bank_lines_complete1  <= {(XY_W+1){1'b0}};
                        bank_ready_latched[1] <= 1'b0;
                        bank_proc_started[1]  <= 1'b0;
                        bank_write_done[1]    <= 1'b0;
                        bank_frame_id1        <= frame_in_count;
                    end
                    wr_x <= {XY_W{1'b0}};
                    wr_y <= {XY_W{1'b0}};
                    wr_line_mod <= {LINE_MOD_W{1'b0}};
                end

                if (wr_x == (IMG_W - 1)) begin
                    if (write_bank_cur == 1'b0) begin
                        bank_lines_complete0 <= wr_y + 1'b1;
                    end else begin
                        bank_lines_complete1 <= wr_y + 1'b1;
                    end

                    if (wr_y == (IMG_H - 1)) begin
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
                proc_bank   <= start_proc_bank;
                proc_count  <= {FULL_ADDR_W{1'b0}};
                coord_start <= 1'b1;
                if (start_proc_bank == 1'b0) begin
                    bank_ready_latched[0] <= 1'b0;
                    bank_proc_started[0]  <= 1'b1;
                end else begin
                    bank_ready_latched[1] <= 1'b0;
                    bank_proc_started[1]  <= 1'b1;
                end
            end else if (proc_active) begin
                if (proc_warmup) begin
                    proc_warmup <= 1'b0;
                end else if (proc_issue) begin
                    s1_valid       <= 1'b1;
                    s1_frame_start <= (proc_count == {FULL_ADDR_W{1'b0}});
                    s1_frame_end   <= (proc_count == (IMG_PIX - 1));
                    s1_bank        <= proc_bank;
                    s1_x           <= coord_x_p;
                    s1_y           <= coord_y_p;
                    s1_valid_p     <= valid_p;
                    s1_valid_n     <= valid_n;
                    s1_dx_p        <= dx_p;
                    s1_dy_p        <= dy_p;
                    s1_dx_n        <= dx_n;
                    s1_dy_n        <= dy_n;

                    if (proc_count == (IMG_PIX - 1)) begin
                        proc_active <= 1'b0;
                    end else begin
                        proc_count <= proc_count + 1'b1;
                    end
                end
            end
        end
    end

endmodule
