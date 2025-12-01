# ParserRudimentery

This tool parses a Verilator XML file to extract information about a hardware design and generates SystemVerilog files for co-simulation.

## Prerequisites

- A C++17 compatible compiler (e.g., g++)
- `make`

## Building

To build the parser, run `make` in this directory:

```bash
make
```

## Usage

The parser can be run with the following command-line arguments:

```bash
./parser --verilator_xml <path_to_xml> --dut_module <dut_module_name>
```

or

```bash
./parser --compile_command "<your_compile_command>" --dut_module <dut_module_name>
```

### Arguments

- `--verilator_xml <path_to_xml>`: Path to the Verilator XML file.
- `--compile_command "<your_compile_command>"`: A command to generate the Verilator XML file. The XML file will be saved as `verilator_output.xml`.
- `--dut_hierarchy <dut_hierarchy>`: The hierarchical path to the DUT instance in the design.
- `--dut_module <dut_module_name>`: The name of the DUT module.

**Note:** You must provide either `--verilator_xml` or `--compile_command`, but not both. Similarly, you must provide either `--dut_hierarchy` or `--dut_module`, but not both.

### Example

```bash
./parser --verilator_xml ../obj_dir/Vtb_top.xml --dut_module axi_interconnect
```
