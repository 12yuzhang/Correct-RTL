module line_buffer_bank #(
    parameter IMG_W = 1280,
    parameter LINEBUF_LINES = 64,
    parameter PIX_W = 16,
    parameter ADDR_W = 17
) (
    input                 clk,
    input                 wr_en,
    input  [ADDR_W-1:0]   wr_addr,
    input  [PIX_W-1:0]    wr_data,
    input                 rd_en,
    input  [ADDR_W-1:0]   rd_addr0,
    input  [ADDR_W-1:0]   rd_addr1,
    input  [ADDR_W-1:0]   rd_addr2,
    input  [ADDR_W-1:0]   rd_addr3,
    input  [ADDR_W-1:0]   rd_addr4,
    input  [ADDR_W-1:0]   rd_addr5,
    input  [ADDR_W-1:0]   rd_addr6,
    input  [ADDR_W-1:0]   rd_addr7,
    output [PIX_W-1:0]    rd_data0,
    output [PIX_W-1:0]    rd_data1,
    output [PIX_W-1:0]    rd_data2,
    output [PIX_W-1:0]    rd_data3,
    output [PIX_W-1:0]    rd_data4,
    output [PIX_W-1:0]    rd_data5,
    output [PIX_W-1:0]    rd_data6,
    output [PIX_W-1:0]    rd_data7
);

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port0 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr0),
        .rd_data(rd_data0)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port1 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr1),
        .rd_data(rd_data1)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port2 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr2),
        .rd_data(rd_data2)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port3 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr3),
        .rd_data(rd_data3)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port4 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr4),
        .rd_data(rd_data4)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port5 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr5),
        .rd_data(rd_data5)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port6 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr6),
        .rd_data(rd_data6)
    );

    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W)
    ) u_port7 (
        .clk(clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr7),
        .rd_data(rd_data7)
    );

endmodule
