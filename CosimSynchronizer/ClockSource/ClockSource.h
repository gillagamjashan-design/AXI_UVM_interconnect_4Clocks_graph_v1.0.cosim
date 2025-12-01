// ClockSource/ClockSource.h
// Clock prediction library - tracks registered clocks and predicts next edge times
// Used by Synchronizer to know when clocks will toggle
#ifndef CLOCKSOURCE_H
#define CLOCKSOURCE_H

#include <svdpi.h>
#include <vector>
#include <string>
#include <queue>
#include <iostream>

//=============================================================================
// Edge Filter Mode (Global for all clocks)
//=============================================================================
enum EdgeFilterMode {
    EDGE_BOTH = 0,   // Sync on both rising and falling edges (default)
    EDGE_POS = 1,    // Sync on rising edges only
    EDGE_NEG = 2     // Sync on falling edges only
};

//=============================================================================
// Clock Information
//=============================================================================
struct ClockInfo {
    std::string name;
    int high_time;
    int low_time;
    bool current_val;
    long long next_edge_time;
};

//=============================================================================
// Edge Prediction (for priority queue)
//=============================================================================
struct ClockEdge {
    long long time;
    std::string clock_name;
    bool rising;  // true = rising edge, false = falling edge

    bool operator>(const ClockEdge& other) const {
        return time > other.time;
    }
};

//=============================================================================
// Global Clock State
//=============================================================================
extern std::vector<ClockInfo> g_clocks;
extern std::priority_queue<ClockEdge, std::vector<ClockEdge>, std::greater<ClockEdge>> g_clock_queue;
extern EdgeFilterMode g_global_edge_filter;  // Global edge filter for all clocks

//=============================================================================
// API Functions
//=============================================================================
// Get next predicted clock edge time, advancing the prediction queue
// Returns the next edge time (-1 if none)
long long clock_get_next_edge_time();

//=============================================================================
// DPI Function Declaration
//=============================================================================
extern "C" {
    void clock_register(const char* name, int high_time, int low_time, svBit start_val);
    void clock_set_global_edge_filter(int mode);  // Set global edge filter: 0=BOTH, 1=POS, 2=NEG
}

//=============================================================================
// Implementation
//=============================================================================
#ifdef CLOCKSOURCE_IMPL

std::vector<ClockInfo> g_clocks;
std::priority_queue<ClockEdge, std::vector<ClockEdge>, std::greater<ClockEdge>> g_clock_queue;
EdgeFilterMode g_global_edge_filter = EDGE_BOTH;  // Default: sync on both edges

long long clock_get_next_edge_time() {
    if (g_clock_queue.empty()) return -1;

    // Get current edge
    ClockEdge edge = g_clock_queue.top();
    g_clock_queue.pop();

    // Find the clock
    ClockInfo* clk_ptr = nullptr;
    for (auto& clk : g_clocks) {
        if (clk.name == edge.clock_name) {
            clk_ptr = &clk;
            break;
        }
    }

    if (!clk_ptr) return -1;  // Clock not found

    // Check if this edge should be filtered out based on global filter
    bool skip_edge = false;
    if (g_global_edge_filter == EDGE_POS && !edge.rising) {
        skip_edge = true;  // POS mode: skip falling edges
    } else if (g_global_edge_filter == EDGE_NEG && edge.rising) {
        skip_edge = true;  // NEG mode: skip rising edges
    }

    // Update clock state and schedule next edge
    clk_ptr->current_val = edge.rising;
    if (edge.rising) {
        // After rising edge, next is falling edge after high_time
        clk_ptr->next_edge_time = edge.time + clk_ptr->high_time;
        g_clock_queue.push({clk_ptr->next_edge_time, clk_ptr->name, false});
    } else {
        // After falling edge, next is rising edge after low_time
        clk_ptr->next_edge_time = edge.time + clk_ptr->low_time;
        g_clock_queue.push({clk_ptr->next_edge_time, clk_ptr->name, true});
    }

    // If this edge should be skipped, get the next one recursively
    if (skip_edge) {
        return clock_get_next_edge_time();
    }

    return edge.time;
}

extern "C" {

void clock_register(const char* name, int high_time, int low_time, svBit start_val) {
    ClockInfo clk;
    clk.name = name;
    clk.high_time = high_time;
    clk.low_time = low_time;
    clk.current_val = start_val;

    // Calculate first edge time
    if (start_val) {
        // Starts high, first edge is falling after high_time
        clk.next_edge_time = high_time;
        g_clock_queue.push({high_time, name, false});
    } else {
        // Starts low, first edge is rising after low_time
        clk.next_edge_time = low_time;
        g_clock_queue.push({low_time, name, true});
    }

    g_clocks.push_back(clk);

    std::cout << "[ClockSource] Registered: " << name
              << " (high=" << high_time << ", low=" << low_time
              << ", start=" << (start_val ? 1 : 0)
              << ", first_edge@" << clk.next_edge_time << ")" << std::endl;
}

void clock_set_global_edge_filter(int mode) {
    g_global_edge_filter = static_cast<EdgeFilterMode>(mode);
    const char* mode_str = (mode == EDGE_POS) ? "POS only" :
                           (mode == EDGE_NEG) ? "NEG only" : "BOTH";
    std::cout << "[ClockSource] Global edge filter set to: " << mode_str << " (applies to all clocks)" << std::endl;
}

}  // extern "C"

#endif  // CLOCKSOURCE_IMPL
#endif  // CLOCKSOURCE_H
