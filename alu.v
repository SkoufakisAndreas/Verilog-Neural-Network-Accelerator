module alu 
  //Setting parameters for each alu_op input
  #(parameter [3:0] ALUOP_AND = 4'b1000,
    parameter [3:0] ALUOP_OR = 4'b1001,
    parameter [3:0] ALUOP_NOR = 4'b1010,
    parameter [3:0] ALUOP_NAND = 4'b1011,
    parameter [3:0] ALUOP_XOR = 4'b1100,
    parameter [3:0] ALUOP_ADD = 4'b0100,
    parameter [3:0] ALUOP_SUB = 4'b0101,
    parameter [3:0] ALUOP_MUL = 4'b0110,
    parameter [3:0] ALUOP_LRS = 4'b0000, //logical right shift
    parameter [3:0] ALUOP_LLS = 4'b0001, //logical left shift
    parameter [3:0] ALUOP_ARS = 4'b0010, //Arithmetical right shift
    parameter [3:0] ALUOP_ALS = 4'b0011) //Arithmetical left shift
   //Creating inputs and outputs 
  (output reg zero,
   output reg ovf,
   output  reg signed [31:0] result,
   input  wire signed [31:0] op1 ,
   input  wire signed [31:0] op2,
   input  wire [3:0] alu_op);
  
  reg [63:0] mul_ovf_check; //64 bit vector that will help to check for ovf in multiplication
  
  always @ (op1, op2, alu_op)
    begin
      
       mul_ovf_check = 64'b0;
      //To avoid latches initialize everything
       result = 32'b0;
       ovf = 1'b0;
       zero = 1'b0;
      
      case (alu_op)
        ALUOP_AND : result = op1 & op2; // AND
        
        ALUOP_OR : result = op1 | op2;  // OR
        
        ALUOP_NOR : result = ~(op1 | op2); // NOR
        
        ALUOP_NAND : result = ~(op1 & op2); //NAND
        
        ALUOP_XOR : result = op1 ^ op2; // XOR
        
        ALUOP_ADD : //ADDITION
          begin
            result = op1 + op2;
            //Oveflow check
            if((op1[31] == 1 && op2[31] == 1 && result[31] == 0) || //(-) + (-) = (+)
               (op1[31] == 0 && op2[31] == 0 && result[31] == 1))   //(+) + (+) = (-)
               ovf = 1;
          end
        
        ALUOP_SUB : //SUBTRACTION
          begin
            result = op1 - op2;
            //Overflow check
            if((op1[31] == 1 && op2[31] == 0 && result[31] == 0) || //(-) - (+) = (+)
               (op1[31] == 0 && op2[31] == 1 && result[31] == 1))   //(+) - (-) = (-)
               ovf = 1;
          end
        
        ALUOP_MUL : //MULTIPLICATION
          begin
             mul_ovf_check = op1 * op2;
            result = mul_ovf_check[31:0];//Take as result the 32 right bits
            if(mul_ovf_check[63:32] != {32{mul_ovf_check[31]}}) //32 left bits must be the sign extension 
              ovf = 1;                                           //so all of em should be equal with mul_ovf_check[31] wich is 
          end                                                   //supposed to be the result's sign
        
        ALUOP_LRS : result = op1 >> op2; //op1 shifted right by op2 bits
        
        ALUOP_LLS : result = op1 << op2; //op1 shifted left by op2 bits
        
        ALUOP_ARS : result = $signed(op1) >>> op2; //op1 arithmetic shift right by op2 bits
        
        ALUOP_ALS : result = $signed(op1) <<< op2; //op1 arithmetic shift right by op2 bits
        
      endcase
      //Some cases may change the initial result so i have to recheck to assign the final zero value
      zero = (result == 32'b0) ? 1'b1 : 1'b0;
      
    end  
endmodule
