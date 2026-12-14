/*
 * Win32ForthZ CLI — stdin line interpreter.
 * Public domain.
 */

#include "kernel_api.h"

#include <stdio.h>
#include <string.h>

int main(void) {
    if (kernel_init()) {
        fprintf(stderr, "Win32ForthZ: kernel_init failed\n");
        return 1;
    }
    printf("Win32ForthZ  32-bit ITC  CELL=4\n");
    char buf[1024];
    while (fgets(buf, sizeof buf, stdin)) {
        size_t n = strlen(buf);
        while (n && (buf[n - 1] == '\n' || buf[n - 1] == '\r')) {
            buf[--n] = 0;
        }
        if (n == 0) {
            continue;
        }
        if (kernel_eval(buf, n)) {
            fprintf(stderr, "eval failed\n");
            return 1;
        }
        printf("  ok");
        int d = kernel_data_depth();
        if (d) {
            printf("  <%d>", d);
        }
        printf("\n");
        fflush(stdout);
    }
    return 0;
}
