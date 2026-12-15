/*
 * Win32ForthZ — loader for a meta-compiled tkernel.img.
 * Public domain.
 *
 * Dual image: APP bytes then heads. Heads are mapped at origin+SSEPARATION.
 * Apple Silicon W^X: the same pages are mapped twice — RW for dictionary
 * and stacks (x25), RX for native CODE (x27). Target NEXT branches via x27.
 */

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
#define HOST_REFILL     0xB0
#define HOST_CLOSE      0xB8
#define V_TIN           0x108
#define V_SOURCEA       0x160
#define V_SOURCEL       0x164
#define V_SP0           0x184
#define V_RP0           0x188
#define TIB             0x320
#define TIB_SIZE        1024
#define MAX_INC         8
#define MAP_SIZE        (1024u * 1024u)

extern int w32z_img_enter(void *rw, void *rx, uint32_t entry_cfa);
extern uint64_t w32z_enter_dbg[5];

static uint8_t *g_rw;
static uint8_t *g_rx;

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
    fwrite(&b, 1, 1, stdout);
    fflush(stdout);
}

static int img_key(void) {
    int c = getchar();
    if (c == EOF)
        exit(0);
    return c;
}

static int img_keyq(void) {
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

int main(int argc, char **argv) {
    const char *path;
    FILE *fp;
    uint8_t *file;
    long flen;
    uint32_t magic, aactual, sactual, ssep, entry;
    uint8_t *rw;
    void *rx;
    int rc;

    setvbuf(stdout, NULL, _IONBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);
    setvbuf(stdin, NULL, _IONBF, 0);

    path = (argc > 1) ? argv[1] : "build/tkernel.img";
    fp = fopen(path, "rb");
    if (!fp) {
        fprintf(stderr, "w32z_img: cannot open %s: %s\n", path, strerror(errno));
        return 1;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return 1;
    }
    flen = ftell(fp);
    rewind(fp);
    if (flen < 32) {
        fprintf(stderr, "w32z_img: %s too small\n", path);
        fclose(fp);
        return 1;
    }
    file = malloc((size_t)flen);
    if (!file || fread(file, 1, (size_t)flen, fp) != (size_t)flen) {
        fprintf(stderr, "w32z_img: read failed\n");
        fclose(fp);
        free(file);
        return 1;
    }
    fclose(fp);

    magic   = *(uint32_t *)(file + 4);
    aactual = *(uint32_t *)(file + 12);
    sactual = *(uint32_t *)(file + 20);
    ssep    = *(uint32_t *)(file + 24);
    entry   = *(uint32_t *)(file + 28);
    if (magic != MAGICN) {
        fprintf(stderr, "w32z_img: bad MAGIC# %u\n", magic);
        free(file);
        return 1;
    }
    if (aactual == 0 || aactual > (uint32_t)flen) aactual = (uint32_t)flen;
    if (sactual && aactual + sactual > (uint32_t)flen) {
        fprintf(stderr, "w32z_img: truncated dual image\n");
        free(file);
        return 1;
    }
    if (ssep == 0) ssep = 65536;
    if (entry == 0) {
        fprintf(stderr, "w32z_img: ENTRY is 0\n");
        free(file);
        return 1;
    }
    if (ssep + sactual + 0x3000 > MAP_SIZE) {
        fprintf(stderr, "w32z_img: image does not fit MAP_SIZE\n");
        free(file);
        return 1;
    }

    rw = map_rw(MAP_SIZE);
    if (!rw) {
        fprintf(stderr, "w32z_img: mmap RW failed: %s\n", strerror(errno));
        free(file);
        return 1;
    }

    memset(rw, 0, MAP_SIZE);
    memcpy(rw, file, aactual);
    if (sactual) memcpy(rw + ssep, file + aactual, sactual);
    free(file);

    *(void **)(rw + HOST_EMIT) = (void *)(uintptr_t)img_emit;
    *(void **)(rw + HOST_KEY)  = (void *)(uintptr_t)img_key;
    *(void **)(rw + HOST_KEYQ) = (void *)(uintptr_t)img_keyq;
    *(void **)(rw + HOST_RETC) = (void *)(uintptr_t)w32z_img_retc;
    *(void **)(rw + HOST_INCLUDED) = (void *)(uintptr_t)img_open_inc;
    *(void **)(rw + HOST_REFILL)   = (void *)(uintptr_t)img_refill;
    *(void **)(rw + HOST_CLOSE)    = (void *)(uintptr_t)img_close_inc;
    *(uint32_t *)(rw + V_SP0)  = (uint32_t)(MAP_SIZE - 0x2000);
    *(uint32_t *)(rw + V_RP0)  = (uint32_t)(MAP_SIZE - 0x1000);

    rx = map_rx_alias(rw, MAP_SIZE);
    if (!rx) {
        munmap(rw, MAP_SIZE);
        return 1;
    }

    g_rw = rw;
    g_rx = rx;
    {
        struct sigaction sa;
        memset(&sa, 0, sizeof sa);
        sa.sa_sigaction = on_fault;
        sa.sa_flags = SA_SIGINFO;
        sigaction(SIGILL, &sa, NULL);
        sigaction(SIGBUS, &sa, NULL);
        sigaction(SIGSEGV, &sa, NULL);
    }
    fprintf(stderr, "w32z_img: rw=%p rx=%p entry=%u cfa=%u\n",
            (void *)rw, rx, entry, *(uint32_t *)(rw + entry));
    fprintf(stderr, "w32z_img: rw[code]=%08x rx[code]=%08x\n",
            *(uint32_t *)(rw + 0x1000), *(uint32_t *)((uint8_t *)rx + 0x1000));

    fprintf(stderr, "w32z_img: body %08x %08x %08x %08x\n",
            *(uint32_t *)(rw + entry + 4),
            *(uint32_t *)(rw + entry + 8),
            *(uint32_t *)(rw + entry + 12),
            *(uint32_t *)(rw + entry + 16));
    fprintf(stderr, "w32z_img: SP0=%u RP0=%u\n",
            *(uint32_t *)(rw + 0x184), *(uint32_t *)(rw + 0x188));

    rc = w32z_img_enter(rw, rx, entry);
    if (rx != rw) munmap(rx, MAP_SIZE);
    munmap(rw, MAP_SIZE);
    return rc;
}
