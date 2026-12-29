#include <stdio.h>
#include <stdlib.h>

#include "monolith.h"

void mn_runtime_error_report(char const *name) {
    fputs(name, stderr);
    fputc('\n', stderr);
}

typedef struct mn_slice_u8 {
    uint8_t *items;
    size_t length;
} mn_slice_u8;

[[noreturn]] void mn_runtime_error_panic(char const *location, mn_slice_u8 message) {
    fputs(location, stderr);
    if (message.length > 0) fwrite(message.items, 1, message.length, stderr);
    fputc('\n', stderr);
    fflush(stderr);
    _Exit(EXIT_FAILURE);
}
