module border_mask_gen #(
    parameter IMG_W = 1280,
    parameter IMG_H = 1024,
    parameter COORD_W = 40,
    parameter COORD_FRAC = 12,
    parameter XY_W = 12
) (
    input  signed [COORD_W-1:0] x_q12_12,
    input  signed [COORD_W-1:0] y_q12_12,
    output reg                  pixel_valid,
    output reg [XY_W-1:0]       x1,
    output reg [XY_W-1:0]       y1,
    output reg [XY_W-1:0]       x2,
    output reg [XY_W-1:0]       y2,
    output reg [COORD_FRAC-1:0] dx,
    output reg [COORD_FRAC-1:0] dy
);

    localparam signed [COORD_W-1:0] X_MAX_Q = (IMG_W - 1) <<< COORD_FRAC;
    localparam signed [COORD_W-1:0] Y_MAX_Q = (IMG_H - 1) <<< COORD_FRAC;

    reg signed [COORD_W-1:0] x_floor_s;
    reg signed [COORD_W-1:0] y_floor_s;
    reg signed [COORD_W-1:0] x_clamp_s;
    reg signed [COORD_W-1:0] y_clamp_s;

    always @* begin
        pixel_valid = (x_q12_12 >= 0) && (y_q12_12 >= 0) &&
                      (x_q12_12 < X_MAX_Q) && (y_q12_12 < Y_MAX_Q);

        x_floor_s = x_q12_12 >>> COORD_FRAC;
        y_floor_s = y_q12_12 >>> COORD_FRAC;

        if (x_floor_s < 0) begin
            x_clamp_s = 0;
        end else if (x_floor_s > (IMG_W - 1)) begin
            x_clamp_s = IMG_W - 1;
        end else begin
            x_clamp_s = x_floor_s;
        end

        if (y_floor_s < 0) begin
            y_clamp_s = 0;
        end else if (y_floor_s > (IMG_H - 1)) begin
            y_clamp_s = IMG_H - 1;
        end else begin
            y_clamp_s = y_floor_s;
        end

        x1 = x_clamp_s[XY_W-1:0];
        y1 = y_clamp_s[XY_W-1:0];
        x2 = (x_clamp_s >= (IMG_W - 1)) ? (IMG_W - 1) : (x_clamp_s + 1'b1);
        y2 = (y_clamp_s >= (IMG_H - 1)) ? (IMG_H - 1) : (y_clamp_s + 1'b1);

        if (pixel_valid) begin
            dx = x_q12_12[COORD_FRAC-1:0];
            dy = y_q12_12[COORD_FRAC-1:0];
        end else begin
            dx = {COORD_FRAC{1'b0}};
            dy = {COORD_FRAC{1'b0}};
        end
    end

endmodule
