`timescale 1ns/1ps
module mac_unit
    #(parameter [3:0] ALUOP_MUL = 4'b0110,
      parameter [3:0] ALUOP_ADD = 4'b0100)
     (input wire signed[31:0] op1, //inter
      input wire signed[31:0] op2, //weight
      input wire signed [31:0] op3,  //bias
      output wire signed [31:0] total_result,
      output wire zero_mul,
      output wire zero_add,
      output wire ovf_mul,
      output wire ovf_add);

      wire signed [31:0] mul_result; //Output of first ALU going to the second

      alu U1 (.zero(zero_mul), .ovf(ovf_mul), .result(mul_result), .op1(op1), .op2(op2), .alu_op(ALUOP_MUL)); //First ALU for multiplication inter*weight
      alu U2 (.zero(zero_add), .ovf(ovf_add), .result(total_result), .op1(mul_result), .op2(op3), .alu_op(ALUOP_ADD)); //Second ALU for addition (inter*weight + bias)


endmodule 
