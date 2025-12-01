#ifndef DASHBOARD_DPI_H
#define DASHBOARD_DPI_H

#include <cstdint>
#include <vector>
#include <string>

// ========================================================================
// Clock Frequency Calculation
// ========================================================================
// Strategy:
// - Collect 100+ clock edges (pos+neg) for each clock
// - Calculate period from 10 consecutive posedges (more accurate)
// - Display frequency in MHz and current sim time in ns

struct ClockStats {
    int clock_id;
    std::vector<int64_t> posedge_times_ns;  // Store posedge timestamps
    double period_ns;                       // Clock period
    double frequency_mhz_theoretical;       // 1000/period (theoretical)
    double frequency_mhz_actual;            // Actual observed frequency
    int64_t first_posedge_ns;              // First posedge time
    int64_t last_posedge_ns;               // Last posedge time  
    int posedge_count;                      // Total posedges seen
    bool frequency_calculated;
    
    ClockStats(int id) : clock_id(id), period_ns(0.0), 
                         frequency_mhz_theoretical(0.0), frequency_mhz_actual(0.0),
                         first_posedge_ns(0), last_posedge_ns(0), posedge_count(0),
                         frequency_calculated(false) {
        posedge_times_ns.reserve(100);
    }
};

// ========================================================================
// AXI Transaction Statistics
// ========================================================================

struct AXIAgentStats {
    int agent_id;
    bool is_master;
    uint64_t write_count;
    uint64_t read_count;
    uint32_t addr_min;
    uint32_t addr_max;
    bool has_activity;
    
    AXIAgentStats(int id, bool master) : 
        agent_id(id), is_master(master),
        write_count(0), read_count(0),
        addr_min(0xFFFFFFFF), addr_max(0),
        has_activity(false) {}
};

// ========================================================================
// DPI Function Declarations (Called from SystemVerilog)
// ========================================================================

extern "C" {

// Initialization with timescale info
// timescale_unit: 0=1s, -3=1ms, -6=1us, -9=1ns, -12=1ps, -15=1fs
// timescale_precision: same encoding (must be <= unit)
void dash_init(int timescale_unit, int timescale_precision);

// Clock edge monitoring - collect samples for frequency calculation
void dash_clock_edge(int clock_id, bool is_posedge, int64_t raw_time);

// Periodic time update (called every N cycles)
void dash_update_time(int64_t raw_time);

// AXI transaction tracking
void dash_axi_write(int agent_id, bool is_master, uint32_t address);
void dash_axi_read(int agent_id, bool is_master, uint32_t address);

// Final report at end of simulation
void dash_final_report();

// Start graphical display (if enabled at compile AND runtime)
void dash_start_display(int enable);

} // extern "C"

// ========================================================================
// Helper Functions
// ========================================================================

// Convert raw simulator time to nanoseconds
int64_t raw_to_ns(int64_t raw_time);

// Calculate clock frequency from posedge samples
void calculate_clock_frequency(ClockStats& clk);

// Print reports
void print_clock_report(const ClockStats& clk);
void print_agent_report(const AXIAgentStats& agent);
std::string get_agent_name(int agent_id, bool is_master);

#endif // DASHBOARD_DPI_H
