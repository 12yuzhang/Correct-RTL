`timescale 1ns/1ps

module tb_rot2d_top;

    localparam int IMG_W = 1280;
    localparam int IMG_H = 1024;
    localparam int IMG_PIX = IMG_W * IMG_H;
    localparam int PIX_W = 16;
    localparam int NUM_CASES = 21;
    localparam int CONTINUOUS_FRAMES = 4;
    localparam int STRESS_GAP_FRAMES = 4;
    localparam int STRESS_LONG_FRAMES = 8;
    localparam int MAX_ERR_PRINT = 32;

    logic clk;
    logic rst_n;

    logic in_valid;
    logic in_sof;
    logic [PIX_W-1:0] in_pixel;
    logic in_ready;

    logic out_valid;
    logic out_frame_start;
    logic out_frame_end;
    logic [11:0] out_x;
    logic [11:0] out_y;
    logic [PIX_W-1:0] out_pixel_p2;
    logic [PIX_W-1:0] out_pixel_n2;
    logic out_pixel_valid_p2;
    logic out_pixel_valid_n2;
    logic in_sof_error;
    logic busy;
    logic [31:0] frame_in_count;
    logic [31:0] frame_out_count;

    logic [PIX_W-1:0] stim_mem   [0:IMG_PIX-1];
    logic [PIX_W-1:0] gold_p_mem [0:IMG_PIX-1];
    logic [PIX_W-1:0] gold_n_mem [0:IMG_PIX-1];
    logic [0:0]       mask_p_mem [0:IMG_PIX-1];
    logic [0:0]       mask_n_mem [0:IMG_PIX-1];

    string case_names [0:NUM_CASES-1];
    string run_name;
    string case_filter;

    bit only_continuous;
    bit run_active;
    bit run_done;
    int expected_frames;
    int observed_frames;
    int exp_idx;
    longint unsigned total_out_pixels;

    int err_print_count;
    int seq_err_count;

    int err_pixel_p;
    int err_pixel_n;
    int mask_mismatch_p;
    int mask_mismatch_n;
    int max_err_p;
    int max_err_n;
    longint unsigned abs_err_sum_p;
    longint unsigned abs_err_sum_n;
    longint unsigned valid_px_p;
    longint unsigned valid_px_n;

    int pass_cases;
    int fail_cases;
    int summary_fd;

    longint signed first_input_cycle;
    longint signed first_output_cycle;
    longint unsigned cycle_count;

    rot2d_top #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .PIX_W(PIX_W),
        .LINEBUF_LINES(64)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_sof(in_sof),
        .in_pixel(in_pixel),
        .in_ready(in_ready),
        .out_valid(out_valid),
        .out_frame_start(out_frame_start),
        .out_frame_end(out_frame_end),
        .out_x(out_x),
        .out_y(out_y),
        .out_pixel_p2(out_pixel_p2),
        .out_pixel_n2(out_pixel_n2),
        .out_pixel_valid_p2(out_pixel_valid_p2),
        .out_pixel_valid_n2(out_pixel_valid_n2),
        .in_sof_error(in_sof_error),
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
        if (rst_n && dut.in_fire && (in_sof !== (dut.wr_addr == 0))) begin
            $display("[tb][SOFERR] cycle=%0d wr_addr=%0d wr_bank=%0d bank_ready=%b proc_active=%0d in_sof=%0d",
                     cycle_count, dut.wr_addr, dut.wr_bank, dut.bank_ready, dut.proc_active, in_sof);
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

    task automatic apply_reset();
        begin
            rst_n <= 1'b0;
            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_pixel <= '0;
            repeat (8) @(posedge clk);
            rst_n <= 1'b1;
            repeat (8) @(posedge clk);
        end
    endtask

    task automatic load_case_files(input string case_name);
        string base;
        begin
            base = $sformatf("sim/data/tests/%s", case_name);
            $display("[tb] loading vectors: %s", base);
            $readmemh({base, "/stimulus_frame.mem"}, stim_mem);
            $readmemh({base, "/golden_p2deg.mem"}, gold_p_mem);
            $readmemh({base, "/golden_n2deg.mem"}, gold_n_mem);
            $readmemh({base, "/mask_p2deg.mem"}, mask_p_mem);
            $readmemh({base, "/mask_n2deg.mem"}, mask_n_mem);
        end
    endtask

    task automatic drive_idle_cycles(input int cycles_i);
        begin
            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_pixel <= '0;
            repeat (cycles_i) @(posedge clk);
        end
    endtask

    task automatic start_run(input string name_i, input int frames_i);
        begin
            run_name = name_i;
            expected_frames = frames_i;
            observed_frames = 0;
            exp_idx = 0;
            total_out_pixels = 0;
            err_print_count = 0;
            seq_err_count = 0;

            err_pixel_p = 0;
            err_pixel_n = 0;
            mask_mismatch_p = 0;
            mask_mismatch_n = 0;
            max_err_p = 0;
            max_err_n = 0;
            abs_err_sum_p = 0;
            abs_err_sum_n = 0;
            valid_px_p = 0;
            valid_px_n = 0;

            run_done = 0;
            run_active = 1;
        end
    endtask

    task automatic stop_run_and_report(input bit is_continuous);
        real mean_err_p;
        real mean_err_n;
        longint unsigned expected_out_pixels;
        bit run_pass;
        begin
            expected_out_pixels = expected_frames * IMG_PIX;
            mean_err_p = (valid_px_p == 0) ? 0.0 : (1.0 * abs_err_sum_p / valid_px_p);
            mean_err_n = (valid_px_n == 0) ? 0.0 : (1.0 * abs_err_sum_n / valid_px_n);

            run_pass = 1'b1;
            if (total_out_pixels != expected_out_pixels) run_pass = 1'b0;
            if (err_pixel_p != 0) run_pass = 1'b0;
            if (err_pixel_n != 0) run_pass = 1'b0;
            if (mask_mismatch_p != 0) run_pass = 1'b0;
            if (mask_mismatch_n != 0) run_pass = 1'b0;
            if (seq_err_count != 0) run_pass = 1'b0;
            if (in_sof_error) run_pass = 1'b0;

            $display("------------------------------------------------------------");
            $display("[tb] case=%s mode=%s", run_name, (is_continuous ? "continuous" : "single"));
            $display("[tb] total_out_pixels=%0d expected=%0d observed_frames=%0d expected_frames=%0d",
                     total_out_pixels, expected_out_pixels, observed_frames, expected_frames);
            $display("[tb] +2deg max_err=%0d mean_err=%0f err_pixels=%0d valid_pixels=%0d mask_mismatch=%0d",
                     max_err_p, mean_err_p, err_pixel_p, valid_px_p, mask_mismatch_p);
            $display("[tb] -2deg max_err=%0d mean_err=%0f err_pixels=%0d valid_pixels=%0d mask_mismatch=%0d",
                     max_err_n, mean_err_n, err_pixel_n, valid_px_n, mask_mismatch_n);
            $display("[tb] sequence_errors=%0d in_sof_error=%0d", seq_err_count, in_sof_error);
            $display("------------------------------------------------------------");

            $fdisplay(summary_fd,
                      "case=%s mode=%s total_out=%0d expected_out=%0d frames=%0d/%0d max_err_p=%0d mean_err_p=%0f err_p=%0d valid_p=%0d mask_mis_p=%0d max_err_n=%0d mean_err_n=%0f err_n=%0d valid_n=%0d mask_mis_n=%0d seq_err=%0d in_sof_error=%0d pass=%0d",
                      run_name, (is_continuous ? "continuous" : "single"),
                      total_out_pixels, expected_out_pixels, observed_frames, expected_frames,
                      max_err_p, mean_err_p, err_pixel_p, valid_px_p, mask_mismatch_p,
                      max_err_n, mean_err_n, err_pixel_n, valid_px_n, mask_mismatch_n,
                      seq_err_count, in_sof_error, run_pass);
            $fflush(summary_fd);

            if (run_pass) begin
                pass_cases = pass_cases + 1;
            end else begin
                fail_cases = fail_cases + 1;
            end
            run_active = 0;
        end
    endtask

    task automatic send_frames_back_to_back(input int frames_i);
        int idx;
        int total_px;
        begin
            idx = 0;
            total_px = frames_i * IMG_PIX;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_pixel <= stim_mem[0];
            while (idx < total_px) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    if (idx < total_px) begin
                        in_valid <= 1'b1;
                        in_sof <= ((idx % IMG_PIX) == 0);
                        in_pixel <= stim_mem[idx % IMG_PIX];
                    end else begin
                        in_valid <= 1'b0;
                        in_sof <= 1'b0;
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
        begin
            idx = 0;
            total_px = frames_i * IMG_PIX;
            gap_left = 0;
            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_pixel <= '0;

            while (idx < total_px) begin
                if (gap_left > 0) begin
                    in_valid <= 1'b0;
                    in_sof <= 1'b0;
                    in_pixel <= '0;
                    @(posedge clk);
                    gap_left = gap_left - 1;
                end else begin
                    in_valid <= 1'b1;
                    in_sof <= ((idx % IMG_PIX) == 0);
                    in_pixel <= stim_mem[idx % IMG_PIX];
                    @(posedge clk);
                    if (in_ready) begin
                        idx = idx + 1;
                        gap_left = calc_gap_len(idx, total_px, gap_mode);
                    end
                end
            end

            in_valid <= 1'b0;
            in_sof <= 1'b0;
            in_pixel <= '0;
        end
    endtask

    task automatic send_partial_frame(input int pixels_i);
        int idx;
        begin
            idx = 0;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_pixel <= stim_mem[0];
            while (idx < pixels_i) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    if (idx < pixels_i) begin
                        in_valid <= 1'b1;
                        in_sof <= 1'b0;
                        in_pixel <= stim_mem[idx];
                    end else begin
                        in_valid <= 1'b0;
                        in_sof <= 1'b0;
                        in_pixel <= '0;
                    end
                end
            end
        end
    endtask

    task automatic send_sof_glitch_stream(input int pixels_i, input int glitch_idx);
        int idx;
        begin
            idx = 0;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_pixel <= stim_mem[0];
            while (idx < pixels_i) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    if (idx < pixels_i) begin
                        in_valid <= 1'b1;
                        in_sof <= (idx == glitch_idx);
                        in_pixel <= stim_mem[idx];
                    end else begin
                        in_valid <= 1'b0;
                        in_sof <= 1'b0;
                        in_pixel <= '0;
                    end
                end
            end
        end
    endtask

    task automatic run_negative_sof_glitch();
        bit detected;
        int glitch_idx;
        begin
            glitch_idx = (IMG_W * 37) + 91;
            load_case_files("S20_stress_combo");
            apply_reset();
            send_sof_glitch_stream(glitch_idx + 64, glitch_idx);
            drive_idle_cycles(16);
            detected = in_sof_error;

            $display("------------------------------------------------------------");
            $display("[tb] case=T24_sof_glitch_negative mode=negative detected=%0d", detected);
            $display("------------------------------------------------------------");
            $fdisplay(summary_fd,
                      "case=T24_sof_glitch_negative mode=negative detected=%0d expected_detect=1 pass=%0d",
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
                $fatal(1, "[tb] timeout waiting for run completion: %s", run_name);
            end
        end
    endtask

    always_ff @(posedge clk) begin
        int exp_x;
        int exp_y;
        int exp_p;
        int exp_n;
        int act_p;
        int act_n;
        int d_p;
        int d_n;
        bit exp_m_p;
        bit exp_m_n;

        if (!rst_n) begin
            run_done <= 1'b0;
        end else if (run_active && out_valid) begin
            total_out_pixels <= total_out_pixels + 1'b1;

            exp_x = exp_idx % IMG_W;
            exp_y = exp_idx / IMG_W;
            if ((out_x !== exp_x[11:0]) || (out_y !== exp_y[11:0])) begin
                seq_err_count <= seq_err_count + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb][SEQERR] run=%s idx=%0d exp_xy=(%0d,%0d) got_xy=(%0d,%0d)",
                             run_name, exp_idx, exp_x, exp_y, out_x, out_y);
                    err_print_count <= err_print_count + 1;
                end
            end

            exp_m_p = mask_p_mem[exp_idx][0];
            exp_m_n = mask_n_mem[exp_idx][0];
            exp_p = gold_p_mem[exp_idx];
            exp_n = gold_n_mem[exp_idx];
            act_p = out_pixel_p2;
            act_n = out_pixel_n2;

            if (out_pixel_valid_p2 !== exp_m_p) begin
                mask_mismatch_p <= mask_mismatch_p + 1;
                err_pixel_p <= err_pixel_p + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb][MASKERR][P] run=%s idx=%0d exp_mask=%0d got=%0d",
                             run_name, exp_idx, exp_m_p, out_pixel_valid_p2);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (out_pixel_valid_n2 !== exp_m_n) begin
                mask_mismatch_n <= mask_mismatch_n + 1;
                err_pixel_n <= err_pixel_n + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb][MASKERR][N] run=%s idx=%0d exp_mask=%0d got=%0d",
                             run_name, exp_idx, exp_m_n, out_pixel_valid_n2);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (exp_m_p) begin
                valid_px_p <= valid_px_p + 1'b1;
                d_p = abs_diff(act_p, exp_p);
                abs_err_sum_p <= abs_err_sum_p + d_p;
                if (d_p > max_err_p) max_err_p <= d_p;
                if (d_p > 1) begin
                    err_pixel_p <= err_pixel_p + 1;
                    if (err_print_count < MAX_ERR_PRINT) begin
                        $display("[tb][PIXERR][P] run=%s idx=%0d exp=%0d got=%0d diff=%0d",
                                 run_name, exp_idx, exp_p, act_p, d_p);
                        err_print_count <= err_print_count + 1;
                    end
                end
            end else if (act_p != 0) begin
                err_pixel_p <= err_pixel_p + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb][BORDERERR][P] run=%s idx=%0d exp_mask=0 got_pix=%0d",
                             run_name, exp_idx, act_p);
                    err_print_count <= err_print_count + 1;
                end
            end

            if (exp_m_n) begin
                valid_px_n <= valid_px_n + 1'b1;
                d_n = abs_diff(act_n, exp_n);
                abs_err_sum_n <= abs_err_sum_n + d_n;
                if (d_n > max_err_n) max_err_n <= d_n;
                if (d_n > 1) begin
                    err_pixel_n <= err_pixel_n + 1;
                    if (err_print_count < MAX_ERR_PRINT) begin
                        $display("[tb][PIXERR][N] run=%s idx=%0d exp=%0d got=%0d diff=%0d",
                                 run_name, exp_idx, exp_n, act_n, d_n);
                        err_print_count <= err_print_count + 1;
                    end
                end
            end else if (act_n != 0) begin
                err_pixel_n <= err_pixel_n + 1;
                if (err_print_count < MAX_ERR_PRINT) begin
                    $display("[tb][BORDERERR][N] run=%s idx=%0d exp_mask=0 got_pix=%0d",
                             run_name, exp_idx, act_n);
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
        in_pixel = '0;
        run_active = 1'b0;
        run_done = 1'b0;
        pass_cases = 0;
        fail_cases = 0;
        cycle_count = 0;
        first_input_cycle = -1;
        first_output_cycle = -1;
        case_filter = "";
        only_continuous = 1'b0;

        void'($value$plusargs("CASE=%s", case_filter));
        if ($test$plusargs("ONLY_CONT")) begin
            only_continuous = 1'b1;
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

        summary_fd = $fopen("sim/logs/tb_summary.log", "w");
        if (summary_fd == 0) begin
            $fatal(1, "[tb] failed to open sim/logs/tb_summary.log");
        end
        $fdisplay(summary_fd, "tb_rot2d_top summary");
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
                wait_run_done((IMG_PIX * 5) + 10000);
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
            wait_run_done((IMG_PIX * (CONTINUOUS_FRAMES + 6)) + 10000);
            stop_run_and_report(1'b1);
        end

        if ((case_filter == "") || (case_filter == "T21_gap_single_stress")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            start_run("T21_gap_single_stress", 1);
            fork
                send_frames_with_gap_mode(1, 1);
            join
            wait_run_done((IMG_PIX * 7) + 50000);
            stop_run_and_report(1'b0);
        end

        if ((case_filter == "") || (case_filter == "T22_gap4_stress")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            start_run("T22_gap4_stress", STRESS_GAP_FRAMES);
            fork
                send_frames_with_gap_mode(STRESS_GAP_FRAMES, 2);
            join
            wait_run_done((IMG_PIX * (STRESS_GAP_FRAMES + 10)) + 200000);
            stop_run_and_report(1'b1);
        end

        if ((case_filter == "") || (case_filter == "T23_gap8_long_bubble_stress")) begin
            load_case_files("S20_stress_combo");
            apply_reset();
            start_run("T23_gap8_long_bubble_stress", STRESS_LONG_FRAMES);
            fork
                send_frames_with_gap_mode(STRESS_LONG_FRAMES, 3);
            join
            wait_run_done((IMG_PIX * (STRESS_LONG_FRAMES + 18)) + 400000);
            stop_run_and_report(1'b1);
        end

        if ((case_filter == "") || (case_filter == "T24_sof_glitch_negative")) begin
            run_negative_sof_glitch();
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
            wait_run_done((IMG_PIX * 7) + 50000);
            stop_run_and_report(1'b0);
        end

        if ((first_input_cycle >= 0) && (first_output_cycle >= 0)) begin
            $display("[tb] first_pixel_latency_cycles=%0d", first_output_cycle - first_input_cycle);
            $fdisplay(summary_fd, "first_pixel_latency_cycles=%0d", first_output_cycle - first_input_cycle);
        end else begin
            $display("[tb] first_pixel_latency_cycles=NA");
            $fdisplay(summary_fd, "first_pixel_latency_cycles=NA");
        end

        $display("[tb] pass_cases=%0d fail_cases=%0d", pass_cases, fail_cases);
        $fdisplay(summary_fd, "pass_cases=%0d fail_cases=%0d", pass_cases, fail_cases);
        $fclose(summary_fd);

        if (fail_cases != 0) begin
            $fatal(1, "[tb] FAILED with %0d failing case(s)", fail_cases);
        end
        $display("[tb] PASS all cases");
        $finish;
    end

endmodule
