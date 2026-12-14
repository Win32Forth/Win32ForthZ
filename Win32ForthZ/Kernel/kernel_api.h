/*
 * Win32ForthZ — C ABI for the 32-bit ARM64 ITC kernel.
 * Public domain. Tom Zimmer and contributors.
 *
 * Cells are 32-bit. Forth addresses are offsets from the image origin.
 */

#ifndef WIN32FORTHZ_KERNEL_API_H
#define WIN32FORTHZ_KERNEL_API_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int kernel_init(void);
int kernel_eval(const char *line, size_t n);
int kernel_data_depth(void);

void kernel_set_emit(void (*fn)(int c));
void kernel_set_key(int (*fn)(void));
void kernel_set_key_q(int (*fn)(void));

/* Image origin (host pointer) and size, after kernel_init. */
void *kernel_image(void);
size_t kernel_image_size(void);

#ifdef __cplusplus
}
#endif

#endif
