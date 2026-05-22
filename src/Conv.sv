// `timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2025 09:26:14 PM
// Design Name: 
// Module Name: Conv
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

module Conv #(
    parameter INW = 18,
    parameter R = 9,
    parameter C = 8,
    parameter MAXK = 5,
    localparam OUTW   = $clog2(MAXK*MAXK*(128'd1 << (2*INW-2)) + (1<<(INW-1)))+1,
    localparam K_BITS = $clog2(MAXK+1)
)(
    input clk,
    input reset,
    input  [INW-1:0]  INPUT_TDATA,
    input             INPUT_TVALID,
    input  [K_BITS:0] INPUT_TUSER,
    output            INPUT_TREADY,
    output [OUTW-1:0] OUTPUT_TDATA,
    output            OUTPUT_TVALID,
    input             OUTPUT_TREADY
);

    localparam X_ADDR_BITS = $clog2(R*C);
    localparam W_ADDR_BITS = $clog2(MAXK*MAXK);
    localparam R_BITS  = $clog2(R+1);
    localparam C_BITS  = $clog2(C+1);
    localparam IJ_BITS = $clog2(MAXK+1);

    // Signals from input_mems
    logic inputs_loaded;		// from input_mems to MAC
    logic compute_finished;		// from MAC to input_mems
    logic [K_BITS-1:0] K;		// from input_mems to MAC
    logic signed [INW-1:0] B;		// from input_mems to MAC

    // Addresses and data
    logic [X_ADDR_BITS-1:0] X_read_addr;	// from MAC to input_mems
    logic signed [INW-1:0]  X_data;		// input_mems to MAC
    logic [W_ADDR_BITS-1:0] W_read_addr;	// from MAC to input_mems
    logic signed [INW-1:0]  W_data;		// input_mems to MAC

    // Loop counters: r_curr,c_curr for output position; i,j for kernel position
    logic [R_BITS-1:0]  r_curr;
    logic [C_BITS-1:0]  c_curr;
    logic [IJ_BITS-1:0] i, j;

    // MAC control signals
    logic mac_input_valid;	// control signal showing MAC that input is valid
    logic mac_init_acc;		// control signal for MAC to start accumulating
    logic signed [INW-1:0] mac_init_value;	// initial bias value
    logic signed [OUTW-1:0] mac_out;		// MAC output

    // FIFO control
    logic fifo_in_tvalid;	// MAC unit to FIFO
    logic fifo_in_tready;	// FIFO to MAC unit

    // FSM states:
    // IDLE - waits for inputs_loaded == 1, reset stage
    // SET_ADDR - set memory address, wait 1 cycle for read latency
    // COMPUTE - feed data to MAC and into multiplier
    // MAC_PIPE_1 - wait for MAC pipeline stage 1 (multiplier to mult_q_reg)
    // MAC_PIPE_2 - wait for MAC pipeline stage 2 (mult_q_reg to accumulator and output), writes to FIFO
    // DONE - compute_finished set to true, state sent to IDLE for new test inputs
    typedef enum logic [2:0] {
        IDLE = 3'd0,
        SET_ADDR = 3'd1,
        COMPUTE = 3'd2,
        MAC_PIPE_1 = 3'd3,
        MAC_PIPE_2 = 3'd4,
        DONE = 3'd5
    } state_t;

    state_t state, next_state;

    // Counters for MAC operations and output pixels
    logic [$clog2(MAXK*MAXK+1)-1:0] mac_cnt;
    logic [$clog2(MAXK*MAXK+1)-1:0] K_sq;
    logic [$clog2((R-1)*(C-1)+1)-1:0] out_cnt;
    logic [$clog2((R-1)*(C-1)+1)-1:0] total_out;

    assign K_sq = K * K;	// total num of W matrix elements
    logic [R_BITS-1:0] Rout;
    logic [C_BITS-1:0] Cout;
    always_comb begin
	Rout = R - K + 1;
	Cout = C - K + 1;
    end 
    assign total_out = Rout * Cout;

    // Memory address computation -> X[r+i][c+j], W[i][j] in row-major order
    always_comb begin
        X_read_addr = (r_curr + i) * C + (c_curr + j);
        W_read_addr = i * K + j;
    end

    assign mac_init_value = B;

    // FSM combinational logic -> for control signals
    always_comb begin
        next_state = state;
        mac_input_valid = 1'b0;
        mac_init_acc = 1'b0;
        fifo_in_tvalid = 1'b0;
        compute_finished = 1'b0;

        case (state)
            IDLE: begin
                if (inputs_loaded) 	// if inputs loaded in input_mems, then set read addresses and compute
                    next_state = SET_ADDR;
            end

            SET_ADDR: begin
                next_state = COMPUTE;	// one cycle needed to set inital read addresses
            end

            COMPUTE: begin
                mac_input_valid = 1'b1;
                if (mac_cnt == 0)	// first MAC computation, initialize B
                    mac_init_acc = 1'b1;

                if (mac_cnt == K_sq - 1) // last multiply op. done for current output pixel
                    next_state = MAC_PIPE_1;
                else
                    next_state = SET_ADDR; // keep multiplying
            end

            MAC_PIPE_1: begin	// state when signal goes from multiplier to mult_q_reg in MAC
                next_state = MAC_PIPE_2;
            end

            MAC_PIPE_2: begin	// state when signal goes from mult_q_reg to output in MAC
                if (fifo_in_tready) begin
                    fifo_in_tvalid = 1'b1;
                    if (out_cnt == total_out - 1)
                        next_state = DONE;
                    else
                        next_state = SET_ADDR;
                end
            end

            DONE: begin
                compute_finished = 1'b1;
                next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

    // FSM sequential logic -> for counters
    always_ff @(posedge clk) begin
        if (reset) begin
            state   <= IDLE;
            r_curr  <= 0;
            c_curr  <= 0;
            i       <= 0;
            j       <= 0;
            mac_cnt <= 0;
            out_cnt <= 0;
        end else begin
            state <= next_state;

            case (state)
                IDLE: begin		// reset stage, all counters set to 0
                    r_curr  <= 0;
                    c_curr  <= 0;
                    i       <= 0;
                    j       <= 0;
                    mac_cnt <= 0;
                    out_cnt <= 0;
                end

                COMPUTE: begin
                    // Update kernel indices i,j
                    if (mac_cnt == K_sq - 1) begin
                        mac_cnt <= 0;
                        i <= 0;
                        j <= 0;
                    end else begin
                        mac_cnt <= mac_cnt + 1;
                        if (j == K - 1) begin
                            j <= 0;
                            i <= i + 1;
                        end else begin
                            j <= j + 1;
                        end
                    end
                end

                MAC_PIPE_2: begin
                    // Move to next output pixel
                    if (fifo_in_tready) begin
                        out_cnt <= out_cnt + 1;
                        if (c_curr == Cout - 1) begin
                            c_curr <= 0;
                            r_curr <= r_curr + 1;
                        end else begin
                            c_curr <= c_curr + 1;
                        end
                    end
                end

                default: ;
            endcase
        end
    end

    // Sub-modules
    input_mems #(
        .INW(INW), .R(R), .C(C), .MAXK(MAXK)
    ) u_input_mems (
        .clk(clk), .reset(reset),
        .AXIS_TDATA(INPUT_TDATA),
        .AXIS_TVALID(INPUT_TVALID),
        .AXIS_TUSER(INPUT_TUSER),
        .AXIS_TREADY(INPUT_TREADY),
        .inputs_loaded(inputs_loaded),
        .compute_finished(compute_finished),
        .K(K), .B(B),
        .X_read_addr(X_read_addr), .X_data(X_data),
        .W_read_addr(W_read_addr), .W_data(W_data)
    );

    mac_pipe #(.INW(INW), .OUTW(OUTW)) u_mac_pipe (
        .input0(X_data),
        .input1(W_data),
        .init_value(mac_init_value),
        .out(mac_out),
        .clk(clk),
        .reset(reset),
        .init_acc(mac_init_acc),
        .input_valid(mac_input_valid)
    );

    fifo_out #(.WIDTH(OUTW), .DEPTH(C-1)) u_fifo_out (
        .clk(clk), .reset(reset),
        .IN_AXIS_TDATA(mac_out),
        .IN_AXIS_TVALID(fifo_in_tvalid),
        .IN_AXIS_TREADY(fifo_in_tready),
        .OUT_AXIS_TDATA(OUTPUT_TDATA),
        .OUT_AXIS_TVALID(OUTPUT_TVALID),
        .OUT_AXIS_TREADY(OUTPUT_TREADY)
    );

endmodule