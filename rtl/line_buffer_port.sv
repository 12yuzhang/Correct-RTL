module line_buffer_port #(
    parameter int IMG_W = 1280,
    parameter int LINEBUF_LINES = 64,
    parameter int PIX_W = 16,
    parameter int ADDR_W = $clog2(IMG_W * LINEBUF_LINES),
    parameter int CHUNK_DEPTH = 2048
) (
    input  logic              clk,
    input  logic              wr_en,
    input  logic [ADDR_W-1:0] wr_addr,
    input  logic [PIX_W-1:0]  wr_data,
    input  logic              rd_en,
    input  logic [ADDR_W-1:0] rd_addr,
    output logic [PIX_W-1:0]  rd_data
);

    localparam int DEPTH = IMG_W * LINEBUF_LINES;
    localparam int NUM_CHUNKS = (DEPTH + CHUNK_DEPTH - 1) / CHUNK_DEPTH;
    localparam int CHUNK_ADDR_W = $clog2(CHUNK_DEPTH);
    localparam int CHUNK_SEL_W = (NUM_CHUNKS <= 1) ? 1 : $clog2(NUM_CHUNKS);
    localparam bit CHUNK_DEPTH_IS_POW2 = (CHUNK_DEPTH > 0) && ((CHUNK_DEPTH & (CHUNK_DEPTH - 1)) == 0);

    logic [CHUNK_SEL_W-1:0] wr_chunk;
    logic [CHUNK_ADDR_W-1:0] wr_off;
    logic [CHUNK_SEL_W-1:0] rd_chunk;
    logic [CHUNK_ADDR_W-1:0] rd_off;
    logic [CHUNK_SEL_W-1:0] rd_chunk_q;
    logic                    rd_addr_valid_q;

    logic [PIX_W-1:0] chunk_rd_data [0:NUM_CHUNKS-1];

    // Keep the address split as pure bit slicing so the front-end sees a
    // BRAM-style bank select + row offset instead of div/mod operators.
    assign wr_chunk = wr_addr[ADDR_W-1:CHUNK_ADDR_W];
    assign wr_off   = wr_addr[CHUNK_ADDR_W-1:0];
    assign rd_chunk = rd_addr[ADDR_W-1:CHUNK_ADDR_W];
    assign rd_off   = rd_addr[CHUNK_ADDR_W-1:0];

    initial begin
        if (!CHUNK_DEPTH_IS_POW2) begin
            $error("line_buffer_port requires CHUNK_DEPTH to be a power of two, got %0d", CHUNK_DEPTH);
        end
    end

    genvar g_chunk;
    generate
        for (g_chunk = 0; g_chunk < NUM_CHUNKS; g_chunk++) begin : gen_chunk
            (* ram_style = "block" *) logic [PIX_W-1:0] mem [0:CHUNK_DEPTH-1];

            always_ff @(posedge clk) begin
                if (wr_en && (wr_addr < DEPTH) && (wr_chunk == g_chunk[CHUNK_SEL_W-1:0])) begin
                    mem[wr_off] <= wr_data;
                end

                if (rd_en && (rd_addr < DEPTH) && (rd_chunk == g_chunk[CHUNK_SEL_W-1:0])) begin
                    chunk_rd_data[g_chunk] <= mem[rd_off];
                end
            end
        end
    endgenerate

    always_ff @(posedge clk) begin
        if (rd_en) begin
            rd_chunk_q      <= rd_chunk;
            rd_addr_valid_q <= (rd_addr < DEPTH);
        end
    end

    always_comb begin
        rd_data = '0;
        if (rd_addr_valid_q) begin
            rd_data = chunk_rd_data[rd_chunk_q];
        end
    end

endmodule
