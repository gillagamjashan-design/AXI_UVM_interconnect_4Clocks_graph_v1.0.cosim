#include <iostream>
#include <string>
#include <vector>
#include <map>
#include <algorithm>
#include <fstream>
#include <regex>
#include <stdexcept>
#include <sstream>
#include <filesystem>

#include "pugixml.hpp"

// Structure to hold port information
struct PortInfo {
    std::string name;
    std::string direction; // "input" or "output"
    int width;             // Calculated bit width (e.g., 32 for [31:0])
    int orig_left;         // Original left bit index
    int orig_right;        // Original right bit index

    // Helper to get bit range string
    std::string get_range_str() const {
        if (width <= 1) return "";
        return "[" + std::to_string(orig_left) + ":" + std::to_string(orig_right) + "]";
    }
};

// Function to calculate width from left and right attributes
int calculate_width(int left, int right) {
    if (left >= right) {
        return left - right + 1;
    } else {
        return right - left + 1; // Handle ascending ranges like [0:31]
    }
}

// Helper function to check if a port is a clock or reset signal
bool is_clock_or_reset(const std::string& name) {
    return (name == "clk" || name == "rst_n" ||
            name == "clk0" || name == "clk1" || name == "clk2" || name == "clk3" ||
            name == "rst_n0" || name == "rst_n1" || name == "rst_n2" || name == "rst_n3");
}

// Helper function to extract CLK_PERIOD_NS from ClockSource.sv
int extract_clk_period_ns(const std::string& clock_source_file_path) {
    int clk_period_ns = 10; // Default value
    std::ifstream clock_source_file(clock_source_file_path);
    if (clock_source_file.is_open()) {
        std::string clock_source_content((std::istreambuf_iterator<char>(clock_source_file)), std::istreambuf_iterator<char>());
        std::regex clk_period_regex(R"(parameter int\s+PULSE_WIDTH_HIGH\s*=\s*(\d+);)", std::regex::icase);
        std::smatch match;
        if (std::regex_search(clock_source_content, match, clk_period_regex) && match.size() > 1) {
            // PULSE_WIDTH_HIGH is half the period, so period is 2 * PULSE_WIDTH_HIGH
            clk_period_ns = std::stoi(match[1].str()) * 2;
        }
        clock_source_file.close();
    } else {
        std::cerr << "Warning: Could not open " << clock_source_file_path << ". Using default CLK_PERIOD_NS of " << clk_period_ns << "ns.\n";
    }
    return clk_period_ns;
}

// Function to generate tb_cosim_event.sv
void generate_tb_cosim_event(const std::string& dut_module_name, const std::map<std::string, std::string>& dut_port_to_tb_signal_map,
                             const std::vector<PortInfo>& dut_ports, const std::string& original_tb_top_content, int clk_period_ns,
                             const std::string& original_tb_top_module_name, const std::string& dut_instance_name) {

    std::string modified_tb_top_content = original_tb_top_content;

    // 1. Module name and macros remain original. (No replacement here)

    // 2. Locate and remove DUT Instantiation & Inject Co-simulation Logic
    // Construct regex to find the exact DUT instantiation block: <module_name> <instance_name> (...)
    std::string dut_inst_regex_str = "\\s*" + dut_module_name + "\\s+\\s*" + dut_instance_name + "\\s*\\([^;]*\\);";
    std::regex dut_inst_regex(dut_inst_regex_str); // Using default ECMAScript regex syntax

    // Calculate total widths for DataIO
    size_t total_dut_input_width = 0;
    size_t total_dut_output_width = 0;

    for(const auto& port : dut_ports) {
        // Skip all clock and reset signals (clk, clk0-3, rst_n, rst_n0-3)
        if (port.name == "clk" || port.name == "rst_n" ||
            port.name == "clk0" || port.name == "clk1" || port.name == "clk2" || port.name == "clk3" ||
            port.name == "rst_n0" || port.name == "rst_n1" || port.name == "rst_n2" || port.name == "rst_n3") continue;
        if (port.direction == "input") {
            total_dut_input_width += port.width;
        } else {
            total_dut_output_width += port.width;
        }
    }

    std::string cosim_injection_block = "\n";
    cosim_injection_block += "  // Co-simulation bridge for " + dut_instance_name + " (module: " + dut_module_name + ")\n";
    cosim_injection_block += "  logic [" + std::to_string(total_dut_input_width > 0 ? total_dut_input_width - 1 : 0) + ":0] to_cycle_data;\n";
    cosim_injection_block += "  logic [" + std::to_string(total_dut_output_width > 0 ? total_dut_output_width - 1 : 0) + ":0] from_cycle_data;\n\n";

    cosim_injection_block += "  // Packing original TB signals (that were DUT inputs) into to_cycle_data\n";
    cosim_injection_block += "  assign to_cycle_data = {";
    bool first_input_port = true;
    for(const auto& port : dut_ports) {
        if (port.name == "clk" || port.name == "rst_n" || port.direction == "output") continue; // Only DUT inputs
        if(dut_port_to_tb_signal_map.count(port.name)) {
            if (!first_input_port) cosim_injection_block += ", ";
            cosim_injection_block += dut_port_to_tb_signal_map.at(port.name);
            first_input_port = false;
        } else {
            std::cerr << "Warning: DUT port '" << port.name << "' not found in dut_port_to_tb_signal_map for packing. Assigning " << port.width << "'b0.\n";
            if (!first_input_port) cosim_injection_block += ", ";
            cosim_injection_block += std::to_string(port.width) + "'b0"; // Assign 0 if not found
            first_input_port = false;
        }
    }
    if (total_dut_input_width == 0) cosim_injection_block += "1'b0"; // Handle empty bus
    cosim_injection_block += "};\n\n";

    cosim_injection_block += "  // Unpacking from_cycle_data into original TB signals (that were DUT outputs)\n";
    cosim_injection_block += "  assign {";
    bool first_output_port = true;
    for(const auto& port : dut_ports) {
        if (port.name == "clk" || port.name == "rst_n" || port.direction == "input") continue; // Only DUT outputs
        if(dut_port_to_tb_signal_map.count(port.name)) {
            if (!first_output_port) cosim_injection_block += ", ";
            cosim_injection_block += dut_port_to_tb_signal_map.at(port.name);
            first_output_port = false;
        } else {
            std::cerr << "Warning: DUT port '" << port.name << "' not found in dut_port_to_tb_signal_map for unpacking. Dropping.\n";
            // Dropping this port if not found in map, should ideally be mapped to dummy wire
        }
    }
    if (total_dut_output_width == 0) cosim_injection_block += "1'b0"; // Handle empty bus
    cosim_injection_block += "} = from_cycle_data;\n\n";

    cosim_injection_block += "  logic sync_data_event;\n";
    cosim_injection_block += "  logic sync_done_event;\n";
    cosim_injection_block += "  logic sync_trigger_event;  // User-defined sync event\n\n";

    // SyncEventGenerator instantiation (only for EVENT side, provides trigger to both)
    cosim_injection_block += "  // User-defined sync event generator (edit tb/SyncEventGenerator.sv)\n";
    cosim_injection_block += "  SyncEventGenerator sync_event_gen (\n";
    cosim_injection_block += "    .sync_event(sync_trigger_event)\n";
    cosim_injection_block += "  );\n\n";

    // Corrected Cosimulator and DataIO instantiation
    cosim_injection_block += "  Cosimulator #(.INSTANCE_ID(0), .SESSION_NAME(\"cosim_session\")) cosim_event_inst (\n";
    cosim_injection_block += "    .sync_data(sync_data_event),\n";
    cosim_injection_block += "    .sync_done(sync_done_event),\n";
    cosim_injection_block += "    .sync_trigger(sync_trigger_event)\n";
    cosim_injection_block += "  );\n\n";

    cosim_injection_block += "  DataIO #(.WIDTH_INPUT(" + std::to_string(total_dut_input_width > 0 ? total_dut_input_width : 1) + "), .WIDTH_OUTPUT(" + std::to_string(total_dut_output_width > 0 ? total_dut_output_width : 1) + "), .CHANNEL_ID(0)) dataio_event_inst (\n";
    cosim_injection_block += "    .INPUT_DATA(to_cycle_data),\n";
    cosim_injection_block += "    .OUTPUT_DATA(from_cycle_data),\n";
    cosim_injection_block += "    .sync_data(sync_data_event),\n";
    cosim_injection_block += "    .sync_done(sync_done_event)\n";
    cosim_injection_block += "  );\n\n";


    // Use std::smatch for regex_search and then replace
    std::smatch dut_inst_match_sm;
    if (std::regex_search(modified_tb_top_content, dut_inst_match_sm, dut_inst_regex)) {
        modified_tb_top_content.replace(dut_inst_match_sm.position(), dut_inst_match_sm.length(), cosim_injection_block);
    } else {
        std::cerr << "Error: Could not find DUT instantiation '" << dut_module_name << " " << dut_instance_name << "' in original tb_top.sv content. Aborting generate_tb_cosim_event.\n";
        return; // Critical error, should not proceed.
    }

    // 2a. Replace 4 local clock generators with ClockSource instances
    std::string clock_source_insts =
        "  // Clock generation via ClockSource (for co-simulation)\n"
        "  ClockSource #(.PULSE_WIDTH_HIGH(5), .PULSE_WIDTH_LOW(5)) clk0_gen (.clk(clk0));\n"
        "  ClockSource #(.PULSE_WIDTH_HIGH(10), .PULSE_WIDTH_LOW(10)) clk1_gen (.clk(clk1));\n"
        "  ClockSource #(.PULSE_WIDTH_HIGH(4), .PULSE_WIDTH_LOW(4)) clk2_gen (.clk(clk2));\n"
        "  ClockSource #(.PULSE_WIDTH_HIGH(6), .PULSE_WIDTH_LOW(6)) clk3_gen (.clk(clk3));";

    // Replace all 4 clock generation blocks
    std::regex multi_clk_regex(R"(//\s*Clock\s+generation\s*-\s*4\s+different\s+frequencies[\s\S]*?end\s*\n\s*initial\s+begin[\s\S]*?end\s*\n\s*initial\s+begin[\s\S]*?end\s*\n\s*initial\s+begin[\s\S]*?end)");
    if (std::regex_search(modified_tb_top_content, multi_clk_regex)) {
        std::cout << "Replacing 4 local clocks with ClockSource instances..." << std::endl;
        modified_tb_top_content = std::regex_replace(modified_tb_top_content, multi_clk_regex, clock_source_insts);
    } else {
        std::cout << "Warning: Could not find 4-clock generator pattern to replace" << std::endl;
    }

    // 3. Modify VCD Dumping
    // Fix regex to properly escape $ for SystemVerilog
    modified_tb_top_content = std::regex_replace(modified_tb_top_content, std::regex(R"(\$dumpfile\("[^"]*"\);)", std::regex::icase), "$dumpfile(\"cosim_event.vcd\");");

    // Declare dumpvars_regex_str explicitly before use
    std::string dumpvars_regex_str = R"(\$dumpvars\(0,\s*)" + original_tb_top_module_name + R"(\);)";
    std::regex dumpvars_regex(dumpvars_regex_str);
    modified_tb_top_content = std::regex_replace(modified_tb_top_content, dumpvars_regex, "$dumpvars(0, tb_top); // Keep tb_top as module name is not changed");

    // 4. Remove Watchdog
    // Using a custom delimiter 'raw4'
    std::regex watchdog_regex(R"raw4(// Timeout watchdog[\s\S]*?initial begin[\s\S]*?`uvm_fatal\(\"TIMEOUT\", \"Test timeout!\"[\s\S]*?end)raw4");
    modified_tb_top_content = std::regex_replace(modified_tb_top_content, watchdog_regex, "");

    // Ensure tb_cosim directory exists in base directory
    std::filesystem::create_directories("tb_cosim");

    // Write to tb_cosim/tb_cosim_event.sv (relative to base directory)
    std::ofstream ofs("tb_cosim/tb_cosim_event.sv");
    ofs << modified_tb_top_content;
    ofs.close();
    std::cout << "Generated tb_cosim/tb_cosim_event.sv (Event Side)" << std::endl;
}


// Function to generate tb_cosim_cycle.sv
void generate_tb_cosim_cycle(const std::string& dut_module_name, const std::vector<PortInfo>& dut_ports, int clk_period_ns) {
    std::ofstream ofs("tb_cosim/tb_cosim_cycle.sv");
    ofs << "`ifndef TB_COSIM_CYCLE_SV\n";
    ofs << "`define TB_COSIM_CYCLE_SV\n\n";

    ofs << "module tb_top;\n\n";  // Keep tb_top name, not tb_cosim_cycle

    // Generate 4 clocks and 4 resets for mesh design
    ofs << "  // 4 independent clocks for mesh design\n";
    ofs << "  logic clk0, clk1, clk2, clk3;\n";
    ofs << "  logic rst_n0, rst_n1, rst_n2, rst_n3;\n\n";

    ofs << "  // Instantiate ClockSource for each clock domain\n";
    ofs << "  ClockSource #(\n";
    ofs << "    .PULSE_WIDTH_HIGH(5),  // 100 MHz\n";
    ofs << "    .PULSE_WIDTH_LOW(5)\n";
    ofs << "  ) clk0_gen (.clk(clk0));\n\n";

    ofs << "  ClockSource #(\n";
    ofs << "    .PULSE_WIDTH_HIGH(10),  // 50 MHz\n";
    ofs << "    .PULSE_WIDTH_LOW(10)\n";
    ofs << "  ) clk1_gen (.clk(clk1));\n\n";

    ofs << "  ClockSource #(\n";
    ofs << "    .PULSE_WIDTH_HIGH(4),  // 125 MHz\n";
    ofs << "    .PULSE_WIDTH_LOW(4)\n";
    ofs << "  ) clk2_gen (.clk(clk2));\n\n";

    ofs << "  ClockSource #(\n";
    ofs << "    .PULSE_WIDTH_HIGH(6),  // 83.33 MHz\n";
    ofs << "    .PULSE_WIDTH_LOW(6)\n";
    ofs << "  ) clk3_gen (.clk(clk3));\n\n";

    ofs << "  // Local reset generation for all domains\n";
    ofs << "  initial begin\n";
    ofs << "    rst_n0 = 1'b0; rst_n1 = 1'b0; rst_n2 = 1'b0; rst_n3 = 1'b0;\n";
    ofs << "    #100ns;\n";
    ofs << "    rst_n0 = 1'b1; rst_n1 = 1'b1; rst_n2 = 1'b1; rst_n3 = 1'b1;\n";
    ofs << "  end\n\n";

    // Calculate total widths for DataIO
    size_t dut_input_width_for_cycle = 0;
    size_t dut_output_width_for_cycle = 0;

    for (const auto& port : dut_ports) {
        if (is_clock_or_reset(port.name)) continue;
        if (port.direction == "input") {
            dut_input_width_for_cycle += port.width;
        } else { // output
            dut_output_width_for_cycle += port.width;
        }
    }

    // Declare individual signals for DUT inputs/outputs (connected to DUT)
    for (const auto& port : dut_ports) {
        if (is_clock_or_reset(port.name)) continue;
        ofs << "  logic " << port.get_range_str() << " " << port.name << ";\n";
    }
    ofs << "\n";

    // Co-simulation DataIO signals
    ofs << "  // Aggregated bus for signals coming from Event Side to DUT (DUT inputs)\n";
    ofs << "  logic [" << (dut_input_width_for_cycle > 0 ? dut_input_width_for_cycle - 1 : 0) << ":0] to_master_data;\n"; // Input to this module
    ofs << "  // Aggregated bus for signals going from DUT to Event Side (DUT outputs)\n";
    ofs << "  logic [" << (dut_output_width_for_cycle > 0 ? dut_output_width_for_cycle - 1 : 0) << ":0] from_master_data;\n\n"; // Output from this module

    // Unpacking logic for signals coming from Event Side to DUT
    ofs << "  // Unpacking logic: to_master_data -> DUT inputs\n";
    ofs << "  assign {";
    bool first_input_port = true;
    for (const auto& port : dut_ports) {
        if (is_clock_or_reset(port.name) || port.direction == "output") continue;
        if (!first_input_port) ofs << ", ";
        ofs << port.name;
        first_input_port = false;
    }
    if (dut_input_width_for_cycle == 0) ofs << "1'b0"; // Handle empty bus
    ofs << "} = to_master_data;\n\n";

    // Packing logic for signals going to Event Side from DUT
    ofs << "  // Packing logic: DUT outputs -> from_master_data\n";
    ofs << "  assign from_master_data = {";
    bool first_output_port = true;
    for (const auto& port : dut_ports) {
        if (is_clock_or_reset(port.name) || port.direction == "input") continue;
        if (!first_output_port) ofs << ", ";
        ofs << port.name;
        first_output_port = false;
    }
    if (dut_output_width_for_cycle == 0) ofs << "1'b0"; // Handle empty bus
    ofs << "};\n\n";

    ofs << "  logic sync_data_cycle;\n";
    ofs << "  logic sync_done_cycle;\n";
    ofs << "  logic sync_trigger_cycle;  // User-defined sync event\n\n";

    // SyncEventGenerator instantiation (shared with EVENT side)
    ofs << "  // User-defined sync event generator (edit tb/SyncEventGenerator.sv)\n";
    ofs << "  SyncEventGenerator sync_event_gen (\n";
    ofs << "    .sync_event(sync_trigger_cycle)\n";
    ofs << "  );\n\n";

    // Corrected Cosimulator and DataIO instantiation
    ofs << "  Cosimulator #(.INSTANCE_ID(1), .SESSION_NAME(\"cosim_session\")) cosim_cycle_inst (\n";
    ofs << "    .sync_data(sync_data_cycle),\n";
    ofs << "    .sync_done(sync_done_cycle),\n";
    ofs << "    .sync_trigger(sync_trigger_cycle)\n";
    ofs << "  );\n\n";

    ofs << "  DataIO #(.WIDTH_INPUT(" + std::to_string(dut_output_width_for_cycle > 0 ? dut_output_width_for_cycle : 1) + "), .WIDTH_OUTPUT(" + std::to_string(dut_input_width_for_cycle > 0 ? dut_input_width_for_cycle : 1) + "), .CHANNEL_ID(0)) slave_master_dataio (\n";
    ofs << "    .INPUT_DATA   (from_master_data),\n";
    ofs << "    .OUTPUT_DATA  (to_master_data),\n";
    ofs << "    .sync_data    (sync_data_cycle),\n";
    ofs << "    .sync_done    (sync_done_cycle)\n";
    ofs << "  );\n\n";

    // Instantiate DUT (axi_interconnect_mesh)
    ofs << "  // Instantiate DUT\n";
    ofs << "  " << dut_module_name << " " << "dut" << " (\n";
    ofs << "    .clk0(clk0), .clk1(clk1), .clk2(clk2), .clk3(clk3),\n";
    ofs << "    .rst_n0(rst_n0), .rst_n1(rst_n1), .rst_n2(rst_n2), .rst_n3(rst_n3)";
    for (size_t i = 0; i < dut_ports.size(); ++i) {
        const auto& port = dut_ports[i];
        if (is_clock_or_reset(port.name)) continue;

        ofs << ",\n    ." << port.name << "(" << port.name << ")";
    }
    ofs << "\n  );\n\n";

    // VCD dumping for cycle side
    ofs << "  // VCD dumping (cycle side)\n";
    ofs << "  initial begin\n";
    ofs << "    if ($test$plusargs(\"VCD\")) begin\n";
    ofs << "      $dumpfile(\"cosim_cycle.vcd\");\n";
    ofs << "      $dumpvars(0, tb_top);\n";
    ofs << "    end\n";
    ofs << "  end\n\n";

    ofs << "endmodule\n\n";
    ofs << "`endif\n";
    ofs.close();
    std::cout << "Generated tb_cosim/tb_cosim_cycle.sv (Cycle Side)" << std::endl;
}


int main(int argc, char* argv[]) {
    // All paths are relative to base directory (AXI_UVM_interconnect.cosim)
    std::string xml_file_path = "obj_dir/Vtb_top.xml";
    std::string tb_top_file_path = "tb/tb_top.sv";
    std::string clock_source_file_path = "CosimSynchronizer/ClockSource/ClockSource.sv";

    // Parse XML file using pugixml
    pugi::xml_document doc;
    pugi::xml_parse_result result = doc.load_file(xml_file_path.c_str());

    if (!result) {
        std::cerr << "Error: Could not load XML file: " << xml_file_path << std::endl;
        std::cerr << "Error description: " << result.description() << std::endl;
        return 1;
    }

    // Find the DUT instance in the XML (now looking for axi_interconnect_mesh)
    pugi::xml_node instance_node = doc.select_node("//instance[@defName='axi_interconnect_mesh']").node();
    if (!instance_node) {
        std::cerr << "Error: Could not find axi_interconnect_mesh instance in XML" << std::endl;
        return 1;
    }

    std::string dut_module_name = instance_node.attribute("defName").value();
    std::string dut_instance_name = instance_node.attribute("name").value();

    std::cout << "Found DUT instance: " << dut_instance_name << " (module: " << dut_module_name << ")\n";

    // Build dtype lookup map
    std::map<std::string, std::pair<int, int>> dtype_map; // dtype_id -> (left, right)
    pugi::xpath_node_set dtype_nodes = doc.select_nodes("//typetable/basicdtype");
    for (pugi::xpath_node_set::const_iterator it = dtype_nodes.begin(); it != dtype_nodes.end(); ++it) {
        pugi::xml_node dtype = it->node();
        std::string id = dtype.attribute("id").value();
        int left = dtype.attribute("left").as_int(0);
        int right = dtype.attribute("right").as_int(0);
        dtype_map[id] = {left, right};
    }

    // Extract ports from the instance
    std::vector<PortInfo> dut_ports;
    std::map<std::string, std::string> dut_port_to_tb_signal_map;

    for (pugi::xml_node port : instance_node.children("port")) {
        PortInfo port_info;
        port_info.name = port.attribute("name").value();

        std::string dir = port.attribute("direction").value();
        if (dir == "in") {
            port_info.direction = "input";
        } else if (dir == "out") {
            port_info.direction = "output";
        } else {
            std::cerr << "Warning: Unknown direction '" << dir << "' for port " << port_info.name << std::endl;
            continue;
        }

        // Get connected signal - could be varref or varxref
        pugi::xml_node connected_signal = port.child("varref");
        if (!connected_signal) {
            connected_signal = port.child("varxref");
        }

        if (connected_signal) {
            std::string signal_name = connected_signal.attribute("name").value();
            std::string dotted = connected_signal.attribute("dotted").value();

            if (!dotted.empty()) {
                dut_port_to_tb_signal_map[port_info.name] = dotted + "." + signal_name;
            } else {
                dut_port_to_tb_signal_map[port_info.name] = signal_name;
            }

            // Get dtype to determine width
            std::string dtype_id = connected_signal.attribute("dtype_id").value();
            if (dtype_map.count(dtype_id)) {
                port_info.orig_left = dtype_map[dtype_id].first;
                port_info.orig_right = dtype_map[dtype_id].second;
                port_info.width = calculate_width(port_info.orig_left, port_info.orig_right);
            } else {
                // Default to 1-bit if dtype not found
                port_info.width = 1;
                port_info.orig_left = 0;
                port_info.orig_right = 0;
            }
        }

        dut_ports.push_back(port_info);
    }

    std::cout << "\nExtracted DUT Ports for " << dut_module_name << ":\n";
    for (const auto& port : dut_ports) {
        std::cout << "  Name: " << port.name
                  << ", Direction: " << port.direction
                  << ", Width: " << port.width
                  << " " << port.get_range_str() << "\n";
    }

    std::cout << "\nExtracted DUT Port to TB Signal Map for instance " << dut_instance_name << ":\n";
    for (const auto& pair : dut_port_to_tb_signal_map) {
        std::cout << "  ." << pair.first << "(" << pair.second << ")\n";
    }

    // Extract CLK_PERIOD_NS from ClockSource.sv
    int clk_period_ns = extract_clk_period_ns(clock_source_file_path);
    std::cout << "\nUsing CLK_PERIOD_NS: " << clk_period_ns << "ns\n";

    // Read tb_top_file_path content
    std::ifstream tb_top_file(tb_top_file_path);
    if (!tb_top_file.is_open()) {
        std::cerr << "Error: Could not open " << tb_top_file_path << std::endl;
        return 1;
    }
    std::string original_tb_top_content((std::istreambuf_iterator<char>(tb_top_file)), std::istreambuf_iterator<char>());
    tb_top_file.close();

    std::string original_tb_top_module_name = "tb_top"; // Can extract from XML if needed

    // --- Call generation functions ---
    generate_tb_cosim_event(dut_module_name, dut_port_to_tb_signal_map, dut_ports, original_tb_top_content, clk_period_ns, original_tb_top_module_name, dut_instance_name);
    generate_tb_cosim_cycle(dut_module_name, dut_ports, clk_period_ns);

    return 0;
}
