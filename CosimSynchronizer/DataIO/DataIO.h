// DataIO/DataIO.h
// Data exchange integrated with synchronization barrier
// Data is exchanged atomically at every sync point
#ifndef DATAIO_H
#define DATAIO_H

#include <svdpi.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <cstring>
#include <cstdint>
#include <iostream>
#include <string>
#include <atomic>

//=============================================================================
// Constants
//=============================================================================
#ifndef DATAIO_MAX_WORDS
#define DATAIO_MAX_WORDS 2048  // Max 32-bit words per channel (default: 65536 bits)
#endif

//=============================================================================
// Shared Memory for Data Exchange (per channel)
// Data is double-buffered: each side writes to its buffer, reads from other's
//=============================================================================
struct DataIOSharedMem {
    int32_t data[2][DATAIO_MAX_WORDS];  // Data buffer [instance][words]
    int num_words[2];                    // Valid word count per instance
    std::atomic<int> write_barrier;      // Barrier to sync write/read
};

//=============================================================================
// Global DataIO State
//=============================================================================
struct DataIOState {
    int instance_id;
    bool is_creator;
    std::string session;

    int shm_fd;
    DataIOSharedMem* shared;
    bool initialized;

    DataIOState() : instance_id(-1), is_creator(false), shm_fd(-1),
                    shared(nullptr), initialized(false) {}
};

extern DataIOState g_dataio_state;

//=============================================================================
// DPI Function Declarations
//=============================================================================
extern "C" {
    // Initialize DataIO (called from Cosimulator init)
    int dataio_init(int instance_id, const char* session);
    void dataio_cleanup();

    // Write data to shared buffer (called before sync barrier)
    void dataio_write(int channel, svOpenArrayHandle data, int num_words);

    // Barrier to ensure both instances have written before either reads
    void dataio_sync_barrier();

    // Read data from other instance's buffer (called after sync barrier)
    void dataio_read(int channel, svOpenArrayHandle data, int num_words);
}

//=============================================================================
// Implementation
//=============================================================================
#ifdef DATAIO_IMPL

DataIOState g_dataio_state;

extern "C" {

int dataio_init(int instance_id, const char* session) {
    DataIOState& s = g_dataio_state;

    if (s.initialized) return 0;  // Already done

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

    s.shared = (DataIOSharedMem*)mmap(nullptr, sizeof(DataIOSharedMem),
                                       PROT_READ | PROT_WRITE, MAP_SHARED,
                                       s.shm_fd, 0);
    if (s.shared == MAP_FAILED) return -3;

    if (s.is_creator) {
        memset(s.shared, 0, sizeof(DataIOSharedMem));
    }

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

    // Write to my buffer
    for (int i = 0; i < n; i++) {
        s.shared->data[me][i] = data[i];
    }
    s.shared->num_words[me] = n;
}

void dataio_sync_barrier() {
    DataIOState& s = g_dataio_state;
    if (!s.initialized || !s.shared) return;

    // Atomic fetch_add: increment and get new value
    int count = s.shared->write_barrier.fetch_add(1, std::memory_order_acq_rel) + 1;

    if (count % 2 == 1) {
        // First arrival: spin wait for second
        while (s.shared->write_barrier.load(std::memory_order_acquire) < count + 1) {
            // Spin wait
        }
    }
    // Second arrival automatically passes through
    // Both will see count=2, then reset happens

    // Reset barrier for next cycle (only one instance does this)
    if (s.instance_id == 0 && count == 2) {
        s.shared->write_barrier.store(0, std::memory_order_release);
    }
}

void dataio_read(int channel, svOpenArrayHandle data_handle, int num_words) {
    DataIOState& s = g_dataio_state;
    if (!s.initialized || !s.shared) return;

    int32_t* data = (int32_t*)svGetArrayPtr(data_handle);
    if (!data) return;

    int other = 1 - s.instance_id;
    int available = s.shared->num_words[other];
    int n = (num_words < available) ? num_words : available;

    // Read from other's buffer
    for (int i = 0; i < n; i++) {
        data[i] = s.shared->data[other][i];
    }
    // Zero remaining
    for (int i = n; i < num_words; i++) {
        data[i] = 0;
    }
}

}  // extern "C"

#endif  // DATAIO_IMPL
#endif  // DATAIO_H
