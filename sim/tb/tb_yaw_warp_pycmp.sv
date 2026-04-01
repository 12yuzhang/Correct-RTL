`timescale 1ns/1ps

module tb_yaw_warp_pycmp;

    localparam int IMG_W = 1280;
    localparam int IMG_H = 1024;
    localparam int IMG_PIX = IMG_W * IMG_H;
    localparam int PIX_W = 16;
    localparam int XY_W = 12;
    localparam int COEFF_W = 32;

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

    logic [PIX_W-1:0] stim_mem [0:IMG_PIX-1];

    string case_name;
    string py_out_path;
    integer py_fd;
    longint unsigned out_count;
    longint unsigned cycle_count;
    longint signed first_input_cycle;
    longint signed first_output_cycle;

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

    task automatic load_case_files(input string case_i);
        string base;
        begin
            base = $sformatf("sim/data_yaw/tests/%s", case_i);
            $display("[tb_yaw_pycmp] loading stimulus: %s", base);
            $readmemh({base, "/stimulus_frame.mem"}, stim_mem);
        end
    endtask

    task automatic send_one_frame();
        int idx;
        begin
            idx = 0;
            in_valid <= 1'b1;
            in_sof <= 1'b1;
            in_eol <= 1'b0;
            in_pixel <= stim_mem[0];
            while (idx < IMG_PIX) begin
                @(posedge clk);
                if (in_ready) begin
                    idx = idx + 1;
                    if (idx < IMG_PIX) begin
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

    task automatic wait_output_done(input longint unsigned timeout_cycles);
        longint unsigned waited;
        begin
            waited = 0;
            while ((out_count < IMG_PIX) && (waited < timeout_cycles)) begin
                @(posedge clk);
                waited = waited + 1'b1;
            end
            if (out_count != IMG_PIX) begin
                $fatal(1, "[tb_yaw_pycmp] timeout waiting outputs: got=%0d exp=%0d", out_count, IMG_PIX);
            end
        end
    endtask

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
            out_count <= 0;
        end else if (out_valid) begin
            if (py_fd != 0) begin
                $fdisplay(py_fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
                          out_count, out_x, out_y, out_sof, out_eol, out_eof,
                          out_pixel_valid_left, out_pixel_left,
                          out_pixel_valid_right, out_pixel_right);
            end
            out_count <= out_count + 1'b1;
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
        py_fd = 0;
        out_count = 0;
        cycle_count = 0;
        first_input_cycle = -1;
        first_output_cycle = -1;
        case_name = "REF_mixed_composite";
        py_out_path = "sim/logs/yaw_pycmp_output.csv";

        void'($value$plusargs("CASE=%s", case_name));
        void'($value$plusargs("PY_OUT=%s", py_out_path));

        py_fd = $fopen(py_out_path, "w");
        if (py_fd == 0) begin
            $fatal(1, "[tb_yaw_pycmp] failed to open output dump: %s", py_out_path);
        end
        $fdisplay(py_fd, "idx,x,y,sof,eol,eof,left_valid,left_pixel,right_valid,right_pixel");
        $fflush(py_fd);

        load_case_files(case_name);
        apply_reset();

        fork
            send_one_frame();
        join

        wait_output_done((IMG_PIX * 6) + 20000);
        repeat (16) @(posedge clk);

        $display("[tb_yaw_pycmp] case=%s out_count=%0d in_sof_error=%0d in_eol_error=%0d",
                 case_name, out_count, in_sof_error, in_eol_error);
        if ((first_input_cycle >= 0) && (first_output_cycle >= 0)) begin
            $display("[tb_yaw_pycmp] first_pixel_latency_cycles=%0d",
                     first_output_cycle - first_input_cycle);
        end

        if (py_fd != 0) begin
            $fclose(py_fd);
        end

        if (in_sof_error || in_eol_error) begin
            $fatal(1, "[tb_yaw_pycmp] protocol error detected");
        end

        $display("[tb_yaw_pycmp] PASS dump complete");
        $finish;
    end

endmodule
