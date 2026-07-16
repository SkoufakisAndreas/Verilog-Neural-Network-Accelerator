 `timescale 1ns/1ps
module nn
       (input wire signed[31:0] input_1,
        input wire signed [31:0] input_2,
        input wire clk,
        input wire resetn,
        input wire enable,
        output reg signed [31:0] final_output,
        output reg total_ovf,
        output reg total_zero,
        output reg [2:0] ovf_fsm_stage,
        output reg [2:0] zero_fsm_stage);

        //Reg for states
        reg [2:0] current_state, next_state;
        //Counter
        reg [3:0] ctr;
        
        //States encoding
        parameter DEACTIVE = 3'b000,
                  LOAD_WEIGHTS_BIAS = 3'b001,
                  DATA_PRE_PROCESSING = 3'b010,
                  INPUT_LAYER = 3'b011,
                  OUTPUT_LAYER = 3'b100,
                  DATA_POST_PROCESSING = 3'b101,
                  IDLE = 3'b110;
        //FSM Control unit
        //Memory state
        always @(posedge clk or negedge resetn)
         begin: STATE_MEMORY
          if(!resetn)
            begin
              current_state <= DEACTIVE;
              ctr <= 4'b0000;//Initiate counter for load state
            end
          else 
            begin
              if(current_state == LOAD_WEIGHTS_BIAS) //We want to stall 10 cycles to load everything
                begin
                  ctr <= ctr +1;
                  if(ctr >= 4'b1001)
                    begin
                      current_state <= next_state;
                      ctr <= 4'b0000;
                    end
                  else
                    current_state <= LOAD_WEIGHTS_BIAS;  
                end
              else if(current_state == DATA_PRE_PROCESSING || current_state == INPUT_LAYER || current_state == OUTPUT_LAYER
                  || current_state == DATA_POST_PROCESSING)
                 begin
                    ctr <= ctr +1;
                   if(ctr >= 4'b0001)
                     begin
                       current_state <= next_state;
                       ctr <= 4'b0000;
                     end
                   else
                     current_state <= current_state;
                  end
              
              else   
                current_state <= next_state;
          end
        end  
  
        //Next state logic
        always @(current_state  or enable or total_ovf or resetn)
           begin: NEXT_STATE_LOGIC 
                case(current_state)
                    DEACTIVE: 
                       begin
                           if(enable && resetn)
                               next_state = LOAD_WEIGHTS_BIAS;    
                           else
                               next_state = DEACTIVE;
                       end
                    LOAD_WEIGHTS_BIAS:
                       begin
                        
                               next_state = IDLE;
                       end  
                    DATA_PRE_PROCESSING: next_state = INPUT_LAYER;//Can't have overflow with right shift
                    INPUT_LAYER: 
                       begin
                           if(total_ovf)
                              next_state = IDLE;
                           else
                              next_state = OUTPUT_LAYER;
                       end
                    OUTPUT_LAYER:
                          begin
                            if(total_ovf)
                                next_state = IDLE;
                            else
                                next_state = DATA_POST_PROCESSING;
                          end
                    DATA_POST_PROCESSING: next_state = IDLE;
                    IDLE:
                       begin
                           if(enable)
                               next_state = DATA_PRE_PROCESSING;
                           else
                               next_state = IDLE;
                       end 
                    default : next_state = IDLE;   
                 endcase   
           end
        //Output logic
        //Defining the signlas that the FSM will send to the data path
        reg reset_cmd,load,right_shift,left_shift,input_layer,output_layer,idle;

        always @ (current_state)
            begin
                //Initialize all values to zero
                reset_cmd = 1'b0;
                load = 1'b0;
                right_shift = 1'b0;
                left_shift = 1'b0;
                input_layer = 1'b0;
                output_layer = 1'b0;
                idle = 1'b0;
                case(current_state)
                    DEACTIVE: reset_cmd = 1'b1;
                    LOAD_WEIGHTS_BIAS: load = 1'b1;
                    DATA_PRE_PROCESSING: right_shift = 1'b1;
                    INPUT_LAYER: input_layer = 1'b1;
                    OUTPUT_LAYER: output_layer = 1'b1;
                    DATA_POST_PROCESSING: left_shift = 1'b1;
                    IDLE: idle = 1'b1; 
                endcase
            end

            /* Internal nets to store output of each state*/
            reg signed [31:0] inter_1, inter_2, inter_3, inter_4, inter_5, inter_5_1;
            //Internal nets for the regfile
            reg [3:0] readReg1, readReg2, readReg3, readReg4, writeReg1, writeReg2;
            wire [31:0] writeData1, writeData2; 
            reg write;
            wire [31:0] readData1, readData2, readData3, readData4;

            regfile U0 (.clk(clk), .resetn(resetn), .readReg1(readReg1), .readReg2(readReg2), .readReg3(readReg3), .readReg4(readReg4), .writeReg1(writeReg1),
                        .writeReg2(writeReg2), .writeData1(writeData1), .writeData2(writeData2), .readData1(readData1), .readData2(readData2), .readData3(readData3), 
                        .readData4(readData4), .write(write));

            //Internal alu and mac inputs outputs
            reg signed [31:0] alu1_in1, alu1_in2, alu2_in1, alu2_in2, mac1_in1, mac1_in2, mac1_in3, mac2_in1, mac2_in2, mac2_in3;
            wire signed [31:0] alu1_result, alu2_result, mac1_result, mac2_result;
            wire alu1_zero, alu2_zero, alu1_ovf, alu2_ovf, mac1_zero_mul, mac1_zero_add, mac1_ovf_mul, mac1_ovf_add, mac2_zero_mul, mac2_zero_add, mac2_ovf_mul, mac2_ovf_add;
            reg [3:0] alu1_op, alu2_op;
            //Connecting the nets to the two alu's and two mac's
            alu alu_1 (.op1(alu1_in1), .op2(alu1_in2), .result(alu1_result), .alu_op(alu1_op), .zero(alu1_zero), .ovf(alu1_ovf));
            alu alu_2 (.op1(alu2_in1), .op2(alu2_in2), .result(alu2_result), .alu_op(alu2_op), .zero(alu2_zero), .ovf(alu2_ovf));   
            mac_unit mac1 (.op1(mac1_in1), .op2(mac1_in2), .op3(mac1_in3), .total_result(mac1_result),
                           .zero_mul(mac1_zero_mul), .zero_add(mac1_zero_add), .ovf_mul(mac1_ovf_mul), .ovf_add(mac1_ovf_add));
            mac_unit mac2 (.op1(mac2_in1), .op2(mac2_in2), .op3(mac2_in3), .total_result(mac2_result),
                           .zero_mul(mac2_zero_mul), .zero_add(mac2_zero_add), .ovf_mul(mac2_ovf_mul), .ovf_add(mac2_ovf_add));      
            //Combinational logic to assign inputs and outputs per state to the alu's and mac's  

            reg flag ;
            //Datapath combinational logic
            always @ (current_state or flag)
            begin

                alu1_in1 = 32'b0; alu1_in2 = 32'b0; alu1_op = 4'b0;
                alu2_in1 = 32'b0; alu2_in2 = 32'b0; alu2_op = 4'b0;
                mac1_in1 = 32'b0; mac1_in2 = 32'b0; mac1_in3 = 32'b0;
                mac2_in1 = 32'b0; mac2_in2 = 32'b0; mac2_in3 = 32'b0;
                

              case (current_state)
                 DATA_PRE_PROCESSING:
                  begin
                    alu1_in1 = input_1;
                    alu1_in2 = readData1; //Shift bias 1
                    alu1_op = 4'b0010; //Arithmetical right shift
                    alu2_in1 = input_2;
                    alu2_in2 = readData2; //Shift bias 2
                    alu2_op = 4'b0010; //Arithmetical right shift
                  end 
                 INPUT_LAYER:
                   begin
                    mac1_in1 = inter_1; //Inter_1
                    mac1_in2 = readData1; //Weight 1
                    mac1_in3 = readData2; //Bias1
                    mac2_in1 = inter_2; //Inter_2
                    mac2_in2 = readData3; //Weight 2
                    mac2_in3 = readData4; //Bias2
                   end  
                 OUTPUT_LAYER:
                    begin
                       mac1_in1 = inter_3; //Inter 3
                       mac1_in2 = readData1; //Weight3
                       mac1_in3 = readData2; //Bias 3
                       mac2_in1 = inter_4; //inter_4
                       mac2_in2 = readData3; //weight 4
                       mac2_in3 = inter_5_1; //bias4 = inter_3*weight3+bias3 = mac1_result
                      
                    end 
                 DATA_POST_PROCESSING:
                    begin
                      alu1_in1 = inter_5;
                      alu1_in2 = readData1; //shift_bias
                      alu1_op = 4'b0011; //Arithmetical left shift
                    end    
              endcase
            end
            
            //First create the internal nets for rom 
            reg [7:0] rom_addr1, rom_addr2;
            wire [31:0] rom_dout1, rom_dout2;
            //Create module for WEIGHT_BIAS_MEMORY
            WEIGHT_BIAS_MEMORY cache (.addr1(rom_addr1), .addr2(rom_addr2), .dout1(rom_dout1), .dout2(rom_dout2), .clk(clk));
            assign writeData1 = rom_dout1;
            assign writeData2 = rom_dout2;
            //DATAPATH
            always @(posedge clk)
                begin
                  flag <= 1'b0;
                    if(reset_cmd)
                        begin
                            final_output <= 32'b0;
                            total_ovf <= 1'b0;
                            total_zero <= 1'b0;
                            ovf_fsm_stage <= 3'b0;
                            zero_fsm_stage <= 3'b0;
                            rom_addr1 <= 8'd8; //Αρχικοποίηση addr1 = 8
                            rom_addr2 <= 8'd12; //Αρχικοποίηση addr1 = 11
                            write <= 1'b0;
                        end

                    if(load)
                       begin
                        if(ctr == 4'b0000)
                          begin
                            write <= 1'b1;
                            writeReg1 <= 4'b0010; //PIpeline the reg to write on the next clk
                            writeReg2 <= 4'b0011;
                          end
                        if(ctr == 4'b0001)
                          begin
                            write <= 1'b0;
                            rom_addr1 <= rom_addr1 + 8'd8;
                            rom_addr2 <= rom_addr2 + 8'd8;
                          end  
                        if(ctr == 4'b0010)
                          begin
                            write <= 1'b1;
                            writeReg1 <= 4'b0100;
                            writeReg2 <= 4'b0101;
                          end 
                        if(ctr == 4'b0011)
                          begin
                            write <= 1'b0;
                            rom_addr1 <= rom_addr1 + 8'd8;
                            rom_addr2 <= rom_addr2 + 8'd8;
                          end  
                        if(ctr == 4'b0100)
                          begin
                            write <= 1'b1;
                            writeReg1 <= 4'b0110;
                            writeReg2 <= 4'b0111;
                          end
                        if(ctr == 4'b0101)
                          begin
                            write <= 1'b0;
                            rom_addr1 <= rom_addr1 + 8'd8;
                            rom_addr2 <= rom_addr2 + 8'd8;
                          end  
                        if(ctr == 4'b0110)
                          begin
                            write <= 1'b1;
                            writeReg1 <= 4'b1000;
                            writeReg2 <= 4'b1001; 
                          end
                        if(ctr == 4'b0111)
                          begin
                            write <= 1'b0;
                            rom_addr1 <= rom_addr1 + 8'd8;
                            rom_addr2 <= rom_addr2 + 8'd8; 
                          end  
                        if(ctr == 4'b1000)
                          begin
                            write <= 1'b1;
                            writeReg1 <= 4'b1010;
                            writeReg2 <= 4'b1011;
                           
                          end 
                        if(ctr == 4'b1001)
                          begin
                            write <= 1'b0; 
                            readReg1 <= 4'b0010; //shiftbias 1
                            readReg2 <= 4'b0011; //shiftbias 3
                          end   

                       end      
                        
                    if(right_shift)
                       begin
                         if(ctr == 4'b0000)
                           begin
                            inter_1 <= alu1_result; //Store the alu1 result at inter_1
                            inter_2 <= alu2_result; //Store the alu2 result (inter_2) 
                            /*Pipeline the next reads for input layer */
                            readReg1 <= 4'b0100; //weight1
                            readReg2 <= 4'b0101; //bias1 
                            readReg3 <= 4'b0110; //weight2
                            readReg4 <= 4'b0111; //bias2
                           end 
                       end
                   if(input_layer)
                      begin
                        if(ctr == 4'b0000)
                          begin
                            inter_3 <= mac1_result;
                            inter_4 <= mac2_result;
                            //Ovf check
                            if(mac1_ovf_add == 1'b1 || mac1_ovf_mul == 1'b1 || mac2_ovf_mul == 1'b1 || mac2_ovf_add == 1'b1)
                              begin
                                total_ovf <= 1'b1;
                                ovf_fsm_stage <= INPUT_LAYER;
                                final_output <= {32{1'b1}};
                              end
                            //Zero check
                            if(mac1_zero_add == 1'b1 || mac1_zero_mul == 1'b1 || mac2_zero_mul == 1'b1 || mac2_zero_add == 1'b1)
                              begin
                                total_zero <= 1'b1;
                                zero_fsm_stage <= INPUT_LAYER;
                              end
                            //Pipeline the next reads for output layer
                            readReg1 <= 4'b1000; //weight3
                            readReg2 <= 4'b1010; //bias3
                            readReg3 <= 4'b1001; //weight4 
                          end 
                      end 

                   if(output_layer)
                   begin
                    if(ctr == 4'b0000)
                       begin
                        inter_5_1 <= mac1_result;
                        flag <= 1'b1;
                        //Ovf check
                         if(mac1_ovf_add == 1'b1 || mac1_ovf_mul == 1'b1 || mac2_ovf_mul == 1'b1 || mac2_ovf_add == 1'b1)
                              begin
                                total_ovf <= 1'b1;
                                ovf_fsm_stage <= OUTPUT_LAYER;
                                final_output <= {32{1'b1}};
                              end
                        //Zero check
                         if(mac1_zero_add == 1'b1 || mac1_zero_mul == 1'b1 || mac2_zero_mul == 1'b1 || mac2_zero_add == 1'b1)
                              begin
                                total_zero <= 1'b1;
                                zero_fsm_stage <= OUTPUT_LAYER;
                              end
                          //PIPELINE THE NEXT READS for data post processing
                          readReg1 <= 4'b1011;    
                       end 
                    if(ctr == 4'b0001)begin
                        inter_5 <= mac2_result;  
                        if(mac1_ovf_add == 1'b1 || mac1_ovf_mul == 1'b1 || mac2_ovf_mul == 1'b1 || mac2_ovf_add == 1'b1)
                              begin
                                total_ovf <= 1'b1;
                                ovf_fsm_stage <= OUTPUT_LAYER;
                                final_output <= {32{1'b1}};
                              end
                        //Zero check
                         if(mac1_zero_add == 1'b1 || mac1_zero_mul == 1'b1 || mac2_zero_mul == 1'b1 || mac2_zero_add == 1'b1)
                              begin
                                total_zero <= 1'b1;
                                zero_fsm_stage <= OUTPUT_LAYER;
                              end
                    end 

                     
                   end

                  if(left_shift)
                   begin
                    if(ctr == 4'b0000)
                      begin
                        if(alu1_ovf == 0)
                            final_output <= alu1_result;
                        else 
                          begin
                            total_ovf <= 1'b1;
                            ovf_fsm_stage <= DATA_POST_PROCESSING;
                            final_output <= {32{1'b1}};
                          end 
                        if(alu1_zero == 1)
                          begin
                            total_zero <= 1'b1;
                            zero_fsm_stage <= DATA_POST_PROCESSING;
                          end
                      end
                   end
                  if(idle)
                    begin
                      //Reseting ovfs, and ROM addresses 
                      //pipelining the reads for the DATA PRE Processing stage
                       total_ovf <= 1'b0;
                       total_zero <= 1'b0;
                       ovf_fsm_stage <= 3'b0;
                       zero_fsm_stage <= 3'b0;
                       /* Pipeline the reads for DATA_PRE_PROCESS */
                       readReg1 <= 4'b0010; //shiftbias1
                       readReg2 <= 4'b0011; //shiftbias2
                    end
                end
endmodule