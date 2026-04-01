module rot2d_top #(
    parameter int IMG_W = 1280,
    parameter int IMG_H = 1024,
    parameter int PIX_W = 16,
    parameter int LINEBUF_LINES = 64,
    parameter int COORD_FRAC = 12,
    parameter int WEIGHT_FRAC = 12,
    parameter int ACC_W = 40
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  in_valid,
    input  logic                  in_sof,
    input  logic [PIX_W-1:0]      in_pixel,
    output logic                  in_ready,
    output logic                  out_valid,
    output logic                  out_frame_start,
    output logic                  out_frame_end,
    output logic [11:0]           out_x,
    output logic [11:0]           out_y,
    output logic [PIX_W-1:0]      out_pixel_p2,
    output logic [PIX_W-1:0]      out_pixel_n2,
    output logic                  out_pixel_valid_p2,
    output logic                  out_pixel_valid_n2,
    output logic                  in_sof_error,
    output logic                  busy,
    output logic [31:0]           frame_in_count,
    output logic [31:0]           frame_out_count
);

    localparam int IMG_PIX = IMG_W * IMG_H;
    localparam int FULL_ADDR_W = $clog2(IMG_PIX);
    localparam int LB_ADDR_W = $clog2(IMG_W * LINEBUF_LINES);
    localparam int XY_W = 12;
    localparam int LINE_MOD_W = $clog2(LINEBUF_LINES);
    localparam int PREFETCH_LINES = 23;

    localparam logic signed [31:0] COS_2DEG_Q4_16 = 32'sd65496;
    localparam logic signed [31:0] SIN_2DEG_Q4_16 = 32'sd2287;

    localparam logic signed [ACC_W-1:0] C_POS_Q12_16 = -40'sd1144220;
    localparam logic signed [ACC_W-1:0] F_POS_Q12_16 =  40'sd1482997;
    localparam logic signed [ACC_W-1:0] C_NEG_Q12_16 =  40'sd1195381;
    localparam logic signed [ACC_W-1:0] F_NEG_Q12_16 = -40'sd1442076;

    logic                   write_active;
    logic                   wr_bank;
    logic                   wr_bank_sel;
    logic                   free_bank;
    logic                   free_bank_valid;
    logic [1:0]             bank_ready;
    logic [1:0]             bank_ready_latched;
    logic [1:0]             bank_proc_started;
    logic [1:0]             bank_write_done;
    logic [XY_W-1:0]        wr_x;
    logic [XY_W-1:0]        wr_y;
    logic [LINE_MOD_W-1:0]  wr_line_mod;
    logic [FULL_ADDR_W-1:0] wr_addr;

    logic [XY_W:0]          bank_lines_complete [0:1];
    logic [31:0]            bank_frame_id [0:1];

    logic                   in_fire;
    logic                   wr_frame_done;

    logic                   proc_active;
    logic                   proc_warmup;
    logic                   proc_bank;
    logic [FULL_ADDR_W-1:0] proc_count;
    logic                   coord_start;
    logic                   coord_advance;
    logic                   proc_issue;
    logic                   proc_row_ready;
    logic                   start_proc;
    logic                   start_proc_bank;

    logic [XY_W-1:0]        coord_x_p;
    logic [XY_W-1:0]        coord_y_p;
    logic signed [ACC_W-1:0] x_p_q12_12;
    logic signed [ACC_W-1:0] y_p_q12_12;

    logic [XY_W-1:0]        coord_x_n;
    logic [XY_W-1:0]        coord_y_n;
    logic signed [ACC_W-1:0] x_n_q12_12;
    logic signed [ACC_W-1:0] y_n_q12_12;

    logic                   valid_p;
    logic [XY_W-1:0]        x1_p;
    logic [XY_W-1:0]        y1_p;
    logic [XY_W-1:0]        x2_p;
    logic [XY_W-1:0]        y2_p;
    logic [COORD_FRAC-1:0]  dx_p;
    logic [COORD_FRAC-1:0]  dy_p;

    logic                   valid_n;
    logic [XY_W-1:0]        x1_n;
    logic [XY_W-1:0]        y1_n;
    logic [XY_W-1:0]        x2_n;
    logic [XY_W-1:0]        y2_n;
    logic [COORD_FRAC-1:0]  dx_n;
    logic [COORD_FRAC-1:0]  dy_n;

    logic [LB_ADDR_W-1:0]   addr_p00;
    logic [LB_ADDR_W-1:0]   addr_p10;
    logic [LB_ADDR_W-1:0]   addr_p01;
    logic [LB_ADDR_W-1:0]   addr_p11;
    logic [LB_ADDR_W-1:0]   addr_n00;
    logic [LB_ADDR_W-1:0]   addr_n10;
    logic [LB_ADDR_W-1:0]   addr_n01;
    logic [LB_ADDR_W-1:0]   addr_n11;

    logic [PIX_W-1:0]       pix_p00;
    logic [PIX_W-1:0]       pix_p10;
    logic [PIX_W-1:0]       pix_p01;
    logic [PIX_W-1:0]       pix_p11;
    logic [PIX_W-1:0]       pix_n00;
    logic [PIX_W-1:0]       pix_n10;
    logic [PIX_W-1:0]       pix_n01;
    logic [PIX_W-1:0]       pix_n11;

    logic                   s1_valid;
    logic                   s1_frame_start;
    logic                   s1_frame_end;
    logic                   s1_bank;
    logic [XY_W-1:0]        s1_x;
    logic [XY_W-1:0]        s1_y;
    logic                   s1_valid_p;
    logic                   s1_valid_n;
    logic [COORD_FRAC-1:0]  s1_dx_p;
    logic [COORD_FRAC-1:0]  s1_dy_p;
    logic [COORD_FRAC-1:0]  s1_dx_n;
    logic [COORD_FRAC-1:0]  s1_dy_n;

    logic                   s2_valid;
    logic                   s2_frame_start;
    logic                   s2_frame_end;
    logic                   s2_bank;
    logic [XY_W-1:0]        s2_x;
    logic [XY_W-1:0]        s2_y;

    logic                   s3_valid;
    logic                   s3_frame_start;
    logic                   s3_frame_end;
    logic                   s3_bank;
    logic [XY_W-1:0]        s3_x;
    logic [XY_W-1:0]        s3_y;

    logic                   bilinear_valid_p;
    logic                   bilinear_valid_n;
    logic                   bilinear_mask_p;
    logic                   bilinear_mask_n;
    logic [PIX_W-1:0]       pixel_p_calc;
    logic [PIX_W-1:0]       pixel_n_calc;

    function automatic logic [FULL_ADDR_W-1:0] calc_full_addr(
        input logic [XY_W-1:0] x_i,
        input logic [XY_W-1:0] y_i
    );
        logic [31:0] tmp;
        begin
            tmp = (y_i * IMG_W) + x_i;
            calc_full_addr = tmp[FULL_ADDR_W-1:0];
        end
    endfunction

    function automatic logic choose_oldest_bank(
        input logic [1:0] bank_mask
    );
        begin
            if (bank_mask == 2'b01) begin
                choose_oldest_bank = 1'b0;
            end else if (bank_mask == 2'b10) begin
                choose_oldest_bank = 1'b1;
            end else if (bank_mask == 2'b11) begin
                choose_oldest_bank = (bank_frame_id[0] <= bank_frame_id[1]) ? 1'b0 : 1'b1;
            end else begin
                choose_oldest_bank = 1'b0;
            end
        end
    endfunction

    assign wr_addr = calc_full_addr(wr_x, wr_y);
    assign in_fire = in_valid && in_ready;
    assign wr_frame_done = in_fire && write_active && (wr_addr == IMG_PIX - 1);
    assign bank_ready = {bank_ready_latched[1] || bank_write_done[1] || bank_proc_started[1] || (write_active && (wr_bank == 1'b1)),
                         bank_ready_latched[0] || bank_write_done[0] || bank_proc_started[0] || (write_active && (wr_bank == 1'b0))};
    assign busy = write_active || proc_active || s1_valid || s2_valid || s3_valid ||
                  (bank_lines_complete[0] != 0) || (bank_lines_complete[1] != 0) ||
                  bank_write_done[0] || bank_write_done[1] ||
                  (bank_ready_latched != 2'b00) || (bank_proc_started != 2'b00);

    always_comb begin
        if ((bank_lines_complete[0] == 0) && !bank_write_done[0] &&
            !bank_ready_latched[0] && !bank_proc_started[0] &&
            !(write_active && (wr_bank == 1'b0))) begin
            free_bank_valid = 1'b1;
            free_bank = 1'b0;
        end else if ((bank_lines_complete[1] == 0) && !bank_write_done[1] &&
                     !bank_ready_latched[1] && !bank_proc_started[1] &&
                     !(write_active && (wr_bank == 1'b1))) begin
            free_bank_valid = 1'b1;
            free_bank = 1'b1;
        end else begin
            free_bank_valid = 1'b0;
            free_bank = 1'b0;
        end
    end

    assign wr_bank_sel = write_active ? wr_bank : free_bank;
    assign in_ready = write_active || free_bank_valid;

    always_comb begin
        logic [1:0] bank_start_mask;
        bank_start_mask = bank_ready_latched;
        start_proc = !proc_active && (bank_start_mask != 2'b00);
        start_proc_bank = choose_oldest_bank(bank_start_mask);
    end

    assign proc_row_ready = bank_write_done[proc_bank] ||
                            (bank_lines_complete[proc_bank] > (coord_y_p + PREFETCH_LINES));
    assign proc_issue = proc_active && !proc_warmup && proc_row_ready;
    assign coord_advance = proc_issue;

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
        .LINEBUF_LINES(LINEBUF_LINES),
        .XY_W(XY_W),
        .ADDR_W(LB_ADDR_W)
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
        .LINEBUF_LINES(LINEBUF_LINES),
        .XY_W(XY_W),
        .ADDR_W(LB_ADDR_W)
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

    always_ff @(posedge clk or negedge rst_n) begin
        logic write_bank_cur;

        if (!rst_n) begin
            write_active        <= 1'b0;
            wr_bank             <= 1'b0;
            wr_x                <= '0;
            wr_y                <= '0;
            wr_line_mod         <= '0;
            bank_lines_complete[0] <= '0;
            bank_lines_complete[1] <= '0;
            bank_frame_id[0]    <= '0;
            bank_frame_id[1]    <= '0;
            bank_ready_latched  <= 2'b00;
            bank_proc_started   <= 2'b00;
            bank_write_done     <= 2'b00;
            in_sof_error        <= 1'b0;
            frame_in_count      <= '0;
            frame_out_count     <= '0;

            proc_active         <= 1'b0;
            proc_warmup         <= 1'b0;
            proc_bank           <= 1'b0;
            proc_count          <= '0;
            coord_start         <= 1'b0;

            s1_valid            <= 1'b0;
            s1_frame_start      <= 1'b0;
            s1_frame_end        <= 1'b0;
            s1_bank             <= 1'b0;
            s1_x                <= '0;
            s1_y                <= '0;
            s1_valid_p          <= 1'b0;
            s1_valid_n          <= 1'b0;
            s1_dx_p             <= '0;
            s1_dy_p             <= '0;
            s1_dx_n             <= '0;
            s1_dy_n             <= '0;

            s2_valid            <= 1'b0;
            s2_frame_start      <= 1'b0;
            s2_frame_end        <= 1'b0;
            s2_bank             <= 1'b0;
            s2_x                <= '0;
            s2_y                <= '0;

            s3_valid            <= 1'b0;
            s3_frame_start      <= 1'b0;
            s3_frame_end        <= 1'b0;
            s3_bank             <= 1'b0;
            s3_x                <= '0;
            s3_y                <= '0;

            out_valid           <= 1'b0;
            out_frame_start     <= 1'b0;
            out_frame_end       <= 1'b0;
            out_x               <= '0;
            out_y               <= '0;
            out_pixel_p2        <= '0;
            out_pixel_n2        <= '0;
            out_pixel_valid_p2  <= 1'b0;
            out_pixel_valid_n2  <= 1'b0;
        end else begin
            coord_start         <= 1'b0;
            out_valid           <= 1'b0;
            out_frame_start     <= 1'b0;
            out_frame_end       <= 1'b0;
            s1_valid            <= 1'b0;
            s2_valid            <= 1'b0;
            s3_valid            <= 1'b0;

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
                    bank_lines_complete[s3_bank] <= '0;
                    bank_ready_latched[s3_bank] <= 1'b0;
                    bank_proc_started[s3_bank] <= 1'b0;
                    bank_write_done[s3_bank] <= 1'b0;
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
                    bank_lines_complete[write_bank_cur] <= '0;
                    bank_ready_latched[write_bank_cur] <= 1'b0;
                    bank_proc_started[write_bank_cur] <= 1'b0;
                    bank_write_done[write_bank_cur] <= 1'b0;
                    bank_frame_id[write_bank_cur] <= frame_in_count;
                    wr_x <= '0;
                    wr_y <= '0;
                    wr_line_mod <= '0;
                end

                if (wr_x == IMG_W - 1) begin
                    bank_lines_complete[write_bank_cur] <= wr_y + 1'b1;
                    if (wr_y == IMG_H - 1) begin
                        write_active <= 1'b0;
                        if (!bank_proc_started[write_bank_cur]) begin
                            bank_ready_latched[write_bank_cur] <= 1'b1;
                        end
                        bank_write_done[write_bank_cur] <= 1'b1;
                        frame_in_count <= frame_in_count + 1'b1;
                        wr_x <= '0;
                        wr_y <= '0;
                        wr_line_mod <= '0;
                    end else begin
                        if ((wr_y >= PREFETCH_LINES) && !bank_proc_started[write_bank_cur]) begin
                            bank_ready_latched[write_bank_cur] <= 1'b1;
                        end
                        wr_x <= '0;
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
                proc_count  <= '0;
                coord_start <= 1'b1;
                bank_ready_latched[start_proc_bank] <= 1'b0;
                bank_proc_started[start_proc_bank] <= 1'b1;
            end else if (proc_active) begin
                if (proc_warmup) begin
                    proc_warmup <= 1'b0;
                end else if (proc_issue) begin
                    s1_valid       <= 1'b1;
                    s1_frame_start <= (proc_count == '0);
                    s1_frame_end   <= (proc_count == IMG_PIX - 1);
                    s1_bank        <= proc_bank;
                    s1_x           <= coord_x_p;
                    s1_y           <= coord_y_p;
                    s1_valid_p     <= valid_p;
                    s1_valid_n     <= valid_n;
                    s1_dx_p        <= dx_p;
                    s1_dy_p        <= dy_p;
                    s1_dx_n        <= dx_n;
                    s1_dy_n        <= dy_n;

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
