/*
 * Win32ForthZ — image allocator and host hooks.
 * Public domain.
 *
 * The Forth image is a single RW region. Bootstrap CODE lives in .text;
 * CFA cells hold offsets from that code origin (Apple Silicon W^X).
 */

#include "kernel_api.h"

#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>

#if defined(__APPLE__)
#include <sys/mman.h>
#include <pthread.h>
#include <libkern/OSCacheControl.h>
#ifndef MAP_JIT
#define MAP_JIT 0x0800
#endif
#endif

#ifndef IMAGE_SIZE
#define IMAGE_SIZE (16u * 1024u * 1024u)
#endif

static void (*emit_fn)(int c);
static int (*key_fn)(void);
static int (*keyq_fn)(void);

void *g_image;
size_t g_image_size = IMAGE_SIZE;

void kernel_set_emit(void (*fn)(int c)) { emit_fn = fn; }
void kernel_set_key(int (*fn)(void)) { key_fn = fn; }
void kernel_set_key_q(int (*fn)(void)) { keyq_fn = fn; }

void *kernel_image(void) { return g_image; }
size_t kernel_image_size(void) { return g_image_size; }

void w32z_host_emit(int c) {
    if (emit_fn) emit_fn(c);
    else {
        putchar(c);
        if (c == '\n') fflush(stdout);
    }
}

int w32z_host_key(void) {
    if (key_fn) return key_fn();
    return getchar();
}

int w32z_host_keyq(void) {
    if (keyq_fn) return keyq_fn();
    return 0;
}

void w32z_begin_write(void) {
#if defined(__APPLE__)
    pthread_jit_write_protect_np(0);
#endif
}

void w32z_end_write(void *p, size_t n) {
#if defined(__APPLE__)
    sys_icache_invalidate(p, n);
    pthread_jit_write_protect_np(1);
#else
    (void)p; (void)n;
#endif
}

void *w32z_alloc_image(size_t n) {
    void *p = mmap(NULL, n,
                   PROT_READ | PROT_WRITE,
                   MAP_ANON | MAP_PRIVATE,
                   -1, 0);
    if (p == MAP_FAILED) {
        if (posix_memalign(&p, 4096, n) != 0) return NULL;
    }
    memset(p, 0, n);
    return p;
}

/* Implemented in forth.s */
int w32z_vm_boot(void *image, size_t size);
int w32z_vm_eval(const char *line, size_t n);
int w32z_vm_depth(void);

int kernel_init(void) {
    if (g_image) return 0;
    g_image = w32z_alloc_image(g_image_size);
    if (!g_image) return -1;
    return w32z_vm_boot(g_image, g_image_size);
}

int kernel_eval(const char *line, size_t n) {
    if (!g_image) {
        int r = kernel_init();
        if (r) return r;
    }
    if (!line) return 0;
    return w32z_vm_eval(line, n);
}

int kernel_data_depth(void) {
    return w32z_vm_depth();
}

#define TIB         0x320
#define TIB_SIZE    1024
#define V_TIN       0x108
#define V_SOURCEA   0x160
#define V_SOURCEL   0x164
#define MAX_INC     8

static FILE *inc_fp;
static FILE *inc_stack[MAX_INC];
static int inc_depth;

int w32z_host_refill(void) {
    uint8_t *img;
    uint8_t *tib;
    size_t n;

    if (!g_image || !inc_fp) return 0;
    img = (uint8_t *)g_image;
    tib = img + TIB;
    if (!fgets((char *)tib, TIB_SIZE, inc_fp)) {
        tib[0] = 0;
        *(uint32_t *)(img + V_SOURCEL) = 0;
        *(uint32_t *)(img + V_SOURCEA) = TIB;
        *(uint32_t *)(img + V_TIN) = 0;
        return 0;
    }
    n = strlen((char *)tib);
    while (n && (tib[n - 1] == '\n' || tib[n - 1] == '\r')) {
        tib[--n] = 0;
    }
    *(uint32_t *)(img + V_SOURCEL) = (uint32_t)n;
    *(uint32_t *)(img + V_SOURCEA) = TIB;
    *(uint32_t *)(img + V_TIN) = 0;
    return -1;
}

int w32z_host_included(const char *path) {
    FILE *fp;
    uint8_t *img;
    uint8_t tib_save[TIB_SIZE];
    uint32_t tin, sa, sl;

    if (!g_image || !path || !path[0]) return -1;
    fp = fopen(path, "r");
    if (!fp) return -1;
    if (inc_depth >= MAX_INC) {
        fclose(fp);
        return -1;
    }
    img = (uint8_t *)g_image;
    memcpy(tib_save, img + TIB, TIB_SIZE);
    tin = *(uint32_t *)(img + V_TIN);
    sa = *(uint32_t *)(img + V_SOURCEA);
    sl = *(uint32_t *)(img + V_SOURCEL);

    inc_stack[inc_depth++] = inc_fp;
    inc_fp = fp;
    while (w32z_host_refill()) {
        w32z_vm_interpret_tib();
    }
    fclose(fp);
    inc_fp = inc_stack[--inc_depth];

    memcpy(img + TIB, tib_save, TIB_SIZE);
    *(uint32_t *)(img + V_TIN) = tin;
    *(uint32_t *)(img + V_SOURCEA) = sa;
    *(uint32_t *)(img + V_SOURCEL) = sl;
    return 0;
}

int w32z_host_save2(uint32_t haddr, uint32_t hlen,
                    uint32_t daddr, uint32_t dlen, const char *path) {
    uint8_t *img;
    FILE *fp;

    if (!g_image || !path || !path[0]) return -1;
    img = (uint8_t *)g_image;
    if ((uint64_t)daddr + dlen > g_image_size) return -1;
    if ((uint64_t)haddr + hlen > g_image_size) return -1;
    fp = fopen(path, "wb");
    if (!fp) return -1;
    if (dlen && fwrite(img + daddr, 1, dlen, fp) != dlen) {
        fclose(fp);
        return -1;
    }
    if (hlen && fwrite(img + haddr, 1, hlen, fp) != hlen) {
        fclose(fp);
        return -1;
    }
    if (fclose(fp)) return -1;
    return 0;
}
