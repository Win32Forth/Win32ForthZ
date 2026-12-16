/*
 * Win32ForthZ — one-line eval of tkernel.img (the app console path).
 * Public domain.
 *
 * Usage: w32z_eval build/tkernel.img "2 3 + ." "INCLUDE ..."
 * Does not enter COLD/QUIT.
 */

#include "kernel_api.h"

#include <stdio.h>
#include <string.h>

static void cli_emit(int c) {
    putchar(c);
}

int main(int argc, char **argv) {
    const char *img;
    int i;

    setvbuf(stdout, NULL, _IONBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);

    img = (argc > 1) ? argv[1] : "build/tkernel.img";
    kernel_set_emit(cli_emit);
    if (kernel_init_path(img) != 0)
        return 1;
    for (i = 2; i < argc; i++) {
        kernel_eval(argv[i], strlen(argv[i]));
        if (i + 1 < argc)
            putchar('\n');
    }
    return 0;
}
