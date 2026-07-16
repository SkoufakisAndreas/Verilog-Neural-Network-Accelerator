`timescale 1ns / 1ps
module regfile
      #(parameter DATAWIDTH = 32)
       (input wire clk,
        input wire resetn,
        input wire [3:0] readReg1,
        input wire [3:0] readReg2,
        input wire [3:0] readReg3,
        input wire [3:0] readReg4,
        input wire [3:0] writeReg1,
        input wire [3:0] writeReg2,
        input wire [DATAWIDTH-1:0] writeData1,
        input wire [DATAWIDTH-1:0] writeData2,
        input wire write,
        output reg [DATAWIDTH-1:0] readData1,
        output reg [DATAWIDTH-1:0] readData2,
        output reg [DATAWIDTH-1:0] readData3,
        output reg [DATAWIDTH-1:0] readData4);

        reg [DATAWIDTH-1:0] registers [15:0];
         integer i;

        always @(posedge clk or negedge resetn)
           begin
                if(!resetn)     //Asynchronous reset makes all registers take value 0
                    begin 
                       
                        for(i = 0; i < 16; i = i + 1)
                            registers[i] <= {DATAWIDTH{1'b0}};
                    end

                else if(write)  //Write operation
                    begin
                        registers[writeReg1] <= writeData1;
                        registers[writeReg2] <= writeData2;
                        
                        //Giving priority to write data if read and write registers are same
                        if(writeReg1 == readReg1)
                            readData1 <= writeData1;
                        if(writeReg1 == readReg2)
                            readData2 <= writeData1;
                        if(writeReg1 == readReg3)
                            readData3 <= writeData1;
                        if(writeReg1 == readReg4)
                            readData4 <= writeData1;
                        if(writeReg2 == readReg1)
                            readData1 <= writeData2;
                        if(writeReg2 == readReg2)
                            readData2 <= writeData2;     
                        if(writeReg2 == readReg3)
                            readData3 <= writeData2;
                        if(writeReg2 == readReg4)
                            readData4 <= writeData2;     
                    end    
                else if(!write) //Read operation
                    begin
                        readData1 <= registers[readReg1];
                        readData2 <= registers[readReg2];
                        readData3 <= registers[readReg3];
                        readData4 <= registers[readReg4];
                    end

           end



endmodule