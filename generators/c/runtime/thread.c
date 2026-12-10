#define _GNU_SOURCE

#include <errno.h>
#include <limits.h>
#include <pthread.h>
#include <sched.h>
#include <string.h>
#include <unistd.h>

#if defined(__linux__)
#include <linux/futex.h>
#include <sys/syscall.h>
#else
#error "mn::thread waits and wakes through futex, which this system does not have"
#endif

#include "monolith.h"

static_assert(sizeof(pthread_t) <= sizeof(uint64_t), "mn::thread::Thread holds a pthread_t in 64 bits");

static int32_t mn_runtime_thread_error_code(int number) {
    switch (number) {
    case EAGAIN:
    case ENOMEM:
        return -1;
    case EINVAL:
        return -2;
    default:
        return -3;
    }
}

int32_t mn_runtime_thread_start(uint64_t *handle, void *(*entry)(void *), void *argument, size_t stack_size, uint8_t *stack) {
    pthread_attr_t attributes;
    int code = pthread_attr_init(&attributes);
    if (code != 0) return mn_runtime_thread_error_code(code);
    if (stack != NULL) {
        code = pthread_attr_setstack(&attributes, stack, stack_size);
    } else if (stack_size != 0) {
        code = pthread_attr_setstacksize(&attributes, stack_size);
    }
    pthread_t thread;
    if (code == 0) code = pthread_create(&thread, &attributes, entry, argument);
    pthread_attr_destroy(&attributes);
    if (code != 0) return mn_runtime_thread_error_code(code);
    *handle = 0;
    memcpy(handle, &thread, sizeof thread);
    return 0;
}

void mn_runtime_thread_join(uint64_t handle) {
    pthread_t thread;
    memcpy(&thread, &handle, sizeof thread);
    pthread_join(thread, NULL);
}

void mn_runtime_thread_wait(void *address, uint32_t expected) {
    syscall(SYS_futex, (uint32_t *)address, FUTEX_WAIT_PRIVATE, expected, NULL, NULL, 0);
}

void mn_runtime_thread_wake_one(void *address) {
    syscall(SYS_futex, (uint32_t *)address, FUTEX_WAKE_PRIVATE, 1, NULL, NULL, 0);
}

void mn_runtime_thread_wake_all(void *address) {
    syscall(SYS_futex, (uint32_t *)address, FUTEX_WAKE_PRIVATE, INT_MAX, NULL, NULL, 0);
}

size_t mn_runtime_thread_processor_count(void) {
    cpu_set_t set;
    if (sched_getaffinity(0, sizeof set, &set) == 0) {
        int count = CPU_COUNT(&set);
        if (count > 0) return (size_t)count;
    }
    long online = sysconf(_SC_NPROCESSORS_ONLN);
    return online > 0 ? (size_t)online : 1;
}
