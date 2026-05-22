// `timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/04/2025 12:36:59 AM
// Design Name: 
// Module Name: fifo_output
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


module memory_dual_port #(
        parameter WIDTH, // bandwidth
        parameter SIZE, 
        parameter LOGSIZE
    )(
        input [WIDTH-1:0] data_in,
        output logic [WIDTH-1:0] data_out,
        input [LOGSIZE-1:0] write_addr, read_addr,
        input clk, wr_en
    );
    logic [SIZE-1:0][WIDTH-1:0] mem;
    always_ff @(posedge clk) begin
        if (wr_en && (read_addr == write_addr)) begin
            data_out <= data_in;
        end else begin
            data_out <= mem[read_addr];
        end
        if (wr_en) begin
            mem[write_addr] <= data_in;
        end
    end
endmodule


module head_logic #(
        parameter SIZE, 
        parameter LOGSIZE // DEPTH
    )(
    input logic clk, wr_en, reset,
    output logic [LOGSIZE-1:0] wr_addr
);
    always_ff @(posedge clk) begin
        if(reset == 1) begin
            wr_addr <= 0;
        end
        else if (wr_en == 1) begin
            wr_addr <= wr_addr + 1;
        end
    end
endmodule

module tail_logic #(
        parameter SIZE, 
        parameter LOGSIZE // DEPTH
    )(
    input logic clk, rd_en, reset,
    output logic [LOGSIZE-1:0] rd_addr
);
    logic [LOGSIZE-1:0] tail;
    always_ff @(posedge clk) begin
        if(reset == 1) begin
            tail <= '0;
        end
        else if (rd_en == 1) begin
            tail <= tail + 1;
        end
    end

    always_comb begin
        if(rd_en == 1) begin
            rd_addr = tail + 1;
        end else begin
            rd_addr = tail;
        end
    end

endmodule

module capacity_logic #(
        parameter SIZE,
        parameter LOGSIZE // Capacity
    )(
    input logic clk, rd_en, wr_en, reset,
    output logic [LOGSIZE:0] capacity
);

    always_ff @(posedge clk) begin
        if (reset) begin
            capacity <= '0;
        end else begin
            unique case ({wr_en, rd_en})
                2'b10: capacity <= capacity + 1; // write only
                2'b01: capacity <= capacity - 1; // read only
            default: ;
        endcase
        end
    end
    
endmodule

module fifo_out #(
        parameter WIDTH, // bandwidth
        parameter DEPTH
    )(
        input clk, reset,
        // input AXI port
        input [WIDTH-1:0] IN_AXIS_TDATA, // *pipeline
        input logic IN_AXIS_TVALID, // *pipeline
        output logic IN_AXIS_TREADY, // *pipeline
        // output AXI port
        output [WIDTH-1:0] OUT_AXIS_TDATA,
        output logic OUT_AXIS_TVALID,
        input logic OUT_AXIS_TREADY
    );
    localparam LOGSIZE = $clog2(DEPTH); // DEPTH
    logic wr_en, rd_en;
    logic [LOGSIZE-1:0] wr_addr, rd_addr;
    logic [LOGSIZE:0] capacity;
    
    assign wr_en = IN_AXIS_TVALID & IN_AXIS_TREADY;
    assign rd_en = OUT_AXIS_TVALID & OUT_AXIS_TREADY;
    always_comb begin
        // Ready/valid handshake: accept writes until the FIFO reaches DEPTH entries.
        if (capacity != '0)
            OUT_AXIS_TVALID = 1;
        else   
            OUT_AXIS_TVALID = 0;
        if (capacity != DEPTH)
            IN_AXIS_TREADY = 1;
        else
            IN_AXIS_TREADY = 0;
    end
    
    memory_dual_port #(.WIDTH(WIDTH), .SIZE(DEPTH), .LOGSIZE(LOGSIZE)) mem_i (
    .data_in (IN_AXIS_TDATA),
    .data_out (OUT_AXIS_TDATA),
    .write_addr (wr_addr),
    .read_addr (rd_addr),
    .wr_en (wr_en),
    .clk (clk)
    ); 
    
    head_logic #(.SIZE(DEPTH), .LOGSIZE(LOGSIZE)) hd_i (
    .clk (clk),
    .reset (reset),
    .wr_en (wr_en),
    .wr_addr (wr_addr)
    );
    
    tail_logic #(.SIZE(DEPTH), .LOGSIZE(LOGSIZE)) tl_i(
    .clk (clk),
    .reset (reset),
    .rd_en (rd_en),
    .rd_addr (rd_addr)
    );
    
    capacity_logic #(.SIZE(DEPTH), .LOGSIZE(LOGSIZE)) cap_i (
    .clk (clk),
    .reset (reset),
    .wr_en (wr_en),
    .rd_en (rd_en),
    .capacity (capacity)
    );
    
endmodule

