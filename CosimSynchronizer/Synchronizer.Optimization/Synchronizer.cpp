// Synchronizer/Synchronizer.cpp
// Unified DPI implementation for co-simulation

#include "Synchronizer.h"
#include "ClockSource.h"
#include "DataIO.h"

#include <iostream>
#include <string>
#include <cstring>
#include <chrono>
#include <atomic>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <linux/futex.h>
#include <sys/syscall.h>
#include <climits>
#include <vector>
#include <queue>

//=============================================================================
// Global State
//=============================================================================
enum SyncMode {
    MODE_NONE,
    MODE_LOCKSTEP,
    MODE_SEMLOCK
};
static SyncMode g_sync_mode = MODE_NONE;

//=============================================================================
// Implementations from common_impl.cpp and dpi_timer.cpp
//=============================================================================
#define CLOCKSOURCE_IMPL
#define DATAIO_IMPL

// From ClockSource.h
std::vector<ClockInfo> g_clocks;
std::priority_queue<ClockEdge, std::vector<ClockEdge>, std::greater<ClockEdge>> g_clock_queue;
EdgeFilterMode g_global_edge_filter = EDGE_BOTH;

long long clock_get_next_edge_time() {
    if (g_clock_queue.empty()) return -1;
    ClockEdge edge = g_clock_queue.top();
    g_clock_queue.pop();
    ClockInfo* clk_ptr = nullptr;
    for (auto& clk : g_clocks) {
        if (clk.name == edge.clock_name) {
            clk_ptr = &clk;
            break;
        }
    }
    if (!clk_ptr) return -1;
    bool skip_edge = false;
    if (g_global_edge_filter == EDGE_POS && !edge.rising) skip_edge = true;
    else if (g_global_edge_filter == EDGE_NEG && edge.rising) skip_edge = true;
    clk_ptr->current_val = edge.rising;
    if (edge.rising) {
        clk_ptr->next_edge_time = edge.time + clk_ptr->high_time;
        g_clock_queue.push({clk_ptr->next_edge_time, clk_ptr->name, false});
    } else {
        clk_ptr->next_edge_time = edge.time + clk_ptr->low_time;
        g_clock_queue.push({clk_ptr->next_edge_time, clk_ptr->name, true});
    }
    if (skip_edge) return clock_get_next_edge_time();
    return edge.time;
}

extern "C" {
void clock_register(const char* name, int high_time, int low_time, svBit start_val) {
    ClockInfo clk;
    clk.name = name;
    clk.high_time = high_time;
    clk.low_time = low_time;
    clk.current_val = start_val;
    if (start_val) {
        clk.next_edge_time = high_time;
        g_clock_queue.push({high_time, name, false});
    } else {
        clk.next_edge_time = low_time;
        g_clock_queue.push({low_time, name, true});
    }
    g_clocks.push_back(clk);
    std::cout << "[ClockSource] Registered: " << name << " (high=" << high_time << ", low=" << low_time << ", start=" << (start_val ? 1 : 0) << ", first_edge@" << clk.next_edge_time << ")" << std::endl;
}
void clock_set_global_edge_filter(int mode) {
    g_global_edge_filter = static_cast<EdgeFilterMode>(mode);
    const char* mode_str = (mode == EDGE_POS) ? "POS only" : (mode == EDGE_NEG) ? "NEG only" : "BOTH";
    std::cout << "[ClockSource] Global edge filter set to: " << mode_str << " (applies to all clocks)" << std::endl;
}
} // extern "C" 


// From DataIO.h
DataIOState g_dataio_state;
extern "C" {
int dataio_init(int instance_id, const char* session) {
    DataIOState& s = g_dataio_state;
    if (s.initialized) return 0;
    s.instance_id = instance_id;
    s.session = session;
    s.is_creator = (instance_id == 0);
    std::string shm_name = "/" + s.session + "_data";
    if (s.is_creator) {
        shm_unlink(shm_name.c_str());
        s.shm_fd = shm_open(shm_name.c_str(), O_CREAT | O_RDWR, 0666);
        if (s.shm_fd == -1) return -1;
        ftruncate(s.shm_fd, sizeof(DataIOSharedMem));
    } else {
        for (int i = 0; i < 100; i++) {
            s.shm_fd = shm_open(shm_name.c_str(), O_RDWR, 0666);
            if (s.shm_fd != -1) break;
            usleep(10000);
        }
        if (s.shm_fd == -1) return -2;
    }
    s.shared = (DataIOSharedMem*)mmap(nullptr, sizeof(DataIOSharedMem), PROT_READ | PROT_WRITE, MAP_SHARED, s.shm_fd, 0);
    if (s.shared == MAP_FAILED) return -3;
    if (s.is_creator) memset(s.shared, 0, sizeof(DataIOSharedMem));
    s.initialized = true;
    std::cout << "[DataIO] Instance " << instance_id << " ready" << std::endl;
    return 0;
}
void dataio_cleanup() {
    DataIOState& s = g_dataio_state;
    if (!s.initialized) return;
    if (s.shared) munmap(s.shared, sizeof(DataIOSharedMem));
    if (s.shm_fd != -1) close(s.shm_fd);
    if (s.is_creator) {
        std::string shm_name = "/" + s.session + "_data";
        shm_unlink(shm_name.c_str());
    }
    s.initialized = false;
}
void dataio_write(int channel, svOpenArrayHandle data_handle, int num_words) {
    DataIOState& s = g_dataio_state;
    if (!s.initialized || !s.shared) return;
    int32_t* data = (int32_t*)svGetArrayPtr(data_handle);
    if (!data) return;
    int me = s.instance_id;
    int n = (num_words > DATAIO_MAX_WORDS) ? DATAIO_MAX_WORDS : num_words;
    
    // Optimized: Only write changed words
    bool any_changed = false;
    for (int i = 0; i < n; i++) {
        if (s.shared->data[me][i] != data[i]) {
            s.shared->data[me][i] = data[i];
            any_changed = true;
        }
    }
    
    // Update count only if changed
    if (s.shared->num_words[me] != n) {
        s.shared->num_words[me] = n;
        any_changed = true;
    }
    
    // Zero cost if no changes
    (void)any_changed;  // Can be used for statistics if needed
}
void dataio_read(int channel, svOpenArrayHandle data_handle, int num_words) {
    DataIOState& s = g_dataio_state;
    if (!s.initialized || !s.shared) return;
    int32_t* data = (int32_t*)svGetArrayPtr(data_handle);
    if (!data) return;
    int other = 1 - s.instance_id;
    int available = s.shared->num_words[other];
    int n = (num_words < available) ? num_words : available;
    for (int i = 0; i < n; i++) data[i] = s.shared->data[other][i];
    for (int i = n; i < num_words; i++) data[i] = 0;
}

void dataio_sync_barrier() {
    // Simple solution: just call the existing cosim_sync barrier again
    // This ensures both sides have written before either reads
    if (g_sync_mode == MODE_LOCKSTEP) {
        lockstep_cosim_sync_impl(0);  // Time doesn't matter for this barrier
    } else if (g_sync_mode == MODE_SEMLOCK) {
        semlock_cosim_sync_impl(0);   // Time doesn't matter for this barrier
    }
}
} // extern "C" 

// from dpi_timer.cpp
static long long g_timer_counter = 0;
static std::chrono::time_point<std::chrono::high_resolution_clock> g_timer_start_time;
extern "C" {
void start_timer() { g_timer_start_time = std::chrono::high_resolution_clock::now(); }
void increment_counter() { g_timer_counter++; }
void stop_timer() {
    auto end_time = std::chrono::high_resolution_clock::now();
    auto duration_ns = std::chrono::duration_cast<std::chrono::nanoseconds>(end_time - g_timer_start_time).count();
    if (duration_ns > 0) {
        double duration_s = duration_ns / 1e9;
        double frequency_mhz = (g_timer_counter / duration_s) / 1e6;
        std::cout << "[TIMER] Frequency: " << frequency_mhz << " MHz\n";
    }
}
} // extern "C" 

//=============================================================================
// Lock-step implementation
//=============================================================================
namespace lockstep {
    struct SyncSharedMem {
        std::atomic<int64_t> time[2];
        std::atomic<int> arrive;
        std::atomic<int> depart;
        std::atomic<int> epoch;
        std::atomic<int> done;
        std::atomic<int64_t> next_time;  // Shared next clock edge time
    };
    struct SyncState {
        int instance_id;
        bool is_creator;
        std::string session;
        int shm_fd;
        SyncSharedMem* shared;
        int local_epoch;
        bool initialized;
        SyncState() : instance_id(-1), is_creator(false), shm_fd(-1), shared(nullptr), local_epoch(0), initialized(false) {}
    };
    static SyncState g_sync_state;
    static long long g_clock_edge_counter = 0;
    static std::chrono::time_point<std::chrono::high_resolution_clock> g_start_time;

    static inline int futex_wait(std::atomic<int>* addr, int expected) { return syscall(SYS_futex, addr, FUTEX_WAIT, expected, nullptr, nullptr, 0); }
    static inline int futex_wake(std::atomic<int>* addr) { return syscall(SYS_futex, addr, FUTEX_WAKE, INT_MAX, nullptr, nullptr, 0); }
    static inline void cpu_pause() {
        #if defined(__x86_64__) || defined(__i386__)
        __builtin_ia32_pause();
        #elif defined(__aarch64__)
        asm volatile("yield");
        #endif
    }
}

void lockstep_cosim_init_impl(int instance_id, const char* session) {

    lockstep::SyncState& s = lockstep::g_sync_state;

    if (s.initialized) return;

    s.instance_id = instance_id;

    s.session = session;

    s.is_creator = (instance_id == 0);

    s.local_epoch = 0;

    if (s.is_creator) lockstep::g_start_time = std::chrono::high_resolution_clock::now();

    std::string shm_name = "/" + s.session + "_shm_lockstep";

    if (s.is_creator) {

        shm_unlink(shm_name.c_str());

        s.shm_fd = shm_open(shm_name.c_str(), O_CREAT | O_RDWR, 0666);

        if (s.shm_fd != -1) ftruncate(s.shm_fd, sizeof(lockstep::SyncSharedMem));

    } else {

        for (int i = 0; i < 100; i++) {

            s.shm_fd = shm_open(shm_name.c_str(), O_RDWR, 0666);

            if (s.shm_fd != -1) break;

            usleep(10000);

        }

    }

    s.shared = (lockstep::SyncSharedMem*)mmap(nullptr, sizeof(lockstep::SyncSharedMem), PROT_READ | PROT_WRITE, MAP_SHARED, s.shm_fd, 0);

    if (s.is_creator) new (s.shared) lockstep::SyncSharedMem();

    s.initialized = true;

    std::cout << "[Sync] Instance " << instance_id << " ready (LOCKSTEP)" << std::endl;

}



void lockstep_cosim_cleanup_impl() {

    lockstep::SyncState& s = lockstep::g_sync_state;

    if (!s.initialized) return;

    if (s.shared) {

        s.shared->done.store(1);

        lockstep::futex_wake(&s.shared->arrive);

        lockstep::futex_wake(&s.shared->depart);

        munmap((void*)s.shared, sizeof(lockstep::SyncSharedMem));

    }

    if (s.is_creator) {

        auto end_time = std::chrono::high_resolution_clock::now();

        auto duration_ns = std::chrono::duration_cast<std::chrono::nanoseconds>(end_time - lockstep::g_start_time).count();

        if (duration_ns > 0) {

            double duration_s = duration_ns / 1e9;

            double frequency_mhz = (lockstep::g_clock_edge_counter / duration_s) / 1e6;

            std::cout << "[Sync] clock_get_next_edge_time frequency: " << frequency_mhz << " MHz" << std::endl;

        }

    }

    if (s.shm_fd != -1) close(s.shm_fd);

    if (s.is_creator) shm_unlink(("/" + s.session + "_shm_lockstep").c_str());

    s.initialized = false;

}



long long lockstep_cosim_sync_impl(long long current_time) {

    lockstep::SyncState& s = lockstep::g_sync_state;

    if (!s.initialized || !s.shared) return -1;

    lockstep::SyncSharedMem* shm = s.shared;

    int me = s.instance_id;

    if (shm->done.load(std::memory_order_acquire)) return -1;

    shm->time[me].store(current_time, std::memory_order_release);

    int arrived = shm->arrive.fetch_add(1, std::memory_order_acq_rel) + 1;

    if (arrived == 1) {

        int spin = 0;

        while (shm->arrive.load(std::memory_order_acquire) < 2) {

            if (shm->done.load(std::memory_order_acquire)) return -1;

            if (++spin > 1000) { lockstep::futex_wait(&shm->arrive, 1); spin = 0; }

            lockstep::cpu_pause();

        }

    } else {

        lockstep::futex_wake(&shm->arrive);

    }

    shm->depart.fetch_add(1, std::memory_order_acq_rel);

    if (me == 0) {

        int spin = 0;

        while (shm->depart.load(std::memory_order_acquire) < 2) {

            if (shm->done.load(std::memory_order_acquire)) return -1;

            if (++spin > 1000) { lockstep::futex_wait(&shm->depart, 1); spin = 0; }

            lockstep::cpu_pause();

        }

        // Compute next time before releasing epoch
        long long next_time = clock_get_next_edge_time();
        if (next_time != -1) lockstep::g_clock_edge_counter++;
        shm->next_time.store(next_time, std::memory_order_release);

        shm->arrive.store(0, std::memory_order_release);

        shm->depart.store(0, std::memory_order_release);

        shm->epoch.fetch_add(1, std::memory_order_release);

        lockstep::futex_wake(&shm->epoch);

        s.local_epoch++;
        return next_time;

    } else {

        lockstep::futex_wake(&shm->depart);

        int expected = s.local_epoch + 1;

        int spin = 0;

        while (shm->epoch.load(std::memory_order_acquire) < expected) {

            if (shm->done.load(std::memory_order_acquire)) return -1;

            if (++spin > 1000) { lockstep::futex_wait(&shm->epoch, s.local_epoch); spin = 0; }

            lockstep::cpu_pause();

        }

        s.local_epoch++;

        // Instance 1 reads the next time from instance 0 (after epoch sync)
        long long next_time = shm->next_time.load(std::memory_order_acquire);
        return next_time;

    }

}

//=============================================================================
// Sem-lock implementation
//=============================================================================
namespace semlock {
    struct SemlockSyncSharedMem {
        std::atomic<int64_t> time[2];
        std::atomic<int64_t> data_ready_epoch[2];
        std::atomic<int> done;
        std::atomic<int64_t> next_time;  // Shared next clock edge time
    };
    struct SemlockSyncState {
        int instance_id;
        bool is_creator;
        std::string session;
        int shm_fd;
        SemlockSyncSharedMem* shared;
        int64_t local_epoch;
        bool initialized;
        uint64_t total_syncs;
        uint64_t blocked_syncs;
        SemlockSyncState() : instance_id(-1), is_creator(false), shm_fd(-1), shared(nullptr), local_epoch(0), initialized(false), total_syncs(0), blocked_syncs(0) {}
    };
    static SemlockSyncState g_semlock_sync_state;
    static long long g_semlock_clock_edge_counter = 0;
    static std::chrono::time_point<std::chrono::high_resolution_clock> g_semlock_start_time;

    static inline int futex_wait(std::atomic<int64_t>* addr, int64_t expected) { return syscall(SYS_futex, addr, FUTEX_WAIT, expected, nullptr, nullptr, 0); }
    static inline int futex_wake(std::atomic<int64_t>* addr) { return syscall(SYS_futex, addr, FUTEX_WAKE, INT_MAX, nullptr, nullptr, 0); }
    static inline void cpu_pause() {
        #if defined(__x86_64__) || defined(__i386__)
        __builtin_ia32_pause();
        #elif defined(__aarch64__)
        asm volatile("yield");
        #endif
    }
}

void semlock_cosim_init_impl(int instance_id, const char* session) {
    semlock::SemlockSyncState& s = semlock::g_semlock_sync_state;
    if (s.initialized) return;
    s.instance_id = instance_id;
    s.session = session;
    s.is_creator = (instance_id == 0);
    s.local_epoch = 0;
    if (s.is_creator) semlock::g_semlock_start_time = std::chrono::high_resolution_clock::now();
    std::string shm_name = "/" + s.session + "_shm_semlock";
    if (s.is_creator) {
        shm_unlink(shm_name.c_str());
        s.shm_fd = shm_open(shm_name.c_str(), O_CREAT | O_RDWR, 0666);
        if (s.shm_fd != -1) ftruncate(s.shm_fd, sizeof(semlock::SemlockSyncSharedMem));
    } else {
        for (int i = 0; i < 100; i++) {
            s.shm_fd = shm_open(shm_name.c_str(), O_RDWR, 0666);
            if (s.shm_fd != -1) break;
            usleep(10000);
        }
    }
    s.shared = (semlock::SemlockSyncSharedMem*)mmap(nullptr, sizeof(semlock::SemlockSyncSharedMem), PROT_READ | PROT_WRITE, MAP_SHARED, s.shm_fd, 0);
    if (s.is_creator) new (s.shared) semlock::SemlockSyncSharedMem();
    s.initialized = true;
    std::cout << "[Sync] Instance " << instance_id << " ready (SEMLOCK)" << std::endl;
}

void semlock_cosim_cleanup_impl() {
    semlock::SemlockSyncState& s = semlock::g_semlock_sync_state;
    if (!s.initialized) return;
    if (s.shared) {
        s.shared->done.store(1);
        semlock::futex_wake(&s.shared->data_ready_epoch[0]);
        semlock::futex_wake(&s.shared->data_ready_epoch[1]);
        munmap((void*)s.shared, sizeof(semlock::SemlockSyncSharedMem));
    }
    if (s.is_creator) {
        auto end_time = std::chrono::high_resolution_clock::now();
        auto duration_ns = std::chrono::duration_cast<std::chrono::nanoseconds>(end_time - semlock::g_semlock_start_time).count();
        if (duration_ns > 0) {
            double duration_s = duration_ns / 1e9;
            double frequency_mhz = (semlock::g_semlock_clock_edge_counter / duration_s) / 1e6;
            double block_percent = (s.total_syncs > 0) ? (100.0 * s.blocked_syncs / s.total_syncs) : 0.0;
            std::cout << "[Sync_Fast] clock_get_next_edge_time frequency: " << frequency_mhz << " MHz\n";
            std::cout << "[Sync_Fast] Blocked: " << s.blocked_syncs << "/" << s.total_syncs << " (" << block_percent << "%)" << std::endl;
        }
    }
    if (s.shm_fd != -1) close(s.shm_fd);
    if (s.is_creator) shm_unlink( ("/" + s.session + "_shm_semlock").c_str());
    s.initialized = false;
}

long long semlock_cosim_sync_impl(long long current_time) {
    semlock::SemlockSyncState& s = semlock::g_semlock_sync_state;
    if (!s.initialized || !s.shared) return -1;
    semlock::SemlockSyncSharedMem* shm = s.shared;
    int me = s.instance_id;
    int other = 1 - me;
    if (shm->done.load(std::memory_order_acquire)) return -1;
    s.total_syncs++;

    // Only instance 0 computes next time before publishing epoch
    long long next_time;
    if (me == 0) {
        next_time = clock_get_next_edge_time();
        if (next_time != -1) semlock::g_semlock_clock_edge_counter++;
        shm->next_time.store(next_time, std::memory_order_release);
    }

    shm->time[me].store(current_time, std::memory_order_release);
    shm->data_ready_epoch[me].store(s.local_epoch, std::memory_order_release);
    semlock::futex_wake(&shm->data_ready_epoch[me]);
    int64_t other_epoch = shm->data_ready_epoch[other].load(std::memory_order_acquire);
    if (other_epoch < s.local_epoch) {
        s.blocked_syncs++;
        int spin = 0;
        while (shm->data_ready_epoch[other].load(std::memory_order_acquire) < s.local_epoch) {
            if (shm->done.load(std::memory_order_acquire)) return -1;
            if (++spin > 1000) {
                semlock::futex_wait(&shm->data_ready_epoch[other], other_epoch);
                spin = 0;
                other_epoch = shm->data_ready_epoch[other].load(std::memory_order_acquire);
            }
            semlock::cpu_pause();
        }
    }
    s.local_epoch++;

    // Instance 1 reads the next time from instance 0 (after sync)
    if (me != 0) {
        next_time = shm->next_time.load(std::memory_order_acquire);
    }

    return next_time;
}

//=============================================================================
// Public DPI implementation
//=============================================================================
extern "C" {
int cosim_init(int instance_id, const char* session, const char* sync_mode_str) {
    // Always sync on both edges
    g_global_edge_filter = EDGE_BOTH;

    if (strcmp(sync_mode_str, "LOCKSTEP") == 0) {
        g_sync_mode = MODE_LOCKSTEP;
        lockstep_cosim_init_impl(instance_id, session);
    } else if (strcmp(sync_mode_str, "SEMLOCK") == 0) {
        g_sync_mode = MODE_SEMLOCK;
        semlock_cosim_init_impl(instance_id, session);
    } else {
        return -1; // Invalid mode
    }
    dataio_init(instance_id, session);
    std::cout << "[Cosim] Edge filter: BOTH (always sync on both edges)" << std::endl;
    return 0;
}

void cosim_cleanup() {
    if (g_sync_mode == MODE_LOCKSTEP) {
        lockstep_cosim_cleanup_impl();
    } else if (g_sync_mode == MODE_SEMLOCK) {
        semlock_cosim_cleanup_impl();
    }
    dataio_cleanup();
}

long long cosim_sync(long long current_time) {
    if (g_sync_mode == MODE_LOCKSTEP) {
        return lockstep_cosim_sync_impl(current_time);
    } else if (g_sync_mode == MODE_SEMLOCK) {
        return semlock_cosim_sync_impl(current_time);
    }
    return -1;
}
}