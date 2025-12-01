#include "dashboard_dpi.h"
#include <iostream>
#include <iomanip>
#include <cmath>
#include <algorithm>
#include <chrono>

#ifdef ENABLE_GRAPH_DISPLAY
#include "verilator_dpi_streaming/imgui_display.h"
static DISPLAY* g_display = nullptr;
#endif

// ========================================================================
// Global State
// ========================================================================

// Timescale conversion
static int g_timescale_unit = -9;        // Default: 1ns
static int g_timescale_precision = -12;  // Default: 1ps
static double g_time_to_ns = 1.0;        // Conversion factor: raw_time * g_time_to_ns = ns
static bool g_initialized = false;

// Wall clock time tracking
static std::chrono::steady_clock::time_point g_sim_start_time;
static std::chrono::steady_clock::time_point g_sim_end_time;

// 4 clocks (clk0, clk1, clk2, clk3)
static ClockStats g_clocks[4] = {
    ClockStats(0), ClockStats(1), ClockStats(2), ClockStats(3)
};

// 8 masters + 8 slaves
static AXIAgentStats g_masters[8] = {
    AXIAgentStats(0, true), AXIAgentStats(1, true),
    AXIAgentStats(2, true), AXIAgentStats(3, true),
    AXIAgentStats(4, true), AXIAgentStats(5, true),
    AXIAgentStats(6, true), AXIAgentStats(7, true)
};

static AXIAgentStats g_slaves[8] = {
    AXIAgentStats(0, false), AXIAgentStats(1, false),
    AXIAgentStats(2, false), AXIAgentStats(3, false),
    AXIAgentStats(4, false), AXIAgentStats(5, false),
    AXIAgentStats(6, false), AXIAgentStats(7, false)
};

// Current simulation time in ns
static int64_t g_current_time_ns = 0;

// ========================================================================
// Helper Functions
// ========================================================================

int64_t raw_to_ns(int64_t raw_time) {
    return static_cast<int64_t>(raw_time * g_time_to_ns);
}

void calculate_clock_frequency(ClockStats& clk) {
    // Need at least 11 posedges to calculate period over 10 cycles
    if (clk.posedge_times_ns.size() < 11) {
        return;
    }
    
    // Calculate period as average over 10 posedge intervals
    int64_t total_time = clk.posedge_times_ns[10] - clk.posedge_times_ns[0];
    clk.period_ns = static_cast<double>(total_time) / 10.0;
    
    if (clk.period_ns > 0.0) {
        clk.frequency_mhz_theoretical = 1000.0 / clk.period_ns;  // 1/period_ns = GHz, *1000 = MHz
        clk.frequency_calculated = true;
    }
}

void calculate_actual_clock_frequency(ClockStats& clk, double wall_time_sec) {
    // Calculate actual observed frequency based on:
    // frequency = (posedge_count) / (wall_time_sec * 1,000,000)
    // This gives MHz (cycles per microsecond)
    if (wall_time_sec > 0.0 && clk.posedge_count > 0) {
        clk.frequency_mhz_actual = clk.posedge_count / (wall_time_sec * 1000000.0);
    }
}

std::string get_agent_name(int agent_id, bool is_master) {
    std::string prefix = is_master ? "Master" : "Slave";
    return prefix + std::to_string(agent_id);
}

void print_clock_report(const ClockStats& clk) {
    std::cout << "  CLK" << clk.clock_id << ": ";
    if (clk.frequency_calculated && clk.frequency_mhz_actual > 0) {
        double freq = clk.frequency_mhz_actual;
        std::string unit;
        
        // Auto-scale units: GHz > MHz > KHz > Hz
        if (freq >= 1000.0) {
            freq = freq / 1000.0;
            unit = "GHz";
        } else if (freq >= 1.0) {
            unit = "MHz";
        } else if (freq >= 0.001) {
            freq = freq * 1000.0;
            unit = "KHz";
        } else {
            freq = freq * 1000000.0;
            unit = "Hz";
        }
        
        std::cout << std::fixed << std::setprecision(3)
                  << freq << " " << unit
                  << " (Period: " << clk.period_ns << " ns, "
                  << clk.posedge_count << " cycles)" << std::endl;
    } else {
        std::cout << "Not enough samples" << std::endl;
    }
}

void print_agent_report(const AXIAgentStats& agent) {
    if (!agent.has_activity) return;
    
    std::cout << "  " << get_agent_name(agent.agent_id, agent.is_master) << ": "
              << "Writes=" << agent.write_count << " "
              << "Reads=" << agent.read_count << " "
              << "Total=" << (agent.write_count + agent.read_count) << " "
              << "AddrRange=[0x" << std::hex << std::setw(8) << std::setfill('0')
              << agent.addr_min << "..0x" << agent.addr_max << "]"
              << std::dec << std::endl;
}

// ========================================================================
// DPI Function Implementations
// ========================================================================

extern "C" void dash_init(int timescale_unit, int timescale_precision) {
    if (g_initialized) return;
    
    // Record simulation start time
    g_sim_start_time = std::chrono::steady_clock::now();
    
    g_timescale_unit = timescale_unit;
    g_timescale_precision = timescale_precision;
    
    // Calculate conversion factor to nanoseconds
    // $time returns values in timescale_precision units
    // timescale_precision is log10 of the precision in seconds
    // -9 means 1ns (10^-9 seconds)
    // -12 means 1ps (10^-12 seconds)
    
    // Examples:
    // If precision is -12 (1ps), then $time is in ps: factor = 0.001 (ps->ns)
    // If precision is -9 (1ns), then $time is in ns: factor = 1.0
    // If precision is -6 (1us), then $time is in us: factor = 1000.0 (us->ns)
    
    // $time is in precision units, so use precision not unit
    double time_precision_in_seconds = std::pow(10.0, timescale_precision);
    double ns_in_seconds = 1e-9;
    g_time_to_ns = time_precision_in_seconds / ns_in_seconds;
    
    g_initialized = true;
    
    std::cout << "Dashboard initialized:" << std::endl;
    std::cout << "  Timescale: 1" << (timescale_unit == -9 ? "ns" : 
                                       timescale_unit == -12 ? "ps" :
                                       timescale_unit == -6 ? "us" : "?");
    std::cout << " / 1" << (timescale_precision == -9 ? "ns" : 
                            timescale_precision == -12 ? "ps" :
                            timescale_precision == -6 ? "us" : "?") << std::endl;
    std::cout << "  $time to ns conversion factor: " << g_time_to_ns << std::endl;
}

extern "C" void dash_clock_edge(int clock_id, bool is_posedge, int64_t raw_time) {
    if (clock_id < 0 || clock_id >= 4) return;
    
    ClockStats& clk = g_clocks[clock_id];
    
    // Only collect posedges
    if (is_posedge) {
        int64_t time_ns = raw_to_ns(raw_time);
        
        // Track first and last posedge for actual frequency calculation
        if (clk.posedge_count == 0) {
            clk.first_posedge_ns = time_ns;
        }
        clk.last_posedge_ns = time_ns;
        clk.posedge_count++;
        
        // Collect samples for period calculation (only first 100)
        if (clk.posedge_times_ns.size() < 100) {
            clk.posedge_times_ns.push_back(time_ns);
        }
        
        // Calculate theoretical frequency after collecting 11+ posedges (for 10 periods)
        if (!clk.frequency_calculated && clk.posedge_times_ns.size() >= 11) {
            calculate_clock_frequency(clk);
            
            // Only print if we got valid measurements (period > 0)
            if (clk.period_ns > 0.0) {
                std::cout << "CLK" << clock_id << " period measured: "
                          << std::fixed << std::setprecision(3)
                          << clk.period_ns << " ns (theoretical: "
                          << clk.frequency_mhz_theoretical << " MHz)" << std::endl;
            }
        }
        
        // Send periodic updates to graphical display with actual frequency
        // Update every 1000 posedges to keep display current
#ifdef ENABLE_GRAPH_DISPLAY
        if (g_display && clk.frequency_calculated && (clk.posedge_count % 1000 == 0)) {
            // Calculate actual frequency based on current wall clock time
            auto current_time = std::chrono::steady_clock::now();
            auto duration = std::chrono::duration_cast<std::chrono::milliseconds>(current_time - g_sim_start_time);
            double wall_time_sec = duration.count() / 1000.0;
            
            double actual_freq = 0.0;
            if (wall_time_sec > 0.0 && clk.posedge_count > 0) {
                actual_freq = clk.posedge_count / (wall_time_sec * 1000000.0); // MHz
            }
            
            std::string clock_name = "CLK" + std::to_string(clock_id);
            g_display->push_data_message(ClockUpdateMessage{
                clock_name,
                static_cast<uint64_t>(time_ns),
                clk.period_ns,
                actual_freq
            });
        }
#endif
    }
}

extern "C" void dash_update_time(int64_t raw_time) {
    g_current_time_ns = raw_to_ns(raw_time);
    
#ifdef ENABLE_GRAPH_DISPLAY
    if (g_display) {
        g_display->push_data_message(TimeUpdateMessage{
            static_cast<uint64_t>(g_current_time_ns)
        });
    }
#endif
}

extern "C" void dash_axi_write(int agent_id, bool is_master, uint32_t address) {
    if (agent_id < 0 || agent_id >= 8) return;
    
    AXIAgentStats& agent = is_master ? g_masters[agent_id] : g_slaves[agent_id];
    agent.write_count++;
    agent.has_activity = true;
    
    if (agent.write_count == 1) {
        agent.addr_min = address;
        agent.addr_max = address;
    } else {
        agent.addr_min = std::min(agent.addr_min, address);
        agent.addr_max = std::max(agent.addr_max, address);
    }
    
#ifdef ENABLE_GRAPH_DISPLAY
    if (g_display) {
        std::string agent_name = is_master ? 
            "AXI_MASTER" + std::to_string(agent_id) :
            "AXI_SLAVE" + std::to_string(agent_id);
        g_display->push_data_message(AxiUpdateMessage{
            agent_name,
            AxiTxnType::WRITE,
            address
        });
    }
#endif
}

extern "C" void dash_axi_read(int agent_id, bool is_master, uint32_t address) {
    if (agent_id < 0 || agent_id >= 8) return;
    
    AXIAgentStats& agent = is_master ? g_masters[agent_id] : g_slaves[agent_id];
    agent.read_count++;
    agent.has_activity = true;
    
    if (agent.read_count == 1 && agent.write_count == 0) {
        agent.addr_min = address;
        agent.addr_max = address;
    } else {
        agent.addr_min = std::min(agent.addr_min, address);
        agent.addr_max = std::max(agent.addr_max, address);
    }
    
#ifdef ENABLE_GRAPH_DISPLAY
    if (g_display) {
        std::string agent_name = is_master ? 
            "AXI_MASTER" + std::to_string(agent_id) :
            "AXI_SLAVE" + std::to_string(agent_id);
        g_display->push_data_message(AxiUpdateMessage{
            agent_name,
            AxiTxnType::READ,
            address
        });
    }
#endif
}

extern "C" void dash_start_display(int enable) {
#ifdef ENABLE_GRAPH_DISPLAY
    if (enable != 1) {
        std::cout << "Graphical dashboard available but disabled at runtime" << std::endl;
        std::cout << "  (run with +GRAPHICAL_DISPLAY=1 to enable)" << std::endl;
        return;
    }
    
    g_display = new DISPLAY(1280, 720, "AXI Interconnect Dashboard");
    
    // Initialize 8 AXI Masters
    for (int i = 0; i < 8; i++) {
        std::string name = "AXI_MASTER" + std::to_string(i);
        g_display->init_axi_interface(name, BoxColor::LIGHT_GREEN);
    }
    
    // Initialize 8 AXI Slaves
    for (int i = 0; i < 8; i++) {
        std::string name = "AXI_SLAVE" + std::to_string(i);
        g_display->init_axi_interface(name, BoxColor::LIGHT_RED);
    }
    
    // Initialize 4 clocks
    g_display->init_clock("CLK0");
    g_display->init_clock("CLK1");
    g_display->init_clock("CLK2");
    g_display->init_clock("CLK3");
    
    // Start display service thread
    g_display->run_display_service();
    
    std::cout << "Graphical dashboard initialized and running" << std::endl;
#else
    std::cout << "Graphical dashboard not compiled in" << std::endl;
    std::cout << "  (rebuild with GRAPHICAL_DISP_ENABLE=1 to enable)" << std::endl;
#endif
}

extern "C" void dash_final_report() {
    // Record simulation end time
    g_sim_end_time = std::chrono::steady_clock::now();
    
    // Calculate wall clock time
    auto duration = std::chrono::duration_cast<std::chrono::milliseconds>(g_sim_end_time - g_sim_start_time);
    double wall_time_sec = duration.count() / 1000.0;
    
    // Calculate actual frequencies for all clocks
    for (int i = 0; i < 4; i++) {
        calculate_actual_clock_frequency(g_clocks[i], wall_time_sec);
    }
    
    std::cout << "\n";
    std::cout << "============================================================\n";
    std::cout << "           AXI INTERCONNECT DASHBOARD REPORT\n";
    std::cout << "============================================================\n\n";
    
    // Simulation time
    std::cout << "Final Simulation Time: " << g_current_time_ns << " ns\n";
    std::cout << "Wall Clock Time: " << std::fixed << std::setprecision(3) 
              << wall_time_sec << " seconds\n\n";
    
    // Clock frequencies - showing ACTUAL observed frequencies
    std::cout << "Clock Frequencies (Actual Performance):\n";
    for (int i = 0; i < 4; i++) {
        print_clock_report(g_clocks[i]);
    }
    std::cout << "\n";
    
    // Master statistics
    std::cout << "Master Statistics:\n";
    for (int i = 0; i < 8; i++) {
        print_agent_report(g_masters[i]);
    }
    std::cout << "\n";
    
    // Slave statistics
    std::cout << "Slave Statistics:\n";
    for (int i = 0; i < 8; i++) {
        print_agent_report(g_slaves[i]);
    }
    
    std::cout << "============================================================\n";
    
#ifdef ENABLE_GRAPH_DISPLAY
    if (g_display) {
        delete g_display;
        g_display = nullptr;
    }
#endif
}
