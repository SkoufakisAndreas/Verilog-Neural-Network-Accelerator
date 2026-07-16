# Neural Network Hardware Accelerator (Verilog)

This repository contains a simple neural network accelerator implementation in Verilog for a hardware design homework project.

## Project Structure

- `alu.v` - 32-bit arithmetic logic unit supporting logic operations, addition, subtraction, multiplication, and shifts, with overflow and zero detection.
- `mac_unit.v` - Multiply-accumulate unit built from two ALU instances; performs `input * weight + bias`.
- `regfile.v` - 16-entry register file with two write ports and four read ports for storing weights, biases, and intermediate values.
- `nn.v` - Top-level neural network datapath and finite-state machine. It loads weights/biases, performs preprocessing, runs the input and output layers, and handles post-processing with status flags.
- `rom.v` - ROM-based memory wrapper that loads the network parameters from `rom_bytes.data` and provides them to the hardware datapath.
- `nn_model.v` - Reference model for the neural network behavior used by the testbench to validate the hardware implementation.
- `tb_nn.v` - Testbench for the neural network module, generating random test vectors and writing waveform output to `tb_nn.vcd`.

## Design Overview

The design implements a small neural network-like datapath in hardware:

- An ALU that supports:
  - `AND`, `OR`, `NOR`, `NAND`, `XOR`
  - signed `ADD`, `SUB`, `MUL`
  - logical right/left shift
  - arithmetic right/left shift
- A MAC unit that chains multiplication and addition using the ALU.
- A register file to hold weights, biases, shift values, and intermediate results.
- A ROM-backed parameter memory in `rom.v` that loads network coefficients from `rom_bytes.data`.
- A reference model in `nn_model.v` that mirrors the intended neural network behavior for verification.
- A finite-state machine in `nn.v` controlling:
  - weight/bias loading
  - data preprocessing
  - input layer computation
  - output layer computation
  - post-processing
  - idle and reset behavior

## Usage

To simulate the design with a Verilog simulator such as Icarus Verilog:

```bash
iverilog -o tb_nn.out alu.v mac_unit.v regfile.v nn.v tb_nn.v
vvp tb_nn.out
```

Then open the waveform file with a viewer such as GTKWave:

```bash
gtkwave tb_nn.vcd
```

## Notes

- The `nn.v` module instantiates the `WEIGHT_BIAS_MEMORY` module from `rom.v` to provide weights and bias values. Ensure that the ROM data file `rom_bytes.data` is available when compiling the full design.
- The testbench runs several random tests and compares the DUT output with the reference model from `nn_model.v`.
- If you add or change the network parameters, update the ROM initialization data in `rom_bytes.data` accordingly.

