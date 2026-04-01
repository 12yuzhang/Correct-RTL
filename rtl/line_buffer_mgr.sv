module line_buffer_mgr #(
    parameter int IMG_W = 1280,
    parameter int PIX_W = 16,
    parameter int LINEBUF_LINES = 64,
    parameter int XY_W = 12,
    parameter int LINE_MOD_W = $clog2(LINEBUF_LINES),
    parameter int ADDR_W = $clog2(IMG_W * LINEBUF_LINES),
    parameter int CHUNK_DEPTH = 2048
) (
    input  logic                 clk,
    input  logic                 wr_en,
    input  logic                 wr_bank,
    input  logic [XY_W-1:0]      wr_x,
    input  logic [LINE_MOD_W-1:0] wr_line_mod,
    input  logic [PIX_W-1:0]     wr_data,
    input  logic                 rd_en,
    input  logic                 rd_bank,
    input  logic [ADDR_W-1:0]    rd_addr_p00,
    input  logic [ADDR_W-1:0]    rd_addr_p10,
    input  logic [ADDR_W-1:0]    rd_addr_p01,
    input  logic [ADDR_W-1:0]    rd_addr_p11,
    input  logic [ADDR_W-1:0]    rd_addr_n00,
    input  logic [ADDR_W-1:0]    rd_addr_n10,
    input  logic [ADDR_W-1:0]    rd_addr_n01,
    input  logic [ADDR_W-1:0]    rd_addr_n11,
    output logic [PIX_W-1:0]     rd_data_p00,
    output logic [PIX_W-1:0]     rd_data_p10,
    output logic [PIX_W-1:0]     rd_data_p01,
    output logic [PIX_W-1:0]     rd_data_p11,
    output logic [PIX_W-1:0]     rd_data_n00,
    output logic [PIX_W-1:0]     rd_data_n10,
    output logic [PIX_W-1:0]     rd_data_n01,
    output logic [PIX_W-1:0]     rd_data_n11
);

    logic [ADDR_W-1:0] wr_addr_local;
    logic              rd_bank_q;

    logic [PIX_W-1:0] bank0_p00;
    logic [PIX_W-1:0] bank0_p10;
    logic [PIX_W-1:0] bank0_p01;
    logic [PIX_W-1:0] bank0_p11;
    logic [PIX_W-1:0] bank0_n00;
    logic [PIX_W-1:0] bank0_n10;
    logic [PIX_W-1:0] bank0_n01;
    logic [PIX_W-1:0] bank0_n11;

    logic [PIX_W-1:0] bank1_p00;
    logic [PIX_W-1:0] bank1_p10;
    logic [PIX_W-1:0] bank1_p01;
    logic [PIX_W-1:0] bank1_p11;
    logic [PIX_W-1:0] bank1_n00;
    logic [PIX_W-1:0] bank1_n10;
    logic [PIX_W-1:0] bank1_n01;
    logic [PIX_W-1:0] bank1_n11;

    always_comb begin
        wr_addr_local = (wr_line_mod * IMG_W) + wr_x;
    end

    line_buffer_bank #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
    ) u_bank0 (
        .clk(clk),
        .wr_en(wr_en && (wr_bank == 1'b0)),
        .wr_addr(wr_addr_local),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr0(rd_addr_p00),
        .rd_addr1(rd_addr_p10),
        .rd_addr2(rd_addr_p01),
        .rd_addr3(rd_addr_p11),
        .rd_addr4(rd_addr_n00),
        .rd_addr5(rd_addr_n10),
        .rd_addr6(rd_addr_n01),
        .rd_addr7(rd_addr_n11),
        .rd_data0(bank0_p00),
        .rd_data1(bank0_p10),
        .rd_data2(bank0_p01),
        .rd_data3(bank0_p11),
        .rd_data4(bank0_n00),
        .rd_data5(bank0_n10),
        .rd_data6(bank0_n01),
        .rd_data7(bank0_n11)
    );

    line_buffer_bank #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
    ) u_bank1 (
        .clk(clk),
        .wr_en(wr_en && (wr_bank == 1'b1)),
        .wr_addr(wr_addr_local),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr0(rd_addr_p00),
        .rd_addr1(rd_addr_p10),
        .rd_addr2(rd_addr_p01),
        .rd_addr3(rd_addr_p11),
        .rd_addr4(rd_addr_n00),
        .rd_addr5(rd_addr_n10),
        .rd_addr6(rd_addr_n01),
        .rd_addr7(rd_addr_n11),
        .rd_data0(bank1_p00),
        .rd_data1(bank1_p10),
        .rd_data2(bank1_p01),
        .rd_data3(bank1_p11),
        .rd_data4(bank1_n00),
        .rd_data5(bank1_n10),
        .rd_data6(bank1_n01),
        .rd_data7(bank1_n11)
    );

    always_ff @(posedge clk) begin
        if (rd_en) begin
            rd_bank_q <= rd_bank;
        end
    end

    always_comb begin
        if (rd_bank_q == 1'b0) begin
            rd_data_p00 = bank0_p00;
            rd_data_p10 = bank0_p10;
            rd_data_p01 = bank0_p01;
            rd_data_p11 = bank0_p11;
            rd_data_n00 = bank0_n00;
            rd_data_n10 = bank0_n10;
            rd_data_n01 = bank0_n01;
            rd_data_n11 = bank0_n11;
        end else begin
            rd_data_p00 = bank1_p00;
            rd_data_p10 = bank1_p10;
            rd_data_p01 = bank1_p01;
            rd_data_p11 = bank1_p11;
            rd_data_n00 = bank1_n00;
            rd_data_n10 = bank1_n10;
            rd_data_n01 = bank1_n01;
            rd_data_n11 = bank1_n11;
        end
    end

endmodule
