// `timescale 1ns/1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 10/10/2025 05:31:32 PM
// Design Name:
// Module Name: input_mems
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////


module memory #(  
        parameter WIDTH, SIZE,
        localparam LOGSIZE=$clog2(SIZE)
    )(
        input [WIDTH-1:0] data_in,
        output logic [WIDTH-1:0] data_out,
        input [LOGSIZE-1:0] addr,
        input clk, wr_en
    );
    logic [SIZE-1:0][WIDTH-1:0] mem;
   
    always_ff @(posedge clk) begin
        data_out <= mem[addr];
        if (wr_en)
            mem[addr] <= data_in;
    end
endmodule

///    input_mems #(INW, R, C, MAXK) dut(clk, reset, INPUT_TDATA, INPUT_TVALID, INPUT_TUSER, INPUT_TREADY, inputs_loaded, compute_finished, K, B, X_read_addr, X_data, W_read_addr, W_data);

module input_mems #(
        parameter INW = 10, // need to change for each case when synthesizing
        parameter R = 15,
        parameter C = 13,
        parameter MAXK = 7,
        parameter K_BITS = $clog2(MAXK+1),
        parameter X_ADDR_BITS = $clog2(R*C),
        parameter W_ADDR_BITS = $clog2(MAXK*MAXK)
    )(
        input clk, reset,
        input [INW-1:0] AXIS_TDATA,
        input logic AXIS_TVALID,
        input [K_BITS:0] AXIS_TUSER,
        output logic AXIS_TREADY,
        output logic inputs_loaded,
        input logic compute_finished,
        output [K_BITS-1:0] K,
        output logic signed [INW-1:0] B,
        input [X_ADDR_BITS-1:0] X_read_addr,
        output signed [INW-1:0]X_data,
        input [W_ADDR_BITS-1:0] W_read_addr,
        output signed [INW-1:0]W_data
    );
    typedef enum logic [2:0] { IDLE=3'd0, Input_W=3'd1, Input_B=3'd2, Input_X=3'd3, InputsLoaded=3'd4} state_t;
    state_t state, next_state;
    localparam int W_SIZE = MAXK*MAXK; // weight matrix
    localparam int X_SIZE = R*C; // row * cols
   
    wire new_W = AXIS_TUSER[0];         // [K_bit - 1: TUSER_K; 0: new_W]
    wire [K_BITS-1:0] TUSER_K = AXIS_TUSER[K_BITS:1];
    logic [K_BITS-1:0] K_reg;  // set up the K_reg
    assign K = K_reg;
    logic signed [INW-1:0] B_reg; // set up the B_reg
    assign B = B_reg;
   
    // memories value
    logic w_wr_en, x_wr_en;
    logic wr_en;
    logic w_full, b_full, x_full;
    logic [W_ADDR_BITS-1:0] w_wr_addr, w_addr_mux;
    logic [X_ADDR_BITS-1:0] x_wr_addr, x_addr_mux;
   
    always_comb begin
        if (state == InputsLoaded) begin // when there's complete x, w, k, b, read
            w_addr_mux = W_read_addr;
            x_addr_mux = X_read_addr;
        end else begin
            w_addr_mux = w_wr_addr; // else, write to memory
            x_addr_mux = x_wr_addr;
        end
    end
   
    memory #(.WIDTH(INW), .SIZE(MAXK*MAXK)) mem_w(
    .data_in (AXIS_TDATA),
    .data_out (W_data),
    .addr (w_addr_mux),
    .clk (clk),
    .wr_en (w_wr_en)
    );
   
    memory #(.WIDTH(INW), .SIZE(R*C)) mem_x(
    .data_in (AXIS_TDATA),
    .data_out (X_data),
    .addr (x_addr_mux),
    .clk (clk),
    .wr_en (x_wr_en)
    );
   
    assign wr_en = AXIS_TVALID && AXIS_TREADY; // write enable logic
   
    always_comb begin
        AXIS_TREADY = (state != IDLE) && (state != InputsLoaded);
        w_wr_en = 1'b0;
        x_wr_en = 1'b0;
            if (wr_en) begin
                case (state)
                    Input_W: w_wr_en = 1'b1;
                    Input_X: x_wr_en = 1'b1;
                default: ;
                endcase
            end
    end
     
     always_ff @(posedge clk or posedge reset) begin
        if(reset) begin
            state <= IDLE;
            inputs_loaded <= 1'b0;
            w_full <= 1'b0;
            b_full <= 1'b0;
            x_full <= 1'b0;
            K_reg <= '0;
            B_reg <= '0;
            w_wr_addr <= '0;
            x_wr_addr <= '0;
        end else begin
            case(state)
                IDLE: begin
                    inputs_loaded <= 1'b0;
                    if (AXIS_TVALID) begin
                        if (new_W) begin
                            K_reg <= TUSER_K;
                            w_wr_addr <= '0;
                            state <= Input_W;
                        end else begin
                            x_wr_addr <= '0;
                            state <= Input_X;
                        end
                    end
                end
                Input_W: begin
                    if(w_wr_en) begin
                        w_wr_addr <= w_wr_addr + 1'b1;
                        if (w_wr_addr >= (K_reg*K_reg)-1) begin
                            w_full <= 1'b1;
                            state <= Input_B;
                        end
                    end
                end
                Input_B: begin
                    if (wr_en) begin
                        B_reg <= AXIS_TDATA;
                        x_wr_addr <= '0;
                        b_full <= 1'b1;
                        state <= Input_X;
                    end
                end
                Input_X: begin
                    if (x_wr_en) begin
                        x_wr_addr <= x_wr_addr + 1'b1;
                        if (x_wr_addr >= X_SIZE-1) begin
                            x_full <= 1'b1;
                            inputs_loaded <= 1'b1;
                            state <= InputsLoaded;
                        end
                    end
                end
                InputsLoaded: begin
                    if (compute_finished) begin
                        inputs_loaded <= 1'b0;
                        w_full <= 1'b0;
                        b_full <= 1'b0;
                        x_full <= 1'b0;
                        w_wr_addr <= '0;
                        x_wr_addr <= '0;
                        state <= IDLE;
                    end
                end
                default: ;
            endcase
        end
     end
   

endmodule 