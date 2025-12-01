#ifndef DISPLAY_H
#define DISPLAY_H

#include <string>
#include <vector>
#include <map>
#include <set>
#include <mutex>
#include <chrono>
#include <sstream>
#include <iomanip>
#include <cstdlib>
#include <cstdio> // For fprintf
#include <queue>  // For std::queue
#include <condition_variable> // For std::condition_variable
#include <variant> // For std::variant (C++17)
#include <thread> // Required for std::thread
#include <utility> // Required for std::move
#include <algorithm> // Required for std::find
#include <atomic> // For std::atomic

#include "imgui.h"
#include "imgui_impl_glfw.h"
#include "imgui_impl_opengl3.h"
#include <GLFW/glfw3.h>




// --- Time Manager (No changes) ---
class TimeManager {
public:
    static TimeManager& get() {
        static TimeManager instance;
        return instance;
    }
    void start_clock() {
        if (!is_started_) {
            start_time_ = std::chrono::steady_clock::now();
            is_started_ = true;
        }
    }
    double get_wall_time() {
        if (!is_started_) return 0.0;
        return std::chrono::duration_cast<std::chrono::duration<double>>(std::chrono::steady_clock::now() - start_time_).count();
    }
private:
    TimeManager() = default;
    std::chrono::steady_clock::time_point start_time_;
    bool is_started_ = false;
};


// --- Address Visualizer ---
enum class AxiTxnType { READ, WRITE };

class AddressVisualizerManager {
public:
    static AddressVisualizerManager& get() {
        static AddressVisualizerManager instance;
        return instance;
    }

    void init_visualizer(const std::string& name, int num_blocks = 64) {
        std::lock_guard<std::mutex> lock(mtx_);
        if (visualizers_.find(name) == visualizers_.end()) {
            visualizers_[name] = {name, num_blocks};
            viz_order_.push_back(name);
        }
    }

    void add_address_hit(const std::string& name, AxiTxnType txn_type, uint32_t address) {
        std::lock_guard<std::mutex> lock(mtx_);
        auto it = visualizers_.find(name);
        if (it != visualizers_.end()) {
            auto& viz = it->second;
            auto& channel = (txn_type == AxiTxnType::READ) ? viz.read_channel : viz.write_channel;

            // Never clear - just accumulate hits
            channel.hits.insert(address);
            if (address < channel.min_addr) channel.min_addr = address;
            if (address > channel.max_addr) channel.max_addr = address;

            // Increment read/write counts
            if (txn_type == AxiTxnType::READ) {
                viz.read_count++;
            } else {
                viz.write_count++;
            }
        }
    }

    long long get_read_count(const std::string& name) {
        std::lock_guard<std::mutex> lock(mtx_);
        auto it = visualizers_.find(name);
        if (it != visualizers_.end()) {
            return it->second.read_count;
        }
        return 0;
    }

    long long get_write_count(const std::string& name) {
        std::lock_guard<std::mutex> lock(mtx_);
        auto it = visualizers_.find(name);
        if (it != visualizers_.end()) {
            return it->second.write_count;
        }
        return 0;
    }

    void draw_visualizer_for(const std::string& name) {
        std::lock_guard<std::mutex> lock(mtx_);
        auto it = visualizers_.find(name);
        if (it == visualizers_.end()) return;

        auto& viz = it->second;
        draw_channel("READ ADDR", viz.read_channel, viz.num_blocks);
        draw_channel("WRITE ADDR", viz.write_channel, viz.num_blocks);
    }

private:
    struct AddressChannel {
        std::set<uint32_t> hits;
        uint32_t min_addr = 0xFFFFFFFF; // Initialize to max value
        uint32_t max_addr = 0;
    };

    struct Visualizer {
        std::string name;
        int num_blocks;
        AddressChannel read_channel;
        AddressChannel write_channel;
        long long read_count = 0; // Added for internal tracking
        long long write_count = 0; // Added for internal tracking
    };

    void draw_channel(const char* label, AddressChannel& channel, int num_blocks) {
        // Calculate effective min/max for scaling
        uint32_t effective_min_addr;
        uint32_t effective_max_addr;

        if (channel.min_addr == 0xFFFFFFFF) { // No addresses hit yet
            effective_min_addr = 0;
            effective_max_addr = 0;
        } else {
            effective_min_addr = channel.min_addr;
            effective_max_addr = channel.max_addr;
        }

        // No need to check range changes here - that's done in add_address_hit now
        // Hits are only cleared when range actually expands

        ImGui::Text("%s (Min: 0x%X, Max: 0x%X)", label, effective_min_addr, effective_max_addr);

        ImVec2 button_size(20, 20);
        ImVec4 hit_color(0.1f, 0.8f, 0.1f, 1.0f);
        ImVec4 miss_color(0.3f, 0.3f, 0.3f, 1.0f);

        // Avoid division by zero if range is too small
        uint32_t range = (effective_max_addr >= effective_min_addr) ? (effective_max_addr - effective_min_addr + 1) : 1;
        uint32_t block_step = (range + num_blocks - 1) / num_blocks; // Ceil division

        for (int i = 0; i < num_blocks; ++i) {
            uint32_t block_start_addr = effective_min_addr + i * block_step;
            uint32_t block_end_addr = block_start_addr + block_step - 1;
            if (block_end_addr > effective_max_addr) block_end_addr = effective_max_addr;

            bool is_hit = false;
            auto it_lower = channel.hits.lower_bound(block_start_addr);
            if (it_lower != channel.hits.end() && *it_lower <= block_end_addr) {
                is_hit = true;
            }

            ImGui::PushStyleColor(ImGuiCol_Button, is_hit ? hit_color : miss_color);

            ImGui::Button(("##" + std::string(label) + std::to_string(i)).c_str(), button_size);
            if (ImGui::IsItemHovered()) {
                 ImGui::SetTooltip("0x%X - 0x%X", block_start_addr, block_end_addr);
            }
            ImGui::SameLine();
            ImGui::PopStyleColor(1);
        }
        ImGui::NewLine();

        // Hits are kept (sticky green) unless range changes
    }

    std::mutex mtx_;
    std::map<std::string, Visualizer> visualizers_;
    std::vector<std::string> viz_order_;
};


// --- Key-Value Box Manager ---
enum class BoxColor { LIGHT_RED, LIGHT_GREEN, LIGHT_GREY };

struct ImGuiDataBox {
    std::string id, name;
    std::vector<std::string> fields, values;
    BoxColor color;
};

class ImGuiBoxManager {
public:
    static ImGuiBoxManager& get() {
        static ImGuiBoxManager instance;
        return instance;
    }

    void init_box(const std::string& name, const std::vector<std::string>& fields, BoxColor color) {
        std::lock_guard<std::mutex> lock(mtx_);
        if (boxes_.find(name) == boxes_.end()) {
            boxes_[name] = {name, name, fields, std::vector<std::string>(fields.size(), "0"), color};
            box_order_.push_back(name);
        }
    }

    void update_box_values(const std::string& name, const std::vector<std::string>& new_values) {
        std::lock_guard<std::mutex> lock(mtx_);
        auto it = boxes_.find(name);
        if (it != boxes_.end()) {
            it->second.values.assign(new_values.begin(), new_values.end());
            if (it->second.values.size() < it->second.fields.size()) {
                 it->second.values.resize(it->second.fields.size(), "(missing)");
            }
        }
    }

    void draw_box(const std::string& name) {
        std::lock_guard<std::mutex> lock(mtx_);
        auto it = boxes_.find(name);
        if (it == boxes_.end()) return; 
        
        const auto& box = it->second;
        ImGui::BeginGroup();
        ImGui::Text("%s", box.name.c_str());
        ImGui::Separator();

        if (box.name.rfind("AXI_", 0) == 0 && box.fields.size() >= 2) {
            ImGui::Text("%s: %s", box.fields[0].c_str(), box.values[0].c_str());
            ImGui::SameLine(ImGui::GetContentRegionAvail().x * 0.5f + ImGui::GetStyle().ItemInnerSpacing.x);
            ImGui::Text("%s: %s", box.fields[1].c_str(), box.values[1].c_str());
        } else {
            for (size_t i = 0; i < box.fields.size(); ++i) {
                ImGui::BulletText("%s:", box.fields[i].c_str());
                ImGui::SameLine();
                ImGui::TextUnformatted(box.values[i].c_str());
            }
        }
        ImGui::EndGroup();
    }

private:
    ImGuiBoxManager() { TimeManager::get().start_clock(); }
    ~ImGuiBoxManager() = default;
    ImGuiBoxManager(const ImGuiBoxManager&) = delete;
    ImGuiBoxManager& operator=(const ImGuiBoxManager&) = delete;

    std::mutex mtx_;
    std::map<std::string, ImGuiDataBox> boxes_;
    std::vector<std::string> box_order_;
};


// --- Message Definitions for FIFO ---
struct AxiUpdateMessage {
    std::string name;
    AxiTxnType txn_type;
    uint32_t address;
};

struct TimeUpdateMessage {
    uint64_t sim_time;
};

struct ClockUpdateMessage {
    std::string clock_name;
    uint64_t sim_time; // simulation time of this posedge (ns)
    double period_ns;  // period in ns calculated by TB (0.0 if unknown)
    double frequency_mhz_actual; // actual observed frequency in MHz based on wall clock time
};

// Using std::variant for type-safe payload (C++17)
struct DisplayMessage {
    enum Type {
        AXI_UPDATE,
        TIME_UPDATE,
        CLOCK_UPDATE,
        // Add other message types as needed
        STOP_DISPLAY // Special message to signal display thread to stop
    } type;
    std::variant<AxiUpdateMessage, TimeUpdateMessage, ClockUpdateMessage> payload; // Fixed variant types

    // Default constructor for STOP_DISPLAY
    DisplayMessage(Type t = STOP_DISPLAY) : type(t) {}

    // Constructors for other types
    DisplayMessage(AxiUpdateMessage msg) : type(AXI_UPDATE), payload(msg) {}
    DisplayMessage(TimeUpdateMessage msg) : type(TIME_UPDATE), payload(msg) {}
    DisplayMessage(ClockUpdateMessage msg) : type(CLOCK_UPDATE), payload(msg) {}
};


// --- DISPLAY Class: Encapsulates all UI and main loop logic, conditional for threading ---
class DISPLAY {
public:
    DISPLAY(int width = 1280, int height = 720, const char* title = "AXI Bus Monitor")
        : window_width(width), window_height(height), window_title(title),
          glsl_version("#version 120"), // Reverting to 120, as it was the original plan for compatibility
          boxManager(ImGuiBoxManager::get()), vizManager(AddressVisualizerManager::get()),
          timeManager(TimeManager::get()) {
        is_initialized = false; // Initialize to false, will be set true in _display_loop_entry (multi) or constructor (single)
    }

    ~DISPLAY() {
#ifdef DISPLAY_MULTITHREADED
        // Multi-threaded: stop thread and join
        should_stop_display_thread = true;
        queue_cv_.notify_one();
        if (display_thread_.joinable()) {
            display_thread_.join();
        }
#else
        // Single-threaded: cleanup directly if initialized
        if (is_initialized) {
            ImGui_ImplOpenGL3_Shutdown();
            ImGui_ImplGlfw_Shutdown();
            ImGui::DestroyContext();
            if (window) glfwDestroyWindow(window);
            glfwTerminate();
        }
#endif
    }


    // --- Public API for main.cpp to interact with the UI ---
    void init_axi_interface(const std::string& name, BoxColor color) {
        boxManager.init_box(name, {"READ", "WRITE"}, color);
        vizManager.init_visualizer(name, 8); // Explicitly set num_blocks to 8
        axi_names_display_order.push_back(name);
    }

    void init_clock(const std::string& clock_name) { // Removed initial_frequency_mhz
        // This is not thread-safe if called after display thread starts.
        // It's assumed init_clock is called during main thread setup before display_thread starts.
        // Initialize with a default frequency, will be updated by messages
        current_clock_freqs[clock_name] = 0.0f;
        clock_last_sim_times[clock_name] = 0;
        clock_prev_sim_times[clock_name] = 0; // Initialize prev sim time
        clock_names_display_order.push_back(clock_name);
    }
    
    // API for main.cpp to send data updates (thread-safe)
    void push_data_message(DisplayMessage message) {
        std::lock_guard<std::mutex> lock(queue_mtx_);
        message_queue.push(message);
#ifdef DISPLAY_MULTITHREADED
        queue_cv_.notify_one();
#endif
    }

    // API for main.cpp to run the display service
    void run_display_service() {
#ifdef DISPLAY_MULTITHREADED
        fprintf(stderr, "Launching in Multi-Threaded mode.\n"); fflush(stderr);
        display_thread_ = std::thread(&DISPLAY::_display_loop, this);
#else
        fprintf(stderr, "Launching in Single-Threaded mode.\n"); fflush(stderr);
        // In single-threaded mode, initialization is done here, loop is controlled by tick()
        if (!_init_glfw()) {
            fprintf(stderr, "DISPLAY (ST): GLFW initialization failed.\n"); fflush(stderr);
            should_stop_display_thread = true;
            return;
        }
        if (!_init_imgui()) {
            fprintf(stderr, "DISPLAY (ST): ImGui initialization failed.\n"); fflush(stderr);
            should_stop_display_thread = true;
            return;
        }
        is_initialized = true;
#endif
    }

    // --- Single-threaded API ---
#ifndef DISPLAY_MULTITHREADED
    void tick() {
        if (should_stop_display_thread || glfwWindowShouldClose(window)) {
            should_stop_display_thread = true;
            return;
        }
        
        glfwPollEvents();
        _process_messages_common();
        _draw_ui();
        glfwSwapBuffers(window);
        std::this_thread::sleep_for(std::chrono::microseconds(100));
    }

    void stop() {
        if (is_initialized) {
            ImGui_ImplOpenGL3_Shutdown();
            ImGui_ImplGlfw_Shutdown();
            ImGui::DestroyContext();
            if (window) glfwDestroyWindow(window);
            glfwTerminate();
            is_initialized = false;
        }
    }
#endif

    // API for main.cpp to check if the display is still running
    bool is_running() const {
#ifdef DISPLAY_MULTITHREADED
        return !should_stop_display_thread;
#else
        return !should_stop_display_thread && (window != nullptr && !glfwWindowShouldClose(window));
#endif
    }  

private:
    GLFWwindow* window = nullptr;
    ImGuiIO* io_ptr = nullptr; 
    ImFont* titleFont = nullptr;
    ImFont* axiFont = nullptr;
    const int window_width;
    const int window_height;
    const char* window_title;
    bool is_initialized = false; // Tracks if GLFW/ImGui are initialized (on the correct thread)
    const char* glsl_version;

    ImGuiBoxManager& boxManager;
    AddressVisualizerManager& vizManager;
    TimeManager& timeManager;

    // --- Internal state to be updated by main.cpp via messages ---
    std::vector<std::string> axi_names_display_order;
    std::map<std::string, float> current_clock_freqs;
    std::map<std::string, double> current_clock_periods; // period in ns
    std::map<std::string, uint64_t> clock_last_sim_times; // Added for frequency calculation
    std::map<std::string, uint64_t> clock_prev_sim_times; // Added for frequency calculation
    std::vector<std::string> clock_names_display_order;
    uint64_t current_time = 0;

    // --- Threading and Message Queue ---
    std::queue<DisplayMessage> message_queue;
    mutable std::mutex queue_mtx_;
    std::condition_variable queue_cv_;
    std::atomic<bool> should_stop_display_thread{false};
#ifdef DISPLAY_MULTITHREADED
    std::thread display_thread_;
#endif


    static void glfw_error_callback(int error, const char* description) {
        fprintf(stderr, "Glfw Error %d: %s\n", error, description); fflush(stderr);
    }

    std::string format_frequency(float mhz) {
        std::stringstream ss;
        if (mhz >= 1.0f) {
            ss << std::fixed << std::setprecision(1) << mhz << " MHz";
        } else {
            ss << std::fixed << std::setprecision(1) << mhz * 1000.0f << " kHz";
        }
        return ss.str();
    }

    // Helper for GLFW initialization (called on appropriate thread)
    bool _init_glfw() {
        glfwSetErrorCallback(glfw_error_callback);
        if (!glfwInit()) {
            fprintf(stderr, "Failed to initialize GLFW on display thread\n"); fflush(stderr);
            return false;
        }

        glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 2); // Request OpenGL 2.1
        glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 1);
        // Removed glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);

        window = glfwCreateWindow(window_width, window_height, window_title, NULL, NULL);
        if (window == NULL) {
            fprintf(stderr, "Failed to create GLFW window on display thread\n"); fflush(stderr);
            glfwTerminate();
            return false;
        }
        glfwMakeContextCurrent(window); // Context made current on this thread
        glfwSwapInterval(1); 
        return true;
    }

    // Helper for ImGui initialization (called on appropriate thread)
    bool _init_imgui() {
        IMGUI_CHECKVERSION();
        ImGui::CreateContext();
        ImGuiIO& io = ImGui::GetIO();
        io_ptr = &io; 
        io.IniFilename = "imgui.ini"; // Revert to current directory imgui.ini, as user prefers.
        ImGui::StyleColorsLight();

        ImGuiStyle& style = ImGui::GetStyle();
        style.ItemSpacing = ImVec2(6, 6);
        style.WindowRounding = 0.0f;
        style.ChildRounding = 0.0f;

        // --- Load Fonts ---
        // Use IMGUI_FONTS_DIR environment variable or fallback to imgui bundled fonts
        const char* fonts_dir = std::getenv("IMGUI_FONTS_DIR");
        std::string font_path;
        
        if (fonts_dir) {
            // User-specified fonts directory
            font_path = std::string(fonts_dir) + "/Roboto-Medium.ttf";
        } else {
            // Default to imgui bundled fonts directory
            const char* axi_uvm_base = std::getenv("AXI_UVM_BASE_DIR");
            if (axi_uvm_base) {
                font_path = std::string(axi_uvm_base) + "/dashboard_hw/verilator_dpi_streaming/imgui/fonts/Roboto-Medium.ttf";
            } else {
                // Fallback to relative path from dashboard_hw
                font_path = "verilator_dpi_streaming/imgui/fonts/Roboto-Medium.ttf";
            }
        }
        
        titleFont = io.Fonts->AddFontFromFileTTF(font_path.c_str(), 32.0f);
        axiFont = io.Fonts->AddFontFromFileTTF(font_path.c_str(), 18.0f);
        if (!titleFont || !axiFont) {
            fprintf(stderr, "Could not load font file from: %s\n", font_path.c_str());
            fprintf(stderr, "Using default ImGui font.\n");
            fflush(stderr);
            io.Fonts->AddFontDefault(); 
        } else {
            fprintf(stderr, "Successfully loaded fonts from: %s\n", font_path.c_str());
            fflush(stderr);
        }
        
        ImGui_ImplGlfw_InitForOpenGL(window, true);
        ImGui_ImplOpenGL3_Init(glsl_version);
        io.Fonts->Build();

        return true;
    }

    void _process_messages_common() {
        std::queue<DisplayMessage> local_queue;
        {
            std::lock_guard<std::mutex> lock(queue_mtx_);
            std::swap(local_queue, message_queue);
        }

        while (!local_queue.empty()) {
            DisplayMessage msg = local_queue.front();
            local_queue.pop();
            std::visit([this](const auto& data) {
                using T = std::decay_t<decltype(data)>;
                if constexpr (std::is_same_v<T, AxiUpdateMessage>) {
                    vizManager.add_address_hit(data.name, data.txn_type, data.address);
                    long long current_read_count = vizManager.get_read_count(data.name);
                    long long current_write_count = vizManager.get_write_count(data.name);
                    boxManager.update_box_values(data.name, {std::to_string(current_read_count), std::to_string(current_write_count)});
                } else if constexpr (std::is_same_v<T, TimeUpdateMessage>) {
                    current_time = data.sim_time;
                } else if constexpr (std::is_same_v<T, ClockUpdateMessage>) {
                    // Use actual observed frequency if available, otherwise calculate from period
                    if (data.frequency_mhz_actual > 0.0) {
                        // Use actual frequency based on wall clock time measurement
                        current_clock_freqs[data.clock_name] = static_cast<float>(data.frequency_mhz_actual);
                        current_clock_periods[data.clock_name] = data.period_ns;
                        clock_prev_sim_times[data.clock_name] = clock_last_sim_times.count(data.clock_name) ? clock_last_sim_times[data.clock_name] : 0;
                        clock_last_sim_times[data.clock_name] = data.sim_time;
                    } else if (data.period_ns > 0.0) {
                        // Fallback: Use period provided by producer if available
                        current_clock_periods[data.clock_name] = data.period_ns;
                        current_clock_freqs[data.clock_name] = static_cast<float>(1000.0 / data.period_ns);
                        // update last times as well
                        clock_prev_sim_times[data.clock_name] = clock_last_sim_times.count(data.clock_name) ? clock_last_sim_times[data.clock_name] : 0;
                        clock_last_sim_times[data.clock_name] = data.sim_time;
                    } else if (clock_last_sim_times.count(data.clock_name)) {
                        uint64_t previous_clock_sim_time = clock_last_sim_times[data.clock_name];
                        clock_prev_sim_times[data.clock_name] = previous_clock_sim_time;
                        clock_last_sim_times[data.clock_name] = data.sim_time;

                        if (data.sim_time > previous_clock_sim_time) {
                            uint64_t sim_period_ns = data.sim_time - previous_clock_sim_time;
                            if (sim_period_ns > 0) {
                                float calculated_freq_mhz = (1000.0f / static_cast<float>(sim_period_ns));
                                current_clock_freqs[data.clock_name] = calculated_freq_mhz;
                                current_clock_periods[data.clock_name] = static_cast<double>(sim_period_ns);
                            }
                        }
                    } else {
                        clock_last_sim_times[data.clock_name] = data.sim_time;
                        clock_prev_sim_times[data.clock_name] = 0;
                    }
                    if (std::find(clock_names_display_order.begin(), clock_names_display_order.end(), data.clock_name) == clock_names_display_order.end()) {
                        clock_names_display_order.push_back(data.clock_name);
                    }
                }
            }, msg.payload);

            if (msg.type == DisplayMessage::Type::STOP_DISPLAY) {
                should_stop_display_thread = true;
            }
        }
    }


    void _draw_ui() { 
        ImGui_ImplOpenGL3_NewFrame();
        ImGui_ImplGlfw_NewFrame();
        ImGui::NewFrame();
        
        ImGui::SetNextWindowPos(ImVec2(0, 0));
        ImGui::SetNextWindowSize(io_ptr->DisplaySize);
        ImGui::Begin("Monitor", NULL, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoBringToFrontOnFocus);

        // --- Draw Top "Critical Info" Panel ---
        ImGui::BeginChild("CriticalInfo", ImVec2(0, ImGui::GetFontSize() * 5.0f), true);
        ImGui::PushFont(titleFont);
        ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(0.0f, 0.0f, 0.5f, 1.0f)); 
        
        ImGui::Columns(2, "InfoColumns");
        // Left side: Wall Clock & Sim Time
        ImGui::Text("Wall Time: %.2fs", timeManager.get_wall_time());
        ImGui::Text("Sim Time: %lluns", (unsigned long long)current_time); // Use internal current_time
        
        ImGui::NextColumn();
        // Right side: Clock Frequencies (dynamic)
        int clock_col = 0;
        ImGui::PushFont(axiFont); // smaller font for clock values (~0.8x)
        for (const auto& clock_name : clock_names_display_order) {
            float freq = current_clock_freqs.count(clock_name) ? current_clock_freqs[clock_name] : 0.0f;
            double period = current_clock_periods.count(clock_name) ? current_clock_periods[clock_name] : 0.0;
            ImGui::Text("%s: %s (%.2f ns)", clock_name.c_str(), format_frequency(freq).c_str(), period);
            if (clock_col % 2 == 0 && clock_col < clock_names_display_order.size() - 1) {
                ImGui::SameLine(ImGui::GetColumnWidth() * 0.5f + ImGui::GetStyle().ItemInnerSpacing.x);
            }
            clock_col++;
        }
        ImGui::PopFont();

        ImGui::Columns(1);
        ImGui::PopStyleColor();
        ImGui::PopFont();
        ImGui::EndChild();
        
        // --- Draw AXI interfaces in a 3-column table ---
        if (ImGui::BeginTable("AXI_Grid", 3, ImGuiTableFlags_BordersInnerV | ImGuiTableFlags_SizingStretchSame)) {
            for (const auto& name : axi_names_display_order) { // Use internal axi_names
                ImGui::TableNextColumn();
                ImGui::PushID(name.c_str());
                
                ImGui::PushFont(axiFont);
                boxManager.draw_box(name);
                vizManager.draw_visualizer_for(name);
                ImGui::PopFont();
                
                ImGui::PopID();
            }
            ImGui::EndTable();
        }

        ImGui::End();
        ImGui::Render();

        int display_w, display_h;
        glfwGetFramebufferSize(window, &display_w, &display_h);
        glViewport(0, 0, display_w, display_h);
        ImGuiStyle& style = ImGui::GetStyle();
        glClearColor(style.Colors[ImGuiCol_WindowBg].x, style.Colors[ImGuiCol_WindowBg].y, style.Colors[ImGuiCol_WindowBg].z, style.Colors[ImGuiCol_WindowBg].w);
        glClear(GL_COLOR_BUFFER_BIT);
        ImGui_ImplOpenGL3_RenderDrawData(ImGui::GetDrawData());
    }

#ifdef DISPLAY_MULTITHREADED
    // Multi-threaded display loop (runs in separate thread)
    void _display_loop() {
        // Initialize GLFW and ImGui on this thread
        if (!_init_glfw()) {
            fprintf(stderr, "DISPLAY (MT): GLFW initialization failed.\n"); fflush(stderr);
            should_stop_display_thread = true;
            return;
        }
        if (!_init_imgui()) {
            fprintf(stderr, "DISPLAY (MT): ImGui initialization failed.\n"); fflush(stderr);
            should_stop_display_thread = true;
            return;
        }
        is_initialized = true;

        // Main loop
        while (!should_stop_display_thread && !glfwWindowShouldClose(window)) {
            glfwPollEvents();
            _process_messages_common();
            _draw_ui();
            glfwSwapBuffers(window);
            std::this_thread::sleep_for(std::chrono::milliseconds(16)); // ~60 FPS
        }

        // Signal that display is stopping
        should_stop_display_thread = true;

        // Cleanup
        ImGui_ImplOpenGL3_Shutdown();
        ImGui_ImplGlfw_Shutdown();
        ImGui::DestroyContext();
        if (window) glfwDestroyWindow(window);
        glfwTerminate();
        is_initialized = false;
    }
#endif

}; // End of DISPLAY class

#endif // DISPLAY_H