`timescale 1ns/ 1ps

module nn_TB();

reg signed [31:0] input_1, input_2, reference_output;
reg clk, resetn, enable;
wire signed [31:0] nn_output;
wire total_ovf, total_zero;
wire [2:0] ovf_fsm_stage, zero_fsm_stage;

//Parameters 
parameter signed [31:0] max_positive_number = 32'h7FFFFFFF;
parameter signed [31:0] max_negative_number = 32'h80000000;

nn DUT (
    .input_1(input_1),
    .input_2(input_2),
    .clk(clk),
    .resetn(resetn),
    .enable(enable),
    .final_output(nn_output),
    .total_ovf(total_ovf),
    .total_zero(total_zero),
    .ovf_fsm_stage(ovf_fsm_stage),
    .zero_fsm_stage(zero_fsm_stage)
);

//Create waveforms file
 initial begin
          $dumpfile("tb_nn.vcd");
          $dumpvars(0, nn_TB);
        end

//Clock generation
initial
   begin
    clk = 1'b0;
    forever #5 clk = ~clk; // 10ns with 50% duty cycle period
   end

// Set integers for test couting
integer test_passed;
integer total_tests;
integer i;

initial
   begin
    test_passed = 0;
    total_tests = 0;
    enable = 1'b0;
    resetn = 1'b1;
    //Reset

    #6;
    resetn = 1'b0;
    enable = 1'b1;
    @(negedge clk);  
    resetn = 1'b1;
    @(negedge clk);
    enable = 1'b0;
     
    
    //At the next clock edge we start loading state
    repeat (20)@(posedge clk); //Wait 20 cycles just for safety to ensure shifts and biases are loaded

    $display("*** Starting Tests ***");
    for(i = 0; i < 300; i++)
    begin

       if(i < 100)
        begin
          input_1 = $signed($urandom_range(8191,0)) - 4096;
          input_2 = $signed($urandom_range(8191,0)) - 4096;
        end
        else if(i < 200)
          begin
            input_1 = $urandom_range(max_positive_number, max_positive_number/2);
            input_2 = $urandom_range(max_positive_number, max_positive_number/2);
          end
        else 
         begin
           input_1 = $signed($urandom_range(max_positive_number/2, 0)) + max_negative_number;
           input_2 = $signed($urandom_range(max_positive_number/2, 0)) + max_negative_number;
         end  

      //At this point i am in IDLE state 
      @(negedge clk) enable = 1'b1;
      @(negedge clk) enable = 1'b0;
      /* I entered the processing state but i dont know how many cycles i will need
      cause in ovf cases i jump straight to IDLE so i will wait 15 cycles to be safe
      */
      repeat(20)@(posedge clk);
      reference_output = nn_model(input_1, input_2);
      #1;
      //Time to compare 
      if(nn_output != reference_output)
        begin
          $display("\n*********************** TEST FAILED *******************************");
          $display("Repetition: %0d", i+1);
          $display("Test Failed at time %0t", $time);
          $display("Input 1: %0d || Input 2: %0d", input_1, input_2);
          $display("Expected output: %0h (%0d)", reference_output, reference_output);
          $display("DUT Output: %0h (%0d)", nn_output, nn_output);
          $display("******************************************************************\n");
        end
      else 
        test_passed = test_passed + 1;

      total_tests = total_tests + 1;    
      repeat(2)@(posedge clk); //Wait 2 cycles before next test
    end
   
    $display("*** Tests Completed ***");
    $display("PASSED TESTS: %0d / %0d", test_passed, total_tests);
    $finish;


   end





endmodule