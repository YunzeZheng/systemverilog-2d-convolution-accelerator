// `timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 09/28/2025 11:52:21 AM
// Design Name: 
// Module Name: mac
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


module mac_pipe #(
    parameter INW,
    parameter OUTW
)(
    input  logic signed [INW-1:0]   input0, input1, init_value,
    output logic signed [OUTW-1:0]  out,
    input  logic                    clk, reset, init_acc, input_valid
);

    logic signed [2*INW-1:0] mult_result_pipe;
    logic input_valid_pipe;
  
    always_ff @(posedge clk) begin
        if (reset) begin
            mult_result_pipe <= '0;
            input_valid_pipe <= 1'b0;
        end else begin
            input_valid_pipe <= input_valid;
            if (input_valid) begin
                mult_result_pipe <= input0 * input1;
            end
        end
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            out <= '0;
        end else if (init_acc) begin
            out <= init_value;
        end else if (input_valid_pipe) begin
            out <= out + mult_result_pipe;
        end
    end

endmodule
