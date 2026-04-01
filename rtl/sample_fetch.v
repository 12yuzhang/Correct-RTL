module sample_fetch #(
    parameter IMG_W = 1280,
    parameter XY_W = 12,
    parameter ADDR_W = 17,
    parameter SLOT_W = 6
) (
    input  [XY_W-1:0] x1_p,
    input  [XY_W-1:0] y1_p,
    input  [XY_W-1:0] x2_p,
    input  [XY_W-1:0] y2_p,
    input  [XY_W-1:0] x1_n,
    input  [XY_W-1:0] y1_n,
    input  [XY_W-1:0] x2_n,
    input  [XY_W-1:0] y2_n,
    output reg [ADDR_W-1:0] addr_p00,
    output reg [ADDR_W-1:0] addr_p10,
    output reg [ADDR_W-1:0] addr_p01,
    output reg [ADDR_W-1:0] addr_p11,
    output reg [ADDR_W-1:0] addr_n00,
    output reg [ADDR_W-1:0] addr_n10,
    output reg [ADDR_W-1:0] addr_n01,
    output reg [ADDR_W-1:0] addr_n11
);

    function [ADDR_W-1:0] calc_addr;
        input [XY_W-1:0] x_i;
        input [XY_W-1:0] y_i;
        reg [SLOT_W-1:0] line_slot;
        reg [31:0] addr_tmp;
        begin
            line_slot = y_i[SLOT_W-1:0];
            addr_tmp = (line_slot * IMG_W) + x_i;
            calc_addr = addr_tmp[ADDR_W-1:0];
        end
    endfunction

    always @* begin
        addr_p00 = calc_addr(x1_p, y1_p);
        addr_p10 = calc_addr(x2_p, y1_p);
        addr_p01 = calc_addr(x1_p, y2_p);
        addr_p11 = calc_addr(x2_p, y2_p);

        addr_n00 = calc_addr(x1_n, y1_n);
        addr_n10 = calc_addr(x2_n, y1_n);
        addr_n01 = calc_addr(x1_n, y2_n);
        addr_n11 = calc_addr(x2_n, y2_n);
    end

endmodule
