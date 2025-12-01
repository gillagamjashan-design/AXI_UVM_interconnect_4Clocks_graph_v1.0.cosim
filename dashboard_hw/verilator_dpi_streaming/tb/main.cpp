#include "imgui_display.h"
#include <iostream>
#include <chrono>
#include <thread>
#include <random>
#include <cmath>

int main() {
    std::cout << "Starting..." << std::endl;
    DISPLAY display;

    std::cout << "Initializing interfaces..." << std::endl;
    // Initialize 8 AXI Master interfaces
    for (int i = 0; i < 8; ++i) {
        display.init_axi_interface("AXI_MASTER" + std::to_string(i), BoxColor::LIGHT_GREEN);
    }
    // Initialize 8 AXI Slave interfaces
    for (int i = 0; i < 8; ++i) {
        display.init_axi_interface("AXI_SLAVE" + std::to_string(i), BoxColor::LIGHT_RED);
    }

    // Initialize clocks with different periods (in ns)
    display.init_clock("CLK0");   // Will be ~10 MHz (100ns period)
    display.init_clock("CLK1");   // Will be ~7.14 MHz (140ns period)
    display.init_clock("CLK2");   // Will be ~16.67 MHz (60ns period)
    display.init_clock("CLK3");   // Will be ~4.55 MHz (220ns period)

    std::cout << "Starting display service..." << std::endl;
    display.run_display_service();

    std::cout << "Display service started. Entering simulation loop..." << std::endl;
    uint64_t sim_time = 0;

    // Clock periods in nanoseconds
    const uint64_t cpu_period = 100;
    const uint64_t gpu_period = 140;
    const uint64_t dma_period = 60;
    const uint64_t axi_period = 220;

    // Track last clock edge times
    uint64_t cpu_last_edge = 0;
    uint64_t gpu_last_edge = 0;
    uint64_t dma_last_edge = 0;
    uint64_t axi_last_edge = 0;

    std::random_device rd;
    std::mt19937 gen(rd());

    // Different address ranges for different AXI interfaces to show expansion
    std::uniform_int_distribution<> master_addr_dist(0x0000, 0x00FF);
    std::uniform_int_distribution<> slave_addr_dist(0x1000, 0x10FF);
    std::uniform_int_distribution<> type_dist(0, 1);

    auto start_time = std::chrono::steady_clock::now();

    uint64_t iteration = 0;

    while (display.is_running() && std::chrono::duration_cast<std::chrono::seconds>(std::chrono::steady_clock::now() - start_time).count() < 60) {
        // Advance simulation time with some variation
        uint64_t time_step = 5 + (iteration % 10); // Varies between 5-15 ns
        sim_time += time_step;

        display.push_data_message(TimeUpdateMessage{ sim_time });

        // Generate clock edges based on their periods
        if (sim_time >= cpu_last_edge + cpu_period) {
            display.push_data_message(ClockUpdateMessage{"CLK0", sim_time, 0.0});
            cpu_last_edge = sim_time;
        }

        if (sim_time >= gpu_last_edge + gpu_period) {
            display.push_data_message(ClockUpdateMessage{"CLK1", sim_time, 0.0});
            gpu_last_edge = sim_time;
        }

        if (sim_time >= dma_last_edge + dma_period) {
            display.push_data_message(ClockUpdateMessage{"CLK2", sim_time, 0.0});
            dma_last_edge = sim_time;
        }

        if (sim_time >= axi_last_edge + axi_period) {
            display.push_data_message(ClockUpdateMessage{"CLK3", sim_time, 0.0});
            axi_last_edge = sim_time;
        }

        // Generate AXI traffic - make sure ALL agents get updated
        // Masters - each gets different traffic pattern
        for (int i = 0; i < 8; ++i) {
            // Each master has different activity rate
            if (iteration % (i + 1) == 0) {
                uint32_t addr;

                // Expand address range over time to show graph expansion
                if (iteration < 100) {
                    addr = 0x0000 + (master_addr_dist(gen) & 0x00FF);  // 0x0000-0x00FF
                } else if (iteration < 200) {
                    addr = 0x0000 + (master_addr_dist(gen) & 0x01FF);  // 0x0000-0x01FF (expand)
                } else {
                    addr = 0x0000 + (master_addr_dist(gen) & 0x03FF);  // 0x0000-0x03FF (expand more)
                }

                display.push_data_message(AxiUpdateMessage{
                    "AXI_MASTER" + std::to_string(i),
                    (AxiTxnType)type_dist(gen),
                    addr
                });
            }
        }

        // Slaves - each gets different traffic pattern
        for (int i = 0; i < 8; ++i) {
            // Each slave has different activity rate
            if (iteration % (i + 2) == 0) {
                uint32_t addr;

                // Expand address range over time
                if (iteration < 100) {
                    addr = 0x1000 + (slave_addr_dist(gen) & 0x00FF);  // 0x1000-0x10FF
                } else if (iteration < 200) {
                    addr = 0x1000 + (slave_addr_dist(gen) & 0x01FF);  // 0x1000-0x11FF (expand)
                } else {
                    addr = 0x1000 + (slave_addr_dist(gen) & 0x03FF);  // 0x1000-0x13FF (expand more)
                }

                display.push_data_message(AxiUpdateMessage{
                    "AXI_SLAVE" + std::to_string(i),
                    (AxiTxnType)type_dist(gen),
                    addr
                });
            }
        }

#ifndef DISPLAY_MULTITHREADED
        display.tick();
#else
        std::this_thread::sleep_for(std::chrono::milliseconds(50));
#endif

        iteration++;
    }

    std::cout << "\nSimulation completed:" << std::endl;
    std::cout << "  Total simulation time: " << sim_time << " ns" << std::endl;
    std::cout << "  Total iterations: " << iteration << std::endl;

#ifdef DISPLAY_MULTITHREADED
    // Wait for display window to close
    std::cout << "Display still running. Close window to exit." << std::endl;
    while (display.is_running()) {
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
    }
#else
    display.stop();
#endif

    return 0;
}
