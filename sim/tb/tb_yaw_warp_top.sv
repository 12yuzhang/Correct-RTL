`timescale 1ns/1ps

module tb_yaw_warp_top;

    localparam int IMG_W = 1280;
    localparam int IMG_H = 1024;
    localparam int IMG_PIX = IMG_W * IMG_H;
    localparam int PIX_W = 16;
    localparam int XY_W = 12;
    localparam int COEFF_W = 32;
    localparam int NUM_CASES = 21;
    localparam int CONTINUOUS_FRAMES = 4;
    localparam int STRESS_GAP_FRAMES = 4;
    localparam int STRESS_LONG_FRAMES = 8;
    localparam int MAX_ERR_PRINT = 32;

    localparam logic signed [COEFF_W-1:0] LEFT_H11_QCOEF  = 32'sd16454964;
    localparam logic signed [COEFF_W-1:0] LEFT_H12_QCOEF  = 32'sd0;
    localparam logic signed [COEFF_W-1:0] LEFT_H13_QCOEF  = 32'sd902163783;
    localparam logic signed [COEFF_W-1:0] LEFT_H21_QCOEF  = -32'sd249576;
    localparam logic signed [COEFF_W-1:0] LEFT_H22_QCOEF  = 32'sd16777216;
    localparam logic signed [COEFF_W-1:0] LEFT_H23_QCOEF  = 32'sd154376438;
    localparam logic signed [COEFF_W-1:0] LEFT_H31_QCOEF  = -32'sd488;
    localparam logic signed [COEFF_W-1:0] LEFT_H32_QCOEF  = 32'sd0;
    localparam logic signed [COEFF_W-1:0] LEFT_H33_QCOEF  = 32'sd17079027;
    localparam logic signed [COEFF_W-1:0] RIGHT_H11_QCOEF = 32'sd17079027;
    localparam logic signed [COEFF_W-1:0] RIGHT_H12_QCOEF = 32'sd0;
    localparam logic signed [COEFF_W-1:0] RIGHT_H13_QCOEF = -32'sd902163783;
    localparam logic signed [COEFF_W-1:0] RIGHT_H21_QCOEF = 32'sd249576;
    localparam logic signed [COEFF_W-1:0] RIGHT_H22_QCOEF = 32'sd16777216;
    localparam logic signed [COEFF_W-1:0] RIGHT_H23_QCOEF = -32'sd164831730;
    localparam logic signed [COEFF_W-1:0] RIGHT_H31_QCOEF = 32'sd488;
    localparam logic signed [COEFF_W-1:0] RIGHT_H32_QCOEF = 32'sd0;
    localparam logic signed [COEFF_W-1:0] RIGHT_H33_QCOEF = 32'sd16454964;

    logic clk;
    logic rst_n;

    logic in_valid;
    logic in_sof;
    logic in_eol;
    logic [PIX_W-1:0] in_pixel;
    logic in_ready;

    logic cfg_load;
    logic signed [COEFF_W-1:0] cfg_left_h11;
    logic signed [COEFF_W-1:0] cfg_left_h12;
    logic signed [COEFF_W-1:0] cfg_left_h13;
    logic signed [COEFF_W-1:0] cfg_left_h21;
    logic signed [COEFF_W-1:0] cfg_left_h22;
    logic signed [COEFF_W-1:0] cfg_left_h23;
    logic signed [COEFF_W-1:0] cfg_left_h31;
    logic signed [COEFF_W-1:0] cfg_left_h32;
    logic signed [COEFF_W-1:0] cfg_left_h33;
    logic signed [COEFF_W-1:0] cfg_right_h11;
    logic signed [COEFF_W-1:0] cfg_right_h12;
    logic signed [COEFF_W-1:0] cfg_right_h13;
    logic signed [COEFF_W-1:0] cfg_right_h21;
    logic signed [COEFF_W-1:0] cfg_right_h22;
    logic signed [COEFF_W-1:0] cfg_right_h23;
    logic signed [COEFF_W-1:0] cfg_right_h31;
    logic signed [COEFF_W-1:0] cfg_right_h32;
    logic signed [COEFF_W-1:0] cfg_right_h33;

    logic out_valid;
    logic out_sof;
    logic out_eol;
    logic out_eof;
    logic [XY_W-1:0] out_x;
    logic [XY_W-1:0] out_y;
    logic [PIX_W-1:0] out_pixel_left;
    logic [PIX_W-1:0] out_pixel_right;
    logic out_pixel_valid_left;
    logic out_pixel_valid_right;
    logic in_sof_error;
    logic in_eol_error;
    logic busy;
    logic [31:0] frame_in_count;
    logic [31:0] frame_out_count;

    logic [PIX_W-1:0] stim_mem       [0:IMG_PIX-1];
    logic [PIX_W-1:0] gold_left_mem  [0:IMG_PIX-1];
    logic [PIX_W-1:0] gold_right_mem [0:IMG_PIX-1];
    logic [0:0]       mask_left_mem  [0:IMG_PIX-1];
    logic [0:0]       mask_right_mem [0:IMG_PIX-1];

    string case_names [0:NUM_CASES-1];
    string run_name;
    string case_filter;

    bit only_continuous;
    bit spotcheck_en;
    bit run_active;
    bit run_done;
    int expected_frames;
    int observed_frames;
    int exp_idx;
    longint unsigned total_out_pixels;

    int err_print_count;
    int seq_err_count;
    int marker_err_count;

    int err_pixel_left;
    int err_pixel_right;
    int mask_mismatch_left;
    int mask_mismatch_right;
    int max_err_left;
    int max_err_right;
    longint unsigned abs_err_sum_left;
    longint unsigned abs_err_sum_right;
    longint unsigned valid_px_left;
    longint unsigned valid_px_right;

    int pass_cases;
    int fail_cases;
    int summary_fd;
    int py_dump_fd;
    string py_dump_base;
    string py_dump_file;
    bit py_dump_en;

    longint signed first_input_cycle;
    longint signed first_output_cycle;
    longint unsigned cycle_count;
    bit printed_first_start;
    bit printed_first_invalid;
    bit printed_first_nonzero_left;
    bit printed_first_nonzero_right;
    bit printed_first_frame_end;
    bit printed_second_frame_start;

    yaw_warp_top #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .PIX_W(PIX_W),
        .LINEBUF_LINES(64)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_sof(in_sof),
        .in_eol(in_eol),
        .in_pixel(in_pixel),
        .cfg_load(cfg_load),
        .cfg_left_h11(cfg_left_h11),
        .cfg_left_h12(cfg_left_h12),
        .cfg_left_h13(cfg_left_h13),
        .cfg_left_h21(cfg_left_h21),
        .cfg_left_h22(cfg_left_h22),
        .cfg_left_h23(cfg_left_h23),
        .cfg_left_h31(cfg_left_h31),
        .cfg_left_h32(cfg_left_h32),
        .cfg_left_h33(cfg_left_h33),
        .cfg_right_h11(cfg_right_h11),
        .cfg_right_h12(cfg_right_h12),
        .cfg_right_h13(cfg_right_h13),
        .cfg_right_h21(cfg_right_h21),
        .cfg_right_h22(cfg_right_h22),
        .cfg_right_h23(cfg_right_h23),
        .cfg_right_h31(cfg_right_h31),
        .cfg_right_h32(cfg_right_h32),
        .cfg_right_h33(cfg_right_h33),
        .in_ready(in_ready),
        .out_valid(out_valid),
        .out_sof(out_sof),
        .out_eol(out_eol),
        .out_eof(out_eof),
        .out_x(out_x),
        .out_y(out_y),
        .out_pixel_left(out_pixel_left),
        .out_pixel_right(out_pixel_right),
        .out_pixel_valid_left(out_pixel_valid_left),
        .out_pixel_valid_right(out_pixel_valid_right),
        .in_sof_error(in_sof_error),
        .in_eol_error(in_eol_error),
        .busy(busy),
        .frame_in_count(frame_in_count),
        .frame_out_count(frame_out_count)
    );

    always #5 clk = ~clk;

    always @(posedge clk) begin
        cycle_count <= cycle_count + 1'b1;
        if (first_input_cycle < 0 && in_valid && in_ready) begin
            first_input_cycle <= cycle_count;
        end
        if (first_output_cycle < 0 && out_valid) begin
            first_output_cycle <= cycle_count;
        end
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            printed_first_start <= 1'b0;
            printed_first_invalid <= 1'b0;
            printed_first_nonzero_left <= 1'b0;
            printed_first_nonzero_right <= 1'b0;
            printed_first_frame_end <= 1'b0;
            printed_second_frame_start <= 1'b0;
        end else if (run_active && spotcheck_en && out_valid) begin
            if (!printed_first_start && out_sof) begin
                printed_first_start <= 1'b1;
                $display("[spotcheck][START] t=%0t xy=(%0d,%0d) sof/eol/eof=%0d/%0d/%0d left_valid=%0d right_valid=%0d left=%0d right=%0d",
                         $time, out_x, out_y, out_sof, out_eol, out_eof,
                         out_pixel_valid_left, out_pixel_valid_right, out_pixel_left, out_pixel_right);
            end

            if (!printed_first_invalid && (!out_pixel_valid_left || !out_pixel_valid_right)) begin
                printed_first_invalid <= 1'b1;
                $display("[spotcheck][INVALID] t=%0t xy=(%0d,%0d) wL=%0d wR=%0d xL=%0d yL=%0d xR=%0d yR=%0d",
                         $time, out_x, out_y, dut.w_l_qcoef, dut.w_r_qcoef,
                         dut.x_l_q12_12, dut.y_l_q12_12, dut.x_r_q12_12, dut.y_r_q12_12);
            end

            if (!printed_first_nonzero_left && out_pixel_valid_left && (out_pixel_left != 0)) begin
                printed_first_nonzero_left <= 1'b1;
                $display("[spotcheck][LEFT_NONZERO] t=%0t xy=(%0d,%0d) uvw=(%0d,%0d,%0d) xy_in=(%0d,%0d) int=(%0d,%0d)->(%0d,%0d) dxy=(%0d,%0d) p=%0d,%0d,%0d,%0d out=%0d",
                         $time, out_x, out_y,
                         dut.u_l_qcoef, dut.v_l_qcoef, dut.w_l_qcoef,
                         dut.x_l_q12_12, dut.y_l_q12_12,
                         dut.x1_l, dut.y1_l, dut.x2_l, dut.y2_l,
                         dut.dx_l, dut.dy_l,
                         dut.pix_l00, dut.pix_l10, dut.pix_l01, dut.pix_l11,
                         out_pixel_left);
            end

            if (!printed_first_nonzero_right && out_pixel_valid_right && (out_pixel_right != 0)) begin
                printed_first_nonzero_right <= 1'b1;
                $display("[spotcheck][RIGHT_NONZERO] t=%0t xy=(%0d,%0d) uvw=(%0d,%0d,%0d) xy_in=(%0d,%0d) int=(%0d,%0d)->(%0d,%0d) dxy=(%0d,%0d) p=%0d,%0d,%0d,%0d out=%0d",
                         $time, out_x, out_y,
                         dut.u_r_qcoef, dut.v_r_qcoef, dut.w_r_qcoef,
                         dut.x_r_q12_12, dut.y_r_q12_12,
                         dut.x1_r, dut.y1_r, dut.x2_r, dut.y2_r,
                         dut.dx_r, dut.dy_r,
                         dut.pix_r00, dut.pix_r10, dut.pix_r01, dut.pix_r11,
                         out_pixel_right);
            end

            if (!printed_first_frame_end && out_eof) begin
                printed_first_frame_end <= 1'b1;
                $display("[spotcheck][FRAME_END] t=%0t xy=(%0d,%0d) frame_in=%0d frame_out=%0d",
                         $time, out_x, out_y, frame_in_count, frame_out_count);
            end

            if (!printed_second_frame_start && (total_out_pixels != 0) && out_sof) begin
                printed_second_frame_start <= 1'b1;
                $display("[spotcheck][FRAME2_START] t=%0t xy=(%0d,%0d) frame_in=%0d frame_out=%0d",
                         $time, out_x, out_y, frame_in_count, frame_out_count);
            end
        end
    end

    always @(posedge clk) begin
        if (rst_n && dut.in_fire && (in_sof !== (dut.wr_addr == 0))) begin
            $display("[tb_yaw][SOFERR] cycle=%0d wr_addr=%0d wr_bank=%0d in_sof=%0d",
                     cycle_count, dut.wr_addr, dut.wr_bank, in_sof);
        end
        if (rst_n && dut.in_fire && (in_eol !== (dut.wr_x == IMG_W - 1))) begin
            $display("[tb_yaw][EOLERR] cycle=%0d wr_x=%0d wr_y=%0d in_eol=%0d",
                     cycle_count, dut.wr_x, dut.wr_y, in_eol);
        end
    end

    function automatic int abs_diff(input int a, input int b);
        int d;
        begin
            d = a - b;
            if (d < 0) d = -d;
            return d;
        end
    endfunction

    function automatic int calc_gap_len(input int next_idx, input int total_px, input int gap_mode);
        int frame_idx;
        int frame_pix;
        int x;
        int y;
        begin
            calc_gap_len = 0;
            if ((next_idx > 0) && (next_idx < total_px)) begin
                frame_idx = next_idx / IMG_PIX;
                frame_pix = next_idx % IMG_PIX;
                x = frame_pix % IMG_W;
                y = frame_pix / IMG_W;

                case (gap_mode)
                    1: begin
                        if ((x == 0) && (y != 0) && ((y % 61) == 0)) begin
                            calc_gap_len = 2;
                        end else if ((frame_pix % 257) == 0) begin
                            calc_gap_len = 1;
                        end
                    end
                    2: begin
                        if ((frame_pix == 0) && (frame_idx != 0)) begin
                            calc_gap_len = 7;
                        end else if ((x == IMG_W - 1) && ((y % 17) == 0)) begin
                            calc_gap_len = 5;
                        end else if (((x % 193) == 0) && ((y % 29) == 0)) begin
                            calc_gap_len = 1;
                        end
                    end
                    3: begin
                        if ((frame_pix == 0) && (frame_idx != 0)) begin
                            calc_gap_len = 11;
                        end else if ((x == 0) && (y != 0) && ((y % 47) == 0)) begin
                            calc_gap_len = 13;
                        end else if ((frame_pix % 4096) == 0) begin
                            calc_gap_len = 3;
                        end else if ((x == IMG_W / 2) && ((y % 31) == 0)) begin
                            calc_gap_len = 2;
                        end
                    end
                    default: begin
                        calc_gap_len = 0;
                    end
                endcase
            end
        end
    endfunction

    task automatic load_default_coeffs();
        begin
            cfg_left_h11  <= LEFT_H11_QCOEF;
            cfg_left_h12  <= LEFT_H12_QCOEF;
            cfg_left_h13  <= LEFT_H13_QCOEF;
            cfg_left_h21  <= LEFT_H21_QCOEF;
            cfg_left_h22  <= LEFT_H22_QCOEF;
            cfg_left_h23  <= LEFT_H23_QCOEF;
            cfg_left_h31  <= LEFT_H31_QCOEF;
            cfg_left_h32  <= LEFT_H32_QCOEF;
            cfg_left_h33  <= LEFT_H33_QCOEF;
            cfg_right_h11 <= RIGHT_H11_QCOEF;
            cfg_right_h12 <= RIGHT_H12_QCOEF;
            cfg_right_h13 <= RIGHT_H13_QCOEF;
            cfg_right_h21 <= RIGHT_H21_QCOEF;
            cfg_right_h22 <= RIGHT_H22_QCOEF;
            cfg_right_h23 <= RIGHT_H23_QCOEF;
            cfg_right_h31 <= RIGHT_H31_QCOEF;
            cfg_right_h32 <= RIGHT_H32_QCOEF;
            cfg_right_h33 <= RIGHT_H33_QCOEF;
        end
    endtask

    task automatic apply_reset();
        begin
            rst_n <= 1'b0;
            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_eol <= 1'b0;
            in_pixel <= '0;
            cfg_load <= 1'b0;
            load_default_coeffs();
            repeat (8) @(posedge clk);
            rst_n <= 1'b1;
            repeat (2) @(posedge clk);
            cfg_load <= 1'b1;
            @(posedge clk);
            cfg_load <= 1'b0;
            repeat (6) @(posedge clk);
        end
    endtask

    task automatic load_case_files(input string case_name);
        string base;
        begin
            base = $sformatf("sim/data_yaw/tests/%s", case_name);
            $display("[tb_yaw] loading vectors: %s", base);
            $readmemh({base, "/stimulus_frame.mem"}, stim_mem);
            $readmemh({base, "/golden_left.mem"}, gold_left_mem);
            $readmemh({base, "/golden_right.mem"}, gold_right_mem);
            $readmemh({base, "/mask_left.mem"}, mask_left_mem);
            $readmemh({base, "/mask_right.mem"}, mask_right_mem);
        end
    endtask

    task automatic drive_idle_cycles(input int cycles_i);
        begin
            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_eol <= 1'b0;
            in_pixel <= '0;
            repeat (cycles_i) @(posedge clk);
        end
    endtask

    task automatic start_run(input string name_i, input int frames_i);
        begin
            if (py_dump_fd != 0) begin
                $fclose(py_dump_fd);
                py_dump_fd = 0;
            end
            run_name = name_i;
            expected_frames = frames_i;
            observed_frames = 0;
            exp_idx = 0;
            total_out_pixels = 0;
            err_print_count = 0;
            seq_err_count = 0;
            marker_err_count = 0;
            err_pixel_left = 0;
            err_pixel_right = 0;
            mask_mismatch_left = 0;
            mask_mismatch_right = 0;
            max_err_left = 0;
            max_err_right = 0;
            abs_err_sum_left = 0;
            abs_err_sum_right = 0;
            valid_px_left = 0;
            valid_px_right = 0;
            printed_first_start = 0;
            printed_first_invalid = 0;
            printed_first_nonzero_left = 0;
            printed_first_nonzero_right = 0;
            printed_first_frame_end = 0;
            printed_second_frame_start = 0;
            run_done = 0;
            run_active = 1;
            if (py_dump_en) begin
                py_dump_file = {py_dump_base, "_", name_i, ".csv"};
                py_dump_fd = $fopen(py_dump_file, "w");
                if (py_dump_fd == 0) begin
                    $fatal(1, "[tb_yaw] failed to open python dump file: %s", py_dump_file);
                end
                $fdisplay(py_dump_fd, "idx,x,y,sof,eol,eof,left_valid,left_pixel,right_valid,right_pixel");
                $fflush(py_dump_fd);
            end
        end
    endtask

    task automatic stop_run_and_report(input bit is_continuous);
        real mean_err_left;
        real mean_err_right;
        longint unsigned expected_out_pixels;
        bit run_pass;
        begin
            expected_out_pixels = expected_frames * IMG_PIX;
            mean_err_left = (valid_px_left == 0) ? 0.0 : (1.0 * abs_err_sum_left / valid_px_left);
            mean_err_right = (valid_px_right == 0) ? 0.0 : (1.0 * abs_err_sum_right / valid_px_right);

            run_pass = 1'b1;
            if (total_out_pixels != expected_out_pixels) run_pass = 1'b0;
            if (err_pixel_left != 0) run_pass = 1'b0;
            if (err_pixel_right != 0) run_pass = 1'b0;
            if (mask_mismatch_left != 0) run_pass = 1'b0;
            if (mask_mismatch_right != 0) run_pass = 1'b0;
            if (seq_err_count != 0) run_pass = 1'b0;
            if (marker_err_count != 0) run_pass = 1'b0;
            if (in_sof_error) run_pass = 1'b0;
            if (in_eol_error) run_pass = 1'b0;

            $display("------------------------------------------------------------");
            $display("[tb_yaw] case=%s mode=%s", run_name, (is_continuous ? "continuous" : "single"));
            $display("[tb_yaw] total_out_pixels=%0d expected=%0d observed_frames=%0d expected_frames=%0d",
                     total_out_pixels, expected_out_pixels, observed_frames, expected_frames);
            $display("[tb_yaw] left  max_err=%0d mean_err=%0f err_pixels=%0d valid_pixels=%0d mask_mismatch=%0d",
                     max_err_left, mean_err_left, err_pixel_left, valid_px_left, mask_mismatch_left);
            $display("[tb_yaw] right max_err=%0d mean_err=%0f err_pixels=%0d valid_pixels=%0d mask_mismatch=%0d",
                     max_err_right, mean_err_right, err_pixel_right, valid_px_right, mask_mismatch_right);
            $display("[tb_yaw] sequence_errors=%0d marker_errors=%0d in_sof_error=%0d in_eol_error=%0d",
                     seq_err_count, marker_err_count, in_sof_error, in_eol_error);
            $display("------------------------------------------------------------");

            $fdisplay(summary_fd,
                      "case=%s mode=%s total_out=%0d expected_out=%0d frames=%0d/%0d max_err_left=%0d mean_err_left=%0f err_left=%0d valid_left=%0d mask_mis_left=%0d max_err_right=%0d mean_err_right=%0f err_right=%0d valid_right=%0d mask_mis_right=%0d seq_err=%0d marker_err=%0d in_sof_error=%0d in_eol_error=%0d pass=%0d",
                      run_name, (is_continuous ? "continuous" : "single"),
                      total_out_pixels, expected_out_pixels, observed_frames, expected_frames,
                      max_err_left, mean_err_left, err_pixel_left, valid_px_left, mask_mismatch_left,
                      max_err_right, mean_err_right, err_pixel_right, valid_px_right, mask_mismatch_right,
                      seq_err_count, marker_err_count, in_sof_error, in_eol_error, run_pass);
            $fflush(summary_fd);

            if (run_pass) begin
                pass_cases = pass_cases + 1;
            end else begin
                fail_cases = fail_cases + 1;
            end
            if (py_dump_fd != 0) begin
                $fclose(py_dump_fd);
                py_dump_fd = 0;
            end
            run_active = 0;
        end
    endtask

    task automatic send_frames_back_to_back(input int frames_i);
        int idx;
        int total_px;
        int frame_pix;
        begin
            idx = 0;
            total_px = frames_i * IMG_PIX;
            frame_pix = 0;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_eol <= 1'b0;
            in_pixel <= stim_mem[0];
            while (idx < total_px) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    frame_pix = idx % IMG_PIX;
                    if (idx < total_px) begin
                        in_valid <= 1'b1;
                        in_sof <= (frame_pix == 0);
                        in_eol <= ((frame_pix % IMG_W) == (IMG_W - 1));
                        in_pixel <= stim_mem[frame_pix];
                    end else begin
                        in_valid <= 1'b0;
                        in_sof <= 1'b0;
                        in_eol <= 1'b0;
                        in_pixel <= '0;
                    end
                end
            end
        end
    endtask

    task automatic send_frames_with_gap_mode(input int frames_i, input int gap_mode);
        int idx;
        int total_px;
        int gap_left;
        int frame_pix;
        begin
            idx = 0;
            total_px = frames_i * IMG_PIX;
            gap_left = 0;
            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_eol <= 1'b0;
            in_pixel <= '0;

            while (idx < total_px) begin
                if (gap_left > 0) begin
                    in_valid <= 1'b0;
                    in_sof <= 1'b0;
                    in_eol <= 1'b0;
                    in_pixel <= '0;
                    @(posedge clk);
                    gap_left = gap_left - 1;
                end else begin
                    frame_pix = idx % IMG_PIX;
                    in_valid <= 1'b1;
                    in_sof <= (frame_pix == 0);
                    in_eol <= ((frame_pix % IMG_W) == (IMG_W - 1));
                    in_pixel <= stim_mem[frame_pix];
                    @(posedge clk);
                    if (in_ready) begin
                        idx = idx + 1;
                        gap_left = calc_gap_len(idx, total_px, gap_mode);
                    end
                end
            end

            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_eol <= 1'b0;
            in_pixel <= '0;
        end
    endtask

    task automatic send_partial_frame(input int pixels_i);
        int idx;
        begin
            idx = 0;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_eol <= 1'b0;
            in_pixel <= stim_mem[0];
            while (idx < pixels_i) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    if (idx < pixels_i) begin
                        in_valid <= 1'b1;
                        in_sof <= 1'b0;
                        in_eol <= ((idx % IMG_W) == (IMG_W - 1));
                        in_pixel <= stim_mem[idx];
                    end else begin
                        in_valid <= 1'b0;
                        in_sof <= 1'b0;
                        in_eol <= 1'b0;
                        in_pixel <= '0;
                    end
                end
            end
        end
    endtask

    task automatic send_protocol_glitch_stream(input int pixels_i, input int sof_glitch_idx, input int bad_eol_idx);
        int idx;
        begin
            idx = 0;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_eol <= 1'b0;
            in_pixel <= stim_mem[0];
            while (idx < pixels_i) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    if (idx < pixels_i) begin
                        in_valid <= 1'b1;
                        in_sof <= (idx == sof_glitch_idx);
                        in_eol <= ((idx % IMG_W) == (IMG_W - 1)) || (idx == bad_eol_idx);
                        in_pixel <= stim_mem[idx];
                    end else begin
                        in_valid <= 1'b0;
                        in_sof <= 1'b0;
                        in_eol <= 1'b0;
                        in_pixel <= '0;
                    end
                end
            end
        end
    endtask

    task automatic run_negative_protocol_glitch();
        bit detected;
        int sof_glitch_idx;
        int bad_eol_idx;
        begin
            sof_glitch_idx = (IMG_W * 19) + 73;
            bad_eol_idx = (IMG_W * 23) + 91;
            load_case_files("S20_stress_combo");
            apply_reset();
            send_protocol_glitch_stream(bad_eol_idx + 64, sof_glitch_idx, bad_eol_idx);
            drive_idle_cycles(16);
            detected = in_sof_error || in_eol_error;

            $display("------------------------------------------------------------");
            $display("[tb_yaw] case=T24_protocol_glitch_negative mode=negative detected=%0d", detected);
            $display("------------------------------------------------------------");
            $fdisplay(summary_fd,
                      "case=T24_protocol_glitch_negative mode=negative detected=%0d expected_detect=1 pass=%0d",
                      detected, detected);
            $fflush(summary_fd);

            if (detected) begin
                pass_cases = pass_cases + 1;
            end else begin
                fail_cases = fail_cases + 1;
            end

            apply_reset();
        end
    endtask

    task automatic wait_run_done(input longint unsigned timeout_cycles);
        longint unsigned waited;
        begin
            waited = 0;
            while (!run_done && (waited < timeout_cycles)) begin
                @(posedge clk);
                waited = waited + 1'b1;
            end
            if (!run_done) begin
                $fatal(1, "[tb_yaw] timeout waiting for run completion: %s", run_name);
            end
        end
    endtask

    always_ff @(posedge clk) begin
        int exp_x;
        int exp_y;
        int exp_left;
        int exp_right;
        int act_left;
        int act_right;
        int d_left;
        int d_right;
        bit exp_m_left;
        bit exp_m_right;
        bit exp_sof;
        bit exp_eol;
        bit exp_eof;

        if (!rst_n) begin
            run_done <= 1'b0;
        end else if (run_active && out_valid) begin
            total_out_pixels <= total_out_pixels + 1'b1;

            if (py_dump_fd != 0) begin
                $fdisplay(py_dump_fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
                          exp_idx, out_x, out_y, out_sof, out_eol, out_eof,
                          out_pixel_valid_left, out_pixel_left,
                          out_pixel_valid_right, out_pixel_right);
            end

            exp_x = exp_idx % IMG_W;
            exp_y = exp_idx / IMG_W;
            exp_sof = (exp_idx == 0);
            exp_eol = (exp_x == IMG_W - 1);
            exp_eof = (exp_idx == IMG_PIX - 1);

            if ((out_x !== exp_x[XY_W-1:0]) || (out_y !== exp_y[XY_W-1:0])) begin
                seq_err_count <= seq_err_count + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb_yaw][SEQERR] run=%s idx=%0d exp_xy=(%0d,%0d) got_xy=(%0d,%0d)",
                             run_name, exp_idx, exp_x, exp_y, out_x, out_y);
                    err_print_count <= err_print_count + 1;
                end
            end

            if ((out_sof !== exp_sof) || (out_eol !== exp_eol) || (out_eof !== exp_eof)) begin
                marker_err_count <= marker_err_count + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb_yaw][MARKERR] run=%s idx=%0d exp_sof/eol/eof=%0d/%0d/%0d got=%0d/%0d/%0d",
                             run_name, exp_idx, exp_sof, exp_eol, exp_eof, out_sof, out_eol, out_eof);
                    err_print_count <= err_print_count + 1;
                end
            end

            exp_m_left = mask_left_mem[exp_idx][0];
            exp_m_right = mask_right_mem[exp_idx][0];
            exp_left = gold_left_mem[exp_idx];
            exp_right = gold_right_mem[exp_idx];
            act_left = out_pixel_left;
            act_right = out_pixel_right;

            if (out_pixel_valid_left !== exp_m_left) begin
                mask_mismatch_left <= mask_mismatch_left + 1;
                err_pixel_left <= err_pixel_left + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb_yaw][MASKERR][L] run=%s idx=%0d exp_mask=%0d got=%0d",
                             run_name, exp_idx, exp_m_left, out_pixel_valid_left);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (out_pixel_valid_right !== exp_m_right) begin
                mask_mismatch_right <= mask_mismatch_right + 1;
                err_pixel_right <= err_pixel_right + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb_yaw][MASKERR][R] run=%s idx=%0d exp_mask=%0d got=%0d",
                             run_name, exp_idx, exp_m_right, out_pixel_valid_right);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (exp_m_left) begin
                valid_px_left <= valid_px_left + 1'b1;
                d_left = abs_diff(act_left, exp_left);
                abs_err_sum_left <= abs_err_sum_left + d_left;
                if (d_left > max_err_left) max_err_left <= d_left;
                if (d_left > 1) begin
                    err_pixel_left <= err_pixel_left + 1;
                    if (err_print_count < MAX_ERR_PRINT) begin
                        $display("[tb_yaw][PIXERR][L] run=%s idx=%0d exp=%0d got=%0d diff=%0d",
                                 run_name, exp_idx, exp_left, act_left, d_left);
                        err_print_count <= err_print_count + 1;
                    end
                end
            end else if (act_left != 0) begin
                err_pixel_left <= err_pixel_left + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb_yaw][BORDERERR][L] run=%s idx=%0d exp_mask=0 got_pix=%0d",
                             run_name, exp_idx, act_left);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (exp_m_right) begin
                valid_px_right <= valid_px_right + 1'b1;
                d_right = abs_diff(act_right, exp_right);
                abs_err_sum_right <= abs_err_sum_right + d_right;
                if (d_right > max_err_right) max_err_right <= d_right;
                if (d_right > 1) begin
                    err_pixel_right <= err_pixel_right + 1;
                    if (err_print_count < MAX_ERR_PRINT) begin
                        $display("[tb_yaw][PIXERR][R] run=%s idx=%0d exp=%0d got=%0d diff=%0d",
                                 run_name, exp_idx, exp_right, act_right, d_right);
                        err_print_count <= err_print_count + 1;
                    end
                end
            end else if (act_right != 0) begin
                err_pixel_right <= err_pixel_right + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb_yaw][BORDERERR][R] run=%s idx=%0d exp_mask=0 got_pix=%0d",
                             run_name, exp_idx, act_right);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (exp_idx == IMG_PIX - 1) begin
                exp_idx <= 0;
                observed_frames <= observed_frames + 1;
                if (observed_frames + 1 == expected_frames) begin
                    run_done <= 1'b1;
                end
            end else begin
                exp_idx <= exp_idx + 1;
            end
        end
    end

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        in_valid = 1'b0;
        in_sof = 1'b0;
        in_eol = 1'b0;
        in_pixel = '0;
        cfg_load = 1'b0;
        load_default_coeffs();
        run_active = 1'b0;
        run_done = 1'b0;
        pass_cases = 0;
        fail_cases = 0;
        py_dump_fd = 0;
        py_dump_base = "";
        py_dump_file = "";
        py_dump_en = 1'b0;
        cycle_count = 0;
        first_input_cycle = -1;
        first_output_cycle = -1;
        case_filter = "";
        only_continuous = 1'b0;
        spotcheck_en = 1'b0;

        void'($value$plusargs("CASE=%s", case_filter));
        if ($test$plusargs("ONLY_CONT")) begin
            only_continuous = 1'b1;
        end
        if ($test$plusargs("SPOTCHECK")) begin
            spotcheck_en = 1'b1;
        end
        if ($value$plusargs("PY_DUMP=%s", py_dump_base)) begin
            py_dump_en = 1'b1;
        end

        case_names[0]  = "A01_zero";
        case_names[1]  = "A02_const255";
        case_names[2]  = "A03_grad_h";
        case_names[3]  = "A04_grad_v";
        case_names[4]  = "A05_ramp2d";
        case_names[5]  = "B06_corner_hotspots";
        case_names[6]  = "B07_center_impulse";
        case_names[7]  = "B08_hline";
        case_names[8]  = "B09_vline";
        case_names[9]  = "B10_last_row";
        case_names[10] = "B11_last_col";
        case_names[11] = "B12_border_clamp";
        case_names[12] = "C13_checkerboard";
        case_names[13] = "C14_stripe_1px";
        case_names[14] = "C15_stripe_2px";
        case_names[15] = "C16_sparse_grid";
        case_names[16] = "D17_random_seed11";
        case_names[17] = "D18_random_seed29";
        case_names[18] = "D19_random_seed47";
        case_names[19] = "S20_stress_combo";
        case_names[20] = "REF_mixed_composite";

        summary_fd = $fopen("sim/logs/tb_yaw_summary.log", "w");
        if (summary_fd == 0) begin
            $fatal(1, "[tb_yaw] failed to open sim/logs/tb_yaw_summary.log");
        end
        $fdisplay(summary_fd, "tb_yaw_warp_top summary");
        $fdisplay(summary_fd, "IMG_W=%0d IMG_H=%0d", IMG_W, IMG_H);
        $fflush(summary_fd);

        for (int i = 0; i < NUM_CASES; i++) begin
            if (!only_continuous &&
                ((case_filter == "") || (case_filter == case_names[i]))) begin
                load_case_files(case_names[i]);
                apply_reset();
                start_run(case_names[i], 1);
                fork
                    send_frames_back_to_back(1);
                join
                wait_run_done((IMG_PIX * 6) + 20000);
                stop_run_and_report(1'b0);
            end
        end

        if ((case_filter == "") || (case_filter == "E20_E24_continuous_stream")) begin
            load_case_files("REF_mixed_composite");
            apply_reset();
            start_run("E20_E24_continuous_stream", CONTINUOUS_FRAMES);
            fork
                send_frames_back_to_back(CONTINUOUS_FRAMES);
            join
            wait_run_done((IMG_PIX * (CONTINUOUS_FRAMES + 7)) + 50000);
            stop_run_and_report(1'b1);
        end

        if ((case_filter == "") || (case_filter == "T21_gap_single_stress")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            start_run("T21_gap_single_stress", 1);
            fork
                send_frames_with_gap_mode(1, 1);
            join
            wait_run_done((IMG_PIX * 8) + 100000);
            stop_run_and_report(1'b0);
        end

        if ((case_filter == "") || (case_filter == "T22_gap4_stress")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            start_run("T22_gap4_stress", STRESS_GAP_FRAMES);
            fork
                send_frames_with_gap_mode(STRESS_GAP_FRAMES, 2);
            join
            wait_run_done((IMG_PIX * (STRESS_GAP_FRAMES + 10)) + 250000);
            stop_run_and_report(1'b1);
        end

        if ((case_filter == "") || (case_filter == "T23_gap8_long_bubble_stress")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            start_run("T23_gap8_long_bubble_stress", STRESS_LONG_FRAMES);
            fork
                send_frames_with_gap_mode(STRESS_LONG_FRAMES, 3);
            join
            wait_run_done((IMG_PIX * (STRESS_LONG_FRAMES + 18)) + 500000);
            stop_run_and_report(1'b1);
        end

        if ((case_filter == "") || (case_filter == "T24_protocol_glitch_negative")) begin
            run_negative_protocol_glitch();
        end

        if ((case_filter == "") || (case_filter == "T25_reset_recovery_ref")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            send_partial_frame((IMG_W * 37) + 211);
            drive_idle_cycles(12);
            apply_reset();

            load_case_files("REF_mixed_composite");
            start_run("T25_reset_recovery_ref", 1);
            fork
                send_frames_back_to_back(1);
            join
            wait_run_done((IMG_PIX * 8) + 100000);
            stop_run_and_report(1'b0);
        end

        if ((first_input_cycle >= 0) && (first_output_cycle >= 0)) begin
            $display("[tb_yaw] first_pixel_latency_cycles=%0d", first_output_cycle - first_input_cycle);
            $fdisplay(summary_fd, "first_pixel_latency_cycles=%0d", first_output_cycle - first_input_cycle);
        end else begin
            $display("[tb_yaw] first_pixel_latency_cycles=NA");
            $fdisplay(summary_fd, "first_pixel_latency_cycles=NA");
        end

        $display("[tb_yaw] pass_cases=%0d fail_cases=%0d", pass_cases, fail_cases);
        $fdisplay(summary_fd, "pass_cases=%0d fail_cases=%0d", pass_cases, fail_cases);
        $fclose(summary_fd);

        if (fail_cases != 0) begin
            $fatal(1, "[tb_yaw] FAILED with %0d failing case(s)", fail_cases);
        end
        $display("[tb_yaw] PASS all cases");
        $finish;
    end

endmodule
