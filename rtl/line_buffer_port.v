module line_buffer_port #(
    parameter IMG_W = 1280,
    parameter LINEBUF_LINES = 64,
    parameter PIX_W = 8,
    parameter ADDR_W = 17
) (
    input                  clk,
    input                  wr_en,
    input  [ADDR_W-1:0]    wr_addr,
    input  [PIX_W-1:0]     wr_data,
    input                  rd_en,
    input  [ADDR_W-1:0]    rd_addr,
    output [PIX_W-1:0]     rd_data
);

    localparam DEPTH = IMG_W * LINEBUF_LINES;
    localparam CHUNK_ADDR_W = 11;
    localparam CHUNK_DEPTH = (1 << CHUNK_ADDR_W);
    localparam CHUNK_COUNT = (DEPTH + CHUNK_DEPTH - 1) / CHUNK_DEPTH;

    function integer clog2;
        input integer value;
        integer idx;
        begin
            value = value - 1;
            for (idx = 0; value > 0; idx = idx + 1) begin
                value = value >> 1;
            end
            clog2 = idx;
        end
    endfunction

    localparam CHUNK_SEL_W = (CHUNK_COUNT <= 1) ? 1 : clog2(CHUNK_COUNT);

`ifdef SIM_GENERIC_LINEBUF
    // Golden simulation path: keep the already-verified generic RAM model.
    reg [PIX_W-1:0] mem [0:DEPTH-1];
    reg [PIX_W-1:0] rd_data_r;

    always @(posedge clk) begin
        if (wr_en) begin
            mem[wr_addr] <= wr_data;
        end

        if (rd_en) begin
            rd_data_r <= mem[rd_addr];
        end
    end

    assign rd_data = rd_data_r;
`else
    // Procise synthesis path: explicitly build the deep 1W1R line buffer
    // from 36Kb single-write/single-read BRAM macros so the tool does not
    // spill most of the storage into distributed RAM.
    wire [CHUNK_SEL_W-1:0] wr_chunk_sel;
    wire [CHUNK_SEL_W-1:0] rd_chunk_sel;
    wire [CHUNK_ADDR_W-1:0] wr_addr_local;
    wire [CHUNK_ADDR_W-1:0] rd_addr_local;
    wire [CHUNK_COUNT*PIX_W-1:0] chunk_do_bus;

    reg [CHUNK_SEL_W-1:0] rd_chunk_q;
    reg [PIX_W-1:0] rd_data_mux;

    assign wr_chunk_sel = wr_addr[ADDR_W-1:CHUNK_ADDR_W];
    assign rd_chunk_sel = rd_addr[ADDR_W-1:CHUNK_ADDR_W];
    assign wr_addr_local = wr_addr[CHUNK_ADDR_W-1:0];
    assign rd_addr_local = rd_addr[CHUNK_ADDR_W-1:0];

    always @(posedge clk) begin
        if (rd_en) begin
            rd_chunk_q <= rd_chunk_sel;
        end
    end

    always @* begin
        rd_data_mux = {PIX_W{1'b0}};
        case (rd_chunk_q)
            0:  rd_data_mux = chunk_do_bus[(0*PIX_W) +: PIX_W];
            1:  rd_data_mux = chunk_do_bus[(1*PIX_W) +: PIX_W];
            2:  rd_data_mux = chunk_do_bus[(2*PIX_W) +: PIX_W];
            3:  rd_data_mux = chunk_do_bus[(3*PIX_W) +: PIX_W];
            4:  rd_data_mux = chunk_do_bus[(4*PIX_W) +: PIX_W];
            5:  rd_data_mux = chunk_do_bus[(5*PIX_W) +: PIX_W];
            6:  rd_data_mux = chunk_do_bus[(6*PIX_W) +: PIX_W];
            7:  rd_data_mux = chunk_do_bus[(7*PIX_W) +: PIX_W];
            8:  rd_data_mux = chunk_do_bus[(8*PIX_W) +: PIX_W];
            9:  rd_data_mux = chunk_do_bus[(9*PIX_W) +: PIX_W];
            10: rd_data_mux = chunk_do_bus[(10*PIX_W) +: PIX_W];
            11: rd_data_mux = chunk_do_bus[(11*PIX_W) +: PIX_W];
            12: rd_data_mux = chunk_do_bus[(12*PIX_W) +: PIX_W];
            13: rd_data_mux = chunk_do_bus[(13*PIX_W) +: PIX_W];
            14: rd_data_mux = chunk_do_bus[(14*PIX_W) +: PIX_W];
            15: rd_data_mux = chunk_do_bus[(15*PIX_W) +: PIX_W];
            16: rd_data_mux = chunk_do_bus[(16*PIX_W) +: PIX_W];
            17: rd_data_mux = chunk_do_bus[(17*PIX_W) +: PIX_W];
            18: rd_data_mux = chunk_do_bus[(18*PIX_W) +: PIX_W];
            19: rd_data_mux = chunk_do_bus[(19*PIX_W) +: PIX_W];
            20: rd_data_mux = chunk_do_bus[(20*PIX_W) +: PIX_W];
            21: rd_data_mux = chunk_do_bus[(21*PIX_W) +: PIX_W];
            22: rd_data_mux = chunk_do_bus[(22*PIX_W) +: PIX_W];
            23: rd_data_mux = chunk_do_bus[(23*PIX_W) +: PIX_W];
            24: rd_data_mux = chunk_do_bus[(24*PIX_W) +: PIX_W];
            25: rd_data_mux = chunk_do_bus[(25*PIX_W) +: PIX_W];
            26: rd_data_mux = chunk_do_bus[(26*PIX_W) +: PIX_W];
            27: rd_data_mux = chunk_do_bus[(27*PIX_W) +: PIX_W];
            28: rd_data_mux = chunk_do_bus[(28*PIX_W) +: PIX_W];
            29: rd_data_mux = chunk_do_bus[(29*PIX_W) +: PIX_W];
            30: rd_data_mux = chunk_do_bus[(30*PIX_W) +: PIX_W];
            31: rd_data_mux = chunk_do_bus[(31*PIX_W) +: PIX_W];
            32: rd_data_mux = chunk_do_bus[(32*PIX_W) +: PIX_W];
            33: rd_data_mux = chunk_do_bus[(33*PIX_W) +: PIX_W];
            34: rd_data_mux = chunk_do_bus[(34*PIX_W) +: PIX_W];
            35: rd_data_mux = chunk_do_bus[(35*PIX_W) +: PIX_W];
            36: rd_data_mux = chunk_do_bus[(36*PIX_W) +: PIX_W];
            37: rd_data_mux = chunk_do_bus[(37*PIX_W) +: PIX_W];
            38: rd_data_mux = chunk_do_bus[(38*PIX_W) +: PIX_W];
            39: rd_data_mux = chunk_do_bus[(39*PIX_W) +: PIX_W];
            default: rd_data_mux = {PIX_W{1'b0}};
        endcase
    end

    genvar chunk_g;
    generate
        for (chunk_g = 0; chunk_g < CHUNK_COUNT; chunk_g = chunk_g + 1) begin : g_bram_chunk
            localparam [CHUNK_SEL_W-1:0] CHUNK_ID = chunk_g;

            wire [PIX_W-1:0] chunk_do;
            wire             chunk_wr_sel;
            wire             chunk_rd_sel;
            wire [1:0]       chunk_we;
            wire [31:0]      chunk_do_word;
            wire [3:0]       chunk_do_parity;
            wire [15:0]      chunk_rdaddr_pattern;
            wire [15:0]      chunk_wraddr_pattern;
            wire [31:0]      chunk_di_pattern;
            wire [7:0]       chunk_webwe_pattern;

            assign chunk_wr_sel = wr_en && (wr_chunk_sel == CHUNK_ID);
            assign chunk_rd_sel = rd_en && (rd_chunk_sel == CHUNK_ID);
            assign chunk_we = chunk_wr_sel ? 2'b11 : 2'b00;
            assign chunk_rdaddr_pattern = {1'b1, rd_addr_local, 4'b1111};
            assign chunk_wraddr_pattern = {1'b1, wr_addr_local, 4'b1111};
            assign chunk_di_pattern = {{(32-PIX_W){1'b0}}, wr_data};
            assign chunk_webwe_pattern = {4{chunk_we}};
            assign chunk_do = chunk_do_word[PIX_W-1:0];

            RAMH36E1 #(
                .DOA_REG(0),
                .DOB_REG(0),
                .RAM_MODE("SDP"),
                .READ_WIDTH_A(18),
                .WRITE_WIDTH_B(18),
                .WRITE_MODE_A("READ_FIRST"),
                .WRITE_MODE_B("READ_FIRST"),
                .SIM_DEVICE("7SERIES")
            ) u_hram (
                .CASCADEOUTA(),
                .CASCADEOUTB(),
                .DBITERR(),
                .DOADO(chunk_do_word),
                .DOBDO(),
                .DOPADOP(chunk_do_parity),
                .DOPBDOP(),
                .ECCPARITY(),
                .RDADDRECC(),
                .SBITERR(),
                .ADDRARDADDR(chunk_rdaddr_pattern),
                .ADDRBWRADDR(chunk_wraddr_pattern),
                .CASCADEINA(1'b0),
                .CASCADEINB(1'b0),
                .CLKARDCLK(clk),
                .CLKBWRCLK(clk),
                .DIADI(32'h0000_0000),
                .DIBDI(chunk_di_pattern),
                .DIPADIP(4'b0000),
                .DIPBDIP(4'b0000),
                .ENARDEN(chunk_rd_sel),
                .ENBWREN(chunk_wr_sel),
                .INJECTDBITERR(1'b0),
                .INJECTSBITERR(1'b0),
                .REGCEAREGCE(1'b1),
                .REGCEB(1'b0),
                .RSTRAMARSTRAM(1'b0),
                .RSTRAMB(1'b0),
                .RSTREGARSTREG(1'b0),
                .RSTREGB(1'b0),
                .WEA(4'b0000),
                .WEBWE(chunk_webwe_pattern)
            );

            assign chunk_do_bus[(chunk_g*PIX_W) +: PIX_W] = chunk_do;
        end
    endgenerate

    assign rd_data = rd_data_mux;
`endif

endmodule
