module line_buffer_bank #(
    parameter int IMG_W = 1280,
    parameter int LINEBUF_LINES = 64,
    parameter int PIX_W = 16,
    parameter int ADDR_W = $clog2(IMG_W * LINEBUF_LINES),
    parameter int CHUNK_DEPTH = 2048
) (
    input  logic               clk,
    input  logic               wr_en,
    input  logic [ADDR_W-1:0]  wr_addr,
    input  logic [PIX_W-1:0]   wr_data,
    input  logic               rd_en,
    input  logic [ADDR_W-1:0]  rd_addr0,
    input  logic [ADDR_W-1:0]  rd_addr1,
    input  logic [ADDR_W-1:0]  rd_addr2,
    input  logic [ADDR_W-1:0]  rd_addr3,
    input  logic [ADDR_W-1:0]  rd_addr4,
    input  logic [ADDR_W-1:0]  rd_addr5,
    input  logic [ADDR_W-1:0]  rd_addr6,
    input  logic [ADDR_W-1:0]  rd_addr7,
    output logic [PIX_W-1:0]   rd_data0,
    output logic [PIX_W-1:0]   rd_data1,
    output logic [PIX_W-1:0]   rd_data2,
    output logic [PIX_W-1:0]   rd_data3,
    output logic [PIX_W-1:0]   rd_data4,
    output logic [PIX_W-1:0]   rd_data5,
    output logic [PIX_W-1:0]   rd_data6,
    output logic [PIX_W-1:0]   rd_data7
);

    // Each read port gets its own replicated 1W/1R memory. Internally the
    // store is chunked into BRAM-sized pieces so vendor tools can bind it to
    // block RAM instead of a single oversized inferred array.
    line_buffer_port #(
        .IMG_W(IMG_W),
        .LINEBUF_LINES(LINEBUF_LINES),
        .PIX_W(PIX_W),
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
        .ADDR_W(ADDR_W),
        .CHUNK_DEPTH(CHUNK_DEPTH)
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
