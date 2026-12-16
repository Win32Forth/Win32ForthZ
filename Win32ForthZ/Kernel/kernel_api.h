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
int kernel_init_path(const char *path);
int kernel_eval(const char *line, size_t n);
int kernel_data_depth(void);

void kernel_set_emit(void (*fn)(int c));
/* Character cells of the console WORDS wraps to. 0 leaves that axis unchanged. */
void kernel_set_console_size(int cols, int rows);
void kernel_set_key(int (*fn)(void));
void kernel_set_key_q(int (*fn)(void));

/* Image origin (host pointer) and size, after kernel_init. */
void *kernel_image(void);
size_t kernel_image_size(void);

/* Nested include: interpret the current TIB (used by INCLUDED/REFILL). */
int w32z_vm_interpret_tib(void);
int w32z_host_refill(void);
int w32z_host_included(const char *path);
int w32z_host_save2(uint32_t haddr, uint32_t hlen,
                    uint32_t daddr, uint32_t dlen, const char *path);
/* Pack the live dictionary into a double-clickable .app. 0 or -1. */
int w32z_host_appsave(const char *path);

#ifdef __cplusplus
}
#endif

#endif
