
/*
 * Win32ForthZ — loader for a meta-compiled tkernel.img.
 * Public domain.
 *
 * Dual image: APP bytes then heads. Heads are mapped at origin+SSEPARATION.
 * Apple Silicon W^X: the same pages are mapped twice — RW for dictionary
 * and stacks (x25), RX for native CODE (x27). Target NEXT branches via x27.
 *
 * W32Z_IMG_MAIN: CLI `w32z_img` enters COLD/QUIT.
 * Otherwise: kernel_init_path / kernel_eval for the Swift console
 * (one-line (EVAL-LINE), not QUERY).
 */

#include "kernel_api.h"

#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/ucontext.h>
#include <unistd.h>

#if defined(__APPLE__)
#include <libkern/OSCacheControl.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#endif

#define MAGICN          26350037u
#define HOST_EMIT       0x80
#define HOST_KEY        0x88
#define HOST_KEYQ       0x90
#define HOST_RETC       0x98
#define HOST_INCLUDED   0xA0
#define HOST_SAVE2      0xA8
#define HOST_REFILL     0xB0
#define HOST_CLOSE      0xB8
#define V_WARM          0xC8
#define V_EVAL          0xD0
#define V_BYE           0xD8
#define V_TIN           0x108
#define V_SOURCEA       0x160
#define V_SOURCEL       0x164
#define V_SP0           0x184
#define V_RP0           0x188
#define TIB             0x320
#define TIB_SIZE        1024
#define SCRATCH         0x800
#define MAX_INC         8
/* App + heads + heap buffers must sit below the stacks. Original Meta.f
 * uses a 768KB separation and a 400KB system area. */
#define MAP_SIZE        (4u * 1024u * 1024u)

extern int w32z_img_enter(void *rw, void *rx, uint32_t entry_cfa);
extern uint64_t w32z_enter_dbg[5];
extern uint64_t w32z_saved_dsp;
extern uint64_t w32z_saved_rsp;
extern uint64_t w32z_saved_tos;

static uint8_t *g_rw;
static uint8_t *g_rx;

static void (*emit_fn)(int c);
static int (*key_fn)(void);
static int (*keyq_fn)(void);

/* Swift emit trampolines must not run on the Forth thread (BLR from
 * CODE EMIT). Buffer here; kernel_eval drains after w32z_img_enter. */
#define EMIT_BUF 262144
static unsigned char emit_buf[EMIT_BUF];
static unsigned emit_len;

static void drain_emit(void) {
    unsigned i;
    if (!emit_fn || emit_len == 0) return;
    for (i = 0; i < emit_len; i++)
        emit_fn((int)emit_buf[i]);
    emit_len = 0;
}

static void on_fault(int sig, siginfo_t *si, void *u) {
    ucontext_t *uc = (ucontext_t *)u;
    uint64_t pc = 0;
#if defined(__arm64__) || defined(__aarch64__)
    pc = uc->uc_mcontext->__ss.__pc;
#endif
    fprintf(stderr, "w32z_img: signal %d pc=%llx addr=%p\n",
            sig, (unsigned long long)pc, si->si_addr);
    fprintf(stderr, "  dbg x25=%llx x27=%llx entry=%llx cfa=%llx br=%llx\n",
            (unsigned long long)w32z_enter_dbg[0],
            (unsigned long long)w32z_enter_dbg[1],
            (unsigned long long)w32z_enter_dbg[2],
            (unsigned long long)w32z_enter_dbg[3],
            (unsigned long long)w32z_enter_dbg[4]);
    if (g_rw) {
        fprintf(stderr, "  nxt x1=%llx x19=%llx x21=%llx\n",
                (unsigned long long)*(uint64_t *)(g_rw + 0x40),
                (unsigned long long)*(uint64_t *)(g_rw + 0x48),
                (unsigned long long)*(uint64_t *)(g_rw + 0x50));
    }
    if (g_rx && pc >= (uint64_t)g_rx && pc < (uint64_t)g_rx + MAP_SIZE) {
        fprintf(stderr, "  rx off=%llu insn=%08x\n",
                (unsigned long long)(pc - (uint64_t)g_rx),
                *(uint32_t *)(uintptr_t)pc);
    } else if (g_rw && pc >= (uint64_t)g_rw && pc < (uint64_t)g_rw + MAP_SIZE) {
        fprintf(stderr, "  rw off=%llu insn=%08x\n",
                (unsigned long long)(pc - (uint64_t)g_rw),
                *(uint32_t *)(uintptr_t)pc);
    }
    _exit(128 + sig);
}
extern void w32z_img_retc(void);

static void img_emit(int c) {
    unsigned char b = (unsigned char)c;
    if (emit_fn) {
        if (emit_len < EMIT_BUF)
            emit_buf[emit_len++] = b;
        return;
    }
    fwrite(&b, 1, 1, stdout);
    fflush(stdout);
}

static int img_key(void) {
    if (key_fn) return key_fn();
    {
        int c = getchar();
        if (c == EOF)
            exit(0);
        return c;
    }
}

static int img_keyq(void) {
    if (keyq_fn) return keyq_fn();
    return 0;
}

static FILE *inc_fp;
static FILE *inc_stack[MAX_INC];
static uint8_t tib_stack[MAX_INC][TIB_SIZE];
static uint32_t tin_stack[MAX_INC];
static uint32_t sa_stack[MAX_INC];
static uint32_t sl_stack[MAX_INC];
static int inc_depth;

static int img_open_inc(const char *path) {
    FILE *fp;
    uint8_t *img;

    if (!g_rw || !path || !path[0]) return 0;
    fp = fopen(path, "r");
    if (!fp) return 0;
    if (inc_depth >= MAX_INC) {
        fclose(fp);
        return 0;
    }
    img = g_rw;
    memcpy(tib_stack[inc_depth], img + TIB, TIB_SIZE);
    tin_stack[inc_depth] = *(uint32_t *)(img + V_TIN);
    sa_stack[inc_depth] = *(uint32_t *)(img + V_SOURCEA);
    sl_stack[inc_depth] = *(uint32_t *)(img + V_SOURCEL);
    inc_stack[inc_depth] = inc_fp;
    inc_depth++;
    inc_fp = fp;
    return -1;
}

static int img_refill(void) {
    uint8_t *img;
    uint8_t *tib;
    size_t n;

    if (!g_rw || !inc_fp) return 0;
    img = g_rw;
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

static void img_close_inc(void) {
    uint8_t *img;

    if (inc_depth <= 0) {
        if (inc_fp) {
            fclose(inc_fp);
            inc_fp = NULL;
        }
        return;
    }
    if (inc_fp) fclose(inc_fp);
    inc_depth--;
    inc_fp = inc_stack[inc_depth];
    if (!g_rw) return;
    img = g_rw;
    memcpy(img + TIB, tib_stack[inc_depth], TIB_SIZE);
    *(uint32_t *)(img + V_TIN) = tin_stack[inc_depth];
    *(uint32_t *)(img + V_SOURCEA) = sa_stack[inc_depth];
    *(uint32_t *)(img + V_SOURCEL) = sl_stack[inc_depth];
}

static void *map_rw(size_t n) {
    void *p = mmap(NULL, n, PROT_READ | PROT_WRITE,
                   MAP_ANON | MAP_PRIVATE, -1, 0);
    if (p == MAP_FAILED) return NULL;
    return p;
}

static void *map_rx_alias(void *rw, size_t n) {
#if defined(__APPLE__)
    mach_vm_address_t rx = 0;
    vm_prot_t cur = 0, maxp = 0;
    kern_return_t kr;

    kr = mach_vm_remap(mach_task_self(),
                       &rx,
                       n,
                       0,
                       VM_FLAGS_ANYWHERE,
                       mach_task_self(),
                       (mach_vm_address_t)(uintptr_t)rw,
                       FALSE,
                       &cur,
                       &maxp,
                       VM_INHERIT_NONE);
    if (kr != KERN_SUCCESS) {
        fprintf(stderr, "w32z_img: mach_vm_remap failed: %s\n",
                mach_error_string(kr));
        return NULL;
    }
    if (mprotect((void *)(uintptr_t)rx, n, PROT_READ | PROT_EXEC) != 0) {
        fprintf(stderr, "w32z_img: mprotect RX failed: %s\n", strerror(errno));
        munmap((void *)(uintptr_t)rx, n);
        return NULL;
    }
    sys_icache_invalidate((void *)(uintptr_t)rx, n);
    return (void *)(uintptr_t)rx;
#else
    if (mprotect(rw, n, PROT_READ | PROT_WRITE | PROT_EXEC) != 0) {
        fprintf(stderr, "w32z_img: mprotect RWX failed: %s\n", strerror(errno));
        return NULL;
    }
    (void)rw;
    return rw;
#endif
}

static void plant_hosts(uint8_t *rw) {
    *(void **)(rw + HOST_EMIT) = (void *)(uintptr_t)img_emit;
    *(void **)(rw + HOST_KEY)  = (void *)(uintptr_t)img_key;
    *(void **)(rw + HOST_KEYQ) = (void *)(uintptr_t)img_keyq;
    *(void **)(rw + HOST_RETC) = (void *)(uintptr_t)w32z_img_retc;
    *(void **)(rw + HOST_INCLUDED) = (void *)(uintptr_t)img_open_inc;
    *(void **)(rw + HOST_REFILL)   = (void *)(uintptr_t)img_refill;
    *(void **)(rw + HOST_CLOSE)    = (void *)(uintptr_t)img_close_inc;
    *(void **)(rw + HOST_SAVE2)    = (void *)(uintptr_t)w32z_host_save2;
    *(uint32_t *)(rw + V_SP0)  = (uint32_t)(MAP_SIZE - 0x2000);
    *(uint32_t *)(rw + V_RP0)  = (uint32_t)(MAP_SIZE - 0x1000);
}

static void install_faults(void) {
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_sigaction = on_fault;
    sa.sa_flags = SA_SIGINFO;
    sigaction(SIGILL, &sa, NULL);
    sigaction(SIGBUS, &sa, NULL);
    sigaction(SIGSEGV, &sa, NULL);
}

static int boot_bytes(uint8_t *file, long flen, int verbose) {
    uint32_t magic, aactual, sactual, ssep, entry;
    uint8_t *rw;
    void *rx;

    magic   = *(uint32_t *)(file + 4);
    aactual = *(uint32_t *)(file + 12);
    sactual = *(uint32_t *)(file + 20);
    ssep    = *(uint32_t *)(file + 24);
    entry   = *(uint32_t *)(file + 28);
    if (magic != MAGICN) {
        fprintf(stderr, "w32z_img: bad MAGIC# %u\n", magic);
        return -1;
    }
    if (aactual == 0 || aactual > (uint32_t)flen) aactual = (uint32_t)flen;
    if (sactual && aactual + sactual > (uint32_t)flen) {
        fprintf(stderr, "w32z_img: truncated dual image\n");
        return -1;
    }
    if (ssep == 0) ssep = 65536;
    if (entry == 0) {
        fprintf(stderr, "w32z_img: ENTRY is 0\n");
        return -1;
    }
    {
        /* Boot cells are the first bytes of the app image. Heap starts
         * at ssep+sysize; two 64KB meta buffers and the stacks need room above it. */
        uint32_t sysize = *(uint32_t *)(file + 16);
        if (sysize < sactual) sysize = sactual;
        if ((uint64_t)ssep + sysize + 128u * 1024u + 0x3000 > MAP_SIZE) {
            fprintf(stderr, "w32z_img: image does not fit MAP_SIZE\n");
            return -1;
        }
    }

    rw = map_rw(MAP_SIZE);
    if (!rw) {
        fprintf(stderr, "w32z_img: mmap RW failed: %s\n", strerror(errno));
        return -1;
    }

    memset(rw, 0, MAP_SIZE);
    memcpy(rw, file, aactual);
    if (sactual) memcpy(rw + ssep, file + aactual, sactual);

    plant_hosts(rw);

    rx = map_rx_alias(rw, MAP_SIZE);
    if (!rx) {
        munmap(rw, MAP_SIZE);
        return -1;
    }

    g_rw = rw;
    g_rx = rx;
    install_faults();

    if (verbose) {
        fprintf(stderr, "w32z_img: rw=%p rx=%p entry=%u cfa=%u\n",
                (void *)rw, rx, entry, *(uint32_t *)(rw + entry));
        fprintf(stderr, "w32z_img: rw[code]=%08x rx[code]=%08x\n",
                *(uint32_t *)(rw + 0x1000), *(uint32_t *)((uint8_t *)rx + 0x1000));
        fprintf(stderr, "w32z_img: body %08x %08x %08x %08x\n",
                *(uint32_t *)(rw + entry + 4),
                *(uint32_t *)(rw + entry + 8),
                *(uint32_t *)(rw + entry + 12),
                *(uint32_t *)(rw + entry + 16));
        fprintf(stderr, "w32z_img: SP0=%u RP0=%u eval=%u\n",
                *(uint32_t *)(rw + V_SP0), *(uint32_t *)(rw + V_RP0),
                *(uint32_t *)(rw + V_EVAL));
    }
    (void)V_WARM;
    return 0;
}

static int boot_path(const char *path, int verbose) {
    FILE *fp;
    uint8_t *file;
    long flen;
    int rc;

    fp = fopen(path, "rb");
    if (!fp) {
        fprintf(stderr, "w32z_img: cannot open %s: %s\n", path, strerror(errno));
        return -1;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return -1;
    }
    flen = ftell(fp);
    rewind(fp);
    if (flen < 32) {
        fprintf(stderr, "w32z_img: %s too small\n", path);
        fclose(fp);
        return -1;
    }
    file = malloc((size_t)flen);
    if (!file || fread(file, 1, (size_t)flen, fp) != (size_t)flen) {
        fprintf(stderr, "w32z_img: read failed\n");
        fclose(fp);
        free(file);
        return -1;
    }
    fclose(fp);
    rc = boot_bytes(file, flen, verbose);
    free(file);
    return rc;
}

void kernel_set_emit(void (*fn)(int c)) {
    emit_fn = fn;
}

void kernel_set_key(int (*fn)(void)) {
    key_fn = fn;
}

void kernel_set_key_q(int (*fn)(void)) {
    keyq_fn = fn;
}

void *kernel_image(void) { return g_rw; }
size_t kernel_image_size(void) { return MAP_SIZE; }

int kernel_init_path(const char *path) {
    int rc;

    if (g_rw) return 0;
    if (!path || !path[0]) return -1;
    rc = boot_path(path, 0);
    if (rc) return rc;
    /* Prime DSP/RSP/TOS so DEPTH and the first eval share stacks. */
    return kernel_eval("", 0);
}

int kernel_init(void) {
    const char *p;

    if (g_rw) return 0;
    p = getenv("W32Z_IMAGE");
    if (p && p[0]) return kernel_init_path(p);
    return kernel_init_path("build/tkernel.img");
}

int kernel_eval(const char *line, size_t n) {
    uint8_t *img;
    uint32_t eval_xt, bye_xt;

    if (!g_rw) {
        int r = kernel_init();
        if (r) return r;
    }
    if (!line) return 0;
    img = g_rw;
    if (n >= TIB_SIZE - 1) n = TIB_SIZE - 1;
    memcpy(img + TIB, line, n);
    img[TIB + n] = 0;
    *(uint32_t *)(img + V_SOURCEL) = (uint32_t)n;
    *(uint32_t *)(img + V_SOURCEA) = TIB;
    *(uint32_t *)(img + V_TIN) = 0;

    eval_xt = *(uint32_t *)(img + V_EVAL);
    bye_xt  = *(uint32_t *)(img + V_BYE);
    if (eval_xt == 0 || bye_xt == 0) {
        fprintf(stderr, "w32z_img: image has no (EVAL-LINE)/BYE cells\n");
        return -1;
    }
    *(uint32_t *)(img + SCRATCH) = bye_xt;
    emit_len = 0;
    {
        int r = w32z_img_enter(g_rw, g_rx, eval_xt);
        drain_emit();
        return r;
    }
}

int kernel_data_depth(void) {
    uint32_t sp0;
    uint32_t dsp_off;
    int32_t cells;

    if (!g_rw || w32z_saved_dsp == 0) return 0;
    sp0 = *(uint32_t *)(g_rw + V_SP0);
    dsp_off = (uint32_t)((uintptr_t)w32z_saved_dsp - (uintptr_t)g_rw);
    /* Same as Forth DEPTH: (SP0-DSP)/4. DSP at SP0 is empty (0).
     * Signed so a DSP past SP0 is negative, not 0xFFFFFFFE. */
    cells = ((int32_t)sp0 - (int32_t)dsp_off) / 4;
    return (int)cells;
}

int w32z_vm_interpret_tib(void) {
    return kernel_eval((const char *)(g_rw + TIB),
                       (size_t)*(uint32_t *)(g_rw + V_SOURCEL));
}

int w32z_host_refill(void) { return img_refill(); }
int w32z_host_included(const char *path) { return img_open_inc(path); }
int w32z_host_save2(uint32_t haddr, uint32_t hlen,
                    uint32_t daddr, uint32_t dlen, const char *path) {
    FILE *fp;

    if (!g_rw || !path || !path[0]) return -1;
    if ((uint64_t)daddr + dlen > MAP_SIZE) return -1;
    if ((uint64_t)haddr + hlen > MAP_SIZE) return -1;
    fp = fopen(path, "wb");
    if (!fp) return -1;
    if (dlen && fwrite(g_rw + daddr, 1, dlen, fp) != dlen) {
        fclose(fp);
        return -1;
    }
    if (hlen && fwrite(g_rw + haddr, 1, hlen, fp) != hlen) {
        fclose(fp);
        return -1;
    }
    if (fclose(fp) != 0) return -1;
    return 0;
}

#ifdef W32Z_IMG_MAIN
int main(int argc, char **argv) {
    const char *path;
    int rc;

    setvbuf(stdout, NULL, _IONBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);
    setvbuf(stdin, NULL, _IONBF, 0);

    path = (argc > 1) ? argv[1] : "build/tkernel.img";
    if (boot_path(path, 1) != 0)
        return 1;

    rc = w32z_img_enter(g_rw, g_rx, 0);
    if (g_rx && g_rx != g_rw) munmap(g_rx, MAP_SIZE);
    munmap(g_rw, MAP_SIZE);
    g_rw = NULL;
    g_rx = NULL;
    return rc;
}
#endif
