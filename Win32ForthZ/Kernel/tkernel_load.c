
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

#include <copyfile.h>
#include <dirent.h>
#include <errno.h>
#include <ftw.h>
#include <limits.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/ucontext.h>
#include <sys/wait.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include <spawn.h>
extern char **environ;

#if defined(__APPLE__)
#include <mach-o/dyld.h>
#endif

#if defined(__APPLE__)
#include <libkern/OSCacheControl.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#endif

#define MAGICN          26350037u
/* Image header. Same addresses as the Forth constants in tkernel.fth. */
#define HDR_ORIGIN           0   /* &ORIGIN */
#define HDR_MAGIC            4   /* &MAGIC */
#define HDR_APP_SIZE         8   /* &APP-SIZE */
#define HDR_APP_ACTUAL      12   /* &APP-ACTUAL */
#define HDR_SYS_SIZE        16   /* &SYS-SIZE */
#define HDR_SYS_ACTUAL      20   /* &SYS-ACTUAL */
#define HDR_SYS_SEPARATION  24   /* &SYS-SEPARATION */
#define HDR_ENTRY           28   /* &ENTRY */
#define HOST_EMIT       0x80
#define HOST_KEY        0x88
#define HOST_KEYQ       0x90
#define HOST_RETC       0x98
#define HOST_INCLUDED   0xA0
#define HOST_SAVE2      0xA8
#define HOST_REFILL     0xB0
#define HOST_CLOSE      0xB8
#define HOST_APPSAVE    0xE0
/* Gap before DP at 0x100. Forth GETXY / GETCOLROW read these. */
#define CON_X           0xE8
#define CON_Y           0xEC
#define CON_COLS        0xF0
#define CON_ROWS        0xF4
#define V_DODOES        0xC0   /* &DODOES-GO */
#define V_WARM          0xC8   /* &WARM-VEC */
#define V_EVAL          0xD0   /* &EVAL-VEC */
#define V_BYE           0xD8   /* &BYE-VEC */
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

static int con_x, con_y, con_cols = 80, con_rows = 24;
static int con_explicit;

static void console_publish(uint8_t *rw) {
    if (!rw) return;
    if (con_cols < 1) con_cols = 80;
    if (con_rows < 1) con_rows = 24;
    *(uint32_t *)(rw + CON_X) = (uint32_t)con_x;
    *(uint32_t *)(rw + CON_Y) = (uint32_t)con_y;
    *(uint32_t *)(rw + CON_COLS) = (uint32_t)con_cols;
    *(uint32_t *)(rw + CON_ROWS) = (uint32_t)con_rows;
}

static void console_sync_size(void) {
    struct winsize ws;
    if (con_explicit) return;
    if (!isatty(STDOUT_FILENO)) return;
    if (ioctl(STDOUT_FILENO, TIOCGWINSZ, &ws) != 0) return;
    if (ws.ws_col >= 20) con_cols = (int)ws.ws_col;
    if (ws.ws_row >= 1) con_rows = (int)ws.ws_row;
}

/* Term.c emit/wrap. LF is our CR (10 EMIT): column returns to 0. */
static void console_note(unsigned char c) {
    console_sync_size();
    if (c == '\n' || c == '\r') {
        con_x = 0;
        if (c == '\n') con_y++;
    } else if (c == 8) {
        if (con_x > 0) con_x--;
    } else if (c != 7) {
        con_x++;
        if (con_cols > 0 && con_x >= con_cols) {
            con_x = 0;
            con_y++;
        }
    }
    console_publish(g_rw);
}

void kernel_set_console_size(int cols, int rows) {
    if (cols > 0) con_cols = cols;
    if (rows > 0) con_rows = rows;
    con_explicit = 1;
    console_publish(g_rw);
}

static void img_emit(int c) {
    unsigned char b = (unsigned char)c;
    console_note(b);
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

/* Original Fkernel DEFEXT$ is "F". Try the name as given, then .f, then .F
 * when the last path component has no dot. Names that already end in
 * .fth, .F, or .f are opened once. */
static int path_has_ext(const char *path) {
    const char *base = path;
    const char *s;

    for (s = path; *s; s++) {
        if (*s == '/' || *s == '\\') base = s + 1;
    }
    for (s = base; *s; s++) {
        if (*s == '.') return 1;
    }
    return 0;
}

static FILE *fopen_forth(const char *path) {
    FILE *fp;
    char alt[PATH_MAX];
    size_t n;

    fp = fopen(path, "r");
    if (fp || path_has_ext(path)) return fp;
    n = strlen(path);
    if (n + 3 >= sizeof alt) return NULL;
    memcpy(alt, path, n);
    memcpy(alt + n, ".f", 3);
    fp = fopen(alt, "r");
    if (fp) return fp;
    alt[n + 1] = 'F';
    return fopen(alt, "r");
}

static int img_open_inc(const char *path) {
    FILE *fp;
    uint8_t *img;

    if (!g_rw || !path || !path[0]) return 0;
    fp = fopen_forth(path);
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
    *(void **)(rw + HOST_APPSAVE)  = (void *)(uintptr_t)w32z_host_appsave;
    console_publish(rw);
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

    magic   = *(uint32_t *)(file + HDR_MAGIC);
    aactual = *(uint32_t *)(file + HDR_APP_ACTUAL);
    sactual = *(uint32_t *)(file + HDR_SYS_ACTUAL);
    ssep    = *(uint32_t *)(file + HDR_SYS_SEPARATION);
    entry   = *(uint32_t *)(file + HDR_ENTRY);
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
        uint32_t sysize = *(uint32_t *)(file + HDR_SYS_SIZE);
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

/* APPSAVE copies the running .app, replaces its dictionary image, and
 * signs the result. Gatekeeper still blocks a downloaded copy on another
 * Mac until that copy is Developer ID signed and notarized. */
static const char appsave_ents[] =
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" "
    "\"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">\n"
    "<plist version=\"1.0\"><dict>\n"
    "<key>com.apple.security.app-sandbox</key><false/>\n"
    "<key>com.apple.security.cs.allow-jit</key><true/>\n"
    "<key>com.apple.security.cs.allow-unsigned-executable-memory</key><true/>\n"
    "</dict></plist>\n";

static void appsave_msg(const char *msg) {
    const char *p;

    fprintf(stderr, "APPSAVE: %s\n", msg);
    for (p = "APPSAVE: "; *p; p++) img_emit((unsigned char)*p);
    for (p = msg; *p; p++) img_emit((unsigned char)*p);
    img_emit('\n');
}

static int ends_with_app(const char *s) {
    size_t n = strlen(s);
    if (n < 4) return 0;
    s += n - 4;
    return s[0] == '.' &&
           (s[1] == 'a' || s[1] == 'A') &&
           (s[2] == 'p' || s[2] == 'P') &&
           (s[3] == 'p' || s[3] == 'P');
}

static int path_join(char *dst, size_t n, const char *a, const char *b) {
    int k = snprintf(dst, n, "%s/%s", a, b);
    if (k < 0 || (size_t)k >= n) return -1;
    return 0;
}

static int path_prefix(const char *prefix, const char *path) {
    size_t n = strlen(prefix);
    if (strncmp(prefix, path, n) != 0) return 0;
    return path[n] == '\0' || path[n] == '/';
}

static int rm_cb(const char *p, const struct stat *st, int flag, struct FTW *ftw) {
    (void)st;
    (void)flag;
    (void)ftw;
    return remove(p);
}

static int rm_rf(const char *path) {
    size_t n = strlen(path);
    int building = n > 14 && strcmp(path + n - 14, ".app.building") == 0;
    if (!ends_with_app(path) && !building) return -1;
    if (n < 6) return -1;
    return nftw(path, rm_cb, 32, FTW_DEPTH | FTW_PHYS);
}

static int mkdir_p(const char *path) {
    char buf[PATH_MAX];
    size_t n = strlen(path);
    char *p;

    if (n == 0 || n >= sizeof buf) return -1;
    memcpy(buf, path, n + 1);
    for (p = buf + 1; *p; p++) {
        if (*p != '/') continue;
        *p = '\0';
        if (mkdir(buf, 0755) != 0 && errno != EEXIST) return -1;
        *p = '/';
    }
    if (mkdir(buf, 0755) != 0 && errno != EEXIST) return -1;
    return 0;
}

static int resolve_dest(const char *in, char *out, size_t n) {
    char abs[PATH_MAX];
    char parent[PATH_MAX];
    char *slash;
    const char *base;

    if (!in || !in[0]) return -1;
    if (in[0] == '/') {
        if (snprintf(abs, sizeof abs, "%s", in) >= (int)sizeof abs) return -1;
    } else {
        char cwd[PATH_MAX];
        if (!getcwd(cwd, sizeof cwd)) return -1;
        if (path_join(abs, sizeof abs, cwd, in)) return -1;
    }
    if (!ends_with_app(abs)) {
        char with[PATH_MAX];
        if (strlen(abs) + 5 >= sizeof with) return -1;
        snprintf(with, sizeof with, "%s.app", abs);
        memcpy(abs, with, strlen(with) + 1);
    }
    slash = strrchr(abs, '/');
    if (!slash || slash == abs) return -1;
    *slash = '\0';
    if (mkdir_p(abs) != 0) return -1;
    if (!realpath(abs, parent)) return -1;
    base = slash + 1;
    if (path_join(out, n, parent, base)) return -1;
    if (!ends_with_app(out)) return -1;
    return 0;
}

static int copy_dir(const char *src, const char *dst) {
    DIR *d;
    struct dirent *de;
    int rc = 0;

    if (mkdir(dst, 0755) != 0 && errno != EEXIST) return -1;
    d = opendir(src);
    if (!d) return -1;
    while ((de = readdir(d))) {
        char from[PATH_MAX], to[PATH_MAX];
        struct stat st;

        if (de->d_name[0] == '.' &&
            (de->d_name[1] == '\0' ||
             (de->d_name[1] == '.' && de->d_name[2] == '\0')))
            continue;
        if (strcmp(de->d_name, "_CodeSignature") == 0) continue;
        if (strcmp(de->d_name, ".DS_Store") == 0) continue;
        if (path_join(from, sizeof from, src, de->d_name)) { rc = -1; break; }
        if (path_join(to, sizeof to, dst, de->d_name)) { rc = -1; break; }
        if (lstat(from, &st) != 0) { rc = -1; break; }
        if (S_ISDIR(st.st_mode)) {
            if (copy_dir(from, to) != 0) { rc = -1; break; }
        } else if (S_ISREG(st.st_mode) || S_ISLNK(st.st_mode)) {
            if (copyfile(from, to, NULL,
                         COPYFILE_DATA | COPYFILE_STAT | COPYFILE_NOFOLLOW_SRC) != 0) {
                rc = -1;
                break;
            }
        }
    }
    closedir(d);
    return rc;
}

static char *read_small(const char *path, size_t cap) {
    FILE *fp;
    char *buf;
    size_t n;

    fp = fopen(path, "rb");
    if (!fp) return NULL;
    buf = malloc(cap);
    if (!buf) { fclose(fp); return NULL; }
    n = fread(buf, 1, cap - 1, fp);
    fclose(fp);
    buf[n] = '\0';
    return buf;
}

static int plist_string(const char *xml, const char *key, char *out, size_t n) {
    char pat[128];
    const char *p;
    const char *e;
    size_t len;

    if (snprintf(pat, sizeof pat, "<key>%s</key>", key) >= (int)sizeof pat)
        return -1;
    p = strstr(xml, pat);
    if (!p) return -1;
    p = strstr(p, "<string>");
    if (!p) return -1;
    p += 8;
    e = strstr(p, "</string>");
    if (!e || e < p) return -1;
    len = (size_t)(e - p);
    if (len >= n) return -1;
    memcpy(out, p, len);
    out[len] = '\0';
    return 0;
}

static void xml_escape(const char *in, char *out, size_t n) {
    size_t j = 0;

    for (; *in && j + 6 < n; in++) {
        const char *rep = NULL;
        if (*in == '&') rep = "&amp;";
        else if (*in == '<') rep = "&lt;";
        else if (*in == '>') rep = "&gt;";
        else if (*in == '"') rep = "&quot;";
        if (rep) {
            size_t k = strlen(rep);
            memcpy(out + j, rep, k);
            j += k;
        } else {
            out[j++] = *in;
        }
    }
    out[j] = '\0';
}

static void app_stem(const char *path, char *out, size_t n) {
    const char *base = strrchr(path, '/');
    size_t len;

    base = base ? base + 1 : path;
    len = strlen(base);
    if (ends_with_app(base) && len >= 4) len -= 4;
    if (len >= n) len = n - 1;
    memcpy(out, base, len);
    out[len] = '\0';
    if (!out[0]) snprintf(out, n, "Win32ForthZ");
}

static int write_plist(const char *path, const char *exe, const char *ident,
                        const char *name, const char *shortv, const char *bundlev,
                        const char *minos, const char *icon_name,
                        const char *icon_file) {
    FILE *fp;
    int n;

    fp = fopen(path, "wb");
    if (!fp) return -1;
    n = fprintf(fp,
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" "
        "\"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">\n"
        "<plist version=\"1.0\">\n<dict>\n"
        "\t<key>CFBundleDevelopmentRegion</key>\n\t<string>en</string>\n"
        "\t<key>CFBundleExecutable</key>\n\t<string>%s</string>\n"
        "\t<key>CFBundleIdentifier</key>\n\t<string>%s</string>\n"
        "\t<key>CFBundleInfoDictionaryVersion</key>\n\t<string>6.0</string>\n"
        "\t<key>CFBundleName</key>\n\t<string>%s</string>\n"
        "\t<key>CFBundleDisplayName</key>\n\t<string>%s</string>\n"
        "\t<key>CFBundlePackageType</key>\n\t<string>APPL</string>\n"
        "\t<key>CFBundleShortVersionString</key>\n\t<string>%s</string>\n"
        "\t<key>CFBundleVersion</key>\n\t<string>%s</string>\n"
        "\t<key>LSMinimumSystemVersion</key>\n\t<string>%s</string>\n"
        "\t<key>NSHighResolutionCapable</key>\n\t<true/>\n"
        "\t<key>NSPrincipalClass</key>\n\t<string>NSApplication</string>\n",
        exe, ident, name, name, shortv, bundlev, minos);
    if (n < 0) { fclose(fp); return -1; }
    if (icon_name && icon_name[0]) {
        if (fprintf(fp, "\t<key>CFBundleIconName</key>\n\t<string>%s</string>\n",
                    icon_name) < 0) {
            fclose(fp);
            return -1;
        }
    }
    if (icon_file && icon_file[0]) {
        if (fprintf(fp, "\t<key>CFBundleIconFile</key>\n\t<string>%s</string>\n",
                    icon_file) < 0) {
            fclose(fp);
            return -1;
        }
    }
    if (fprintf(fp, "</dict>\n</plist>\n") < 0) { fclose(fp); return -1; }
    if (fclose(fp) != 0) return -1;
    return 0;
}

static int write_dictionary(const char *path) {
    uint32_t aactual, sactual, ssep;
    FILE *fp;

    aactual = *(uint32_t *)(g_rw + HDR_APP_ACTUAL);
    sactual = *(uint32_t *)(g_rw + HDR_SYS_ACTUAL);
    ssep = *(uint32_t *)(g_rw + HDR_SYS_SEPARATION);
    if (aactual < 32 || (uint64_t)aactual > MAP_SIZE) return -1;
    if ((uint64_t)ssep + sactual > MAP_SIZE) return -1;
    fp = fopen(path, "wb");
    if (!fp) return -1;
    if (fwrite(g_rw, 1, aactual, fp) != aactual) { fclose(fp); return -1; }
    if (sactual && fwrite(g_rw + ssep, 1, sactual, fp) != sactual) {
        fclose(fp);
        return -1;
    }
    if (fclose(fp) != 0) return -1;
    return 0;
}

static int find_template(char *out, size_t n) {
    char exe[PATH_MAX];
    uint32_t sz = (uint32_t)sizeof exe;
    const char *env;

    if (_NSGetExecutablePath(exe, &sz) == 0) {
        char real[PATH_MAX];
        char *mark;
        if (realpath(exe, real)) {
            mark = strstr(real, ".app/Contents/MacOS/");
            if (mark) {
                mark[4] = '\0';
                if (strlen(real) < n) {
                    memcpy(out, real, strlen(real) + 1);
                    return 0;
                }
            }
        }
    }
    env = getenv("W32Z_APP");
    if (env && env[0]) {
        char real[PATH_MAX];
        if (realpath(env, real) && ends_with_app(real) && strlen(real) < n) {
            memcpy(out, real, strlen(real) + 1);
            return 0;
        }
    }
    return -1;
}

static int wait_child(pid_t pid, int seconds) {
    int status = 0;
    int ticks = seconds * 10;
    int i;

    for (i = 0; i < ticks; i++) {
        pid_t r = waitpid(pid, &status, WNOHANG);
        if (r == pid)
            return (WIFEXITED(status) && WEXITSTATUS(status) == 0) ? 0 : -1;
        if (r < 0) return -1;
        usleep(100000);
    }
    kill(pid, SIGKILL);
    waitpid(pid, &status, 0);
    return -1;
}

static int run_argv(char *const argv[], int seconds) {
    pid_t pid;
    int rc = posix_spawn(&pid, "/usr/bin/codesign", NULL, NULL, argv, environ);
    if (rc != 0) return -1;
    return wait_child(pid, seconds);
}

static int template_signer(const char *app, char *out, size_t n) {
    int fds[2];
    pid_t pid;
    char arg0[] = "codesign";
    char arg1[] = "-d";
    char arg2[] = "--verbose=2";
    char *argv[5];
    posix_spawn_file_actions_t fa;
    char buf[4096];
    size_t got = 0;
    const char *p;
    const char *e;
    size_t len;

    argv[0] = arg0;
    argv[1] = arg1;
    argv[2] = arg2;
    argv[3] = (char *)app;
    argv[4] = NULL;
    if (pipe(fds) != 0) return -1;
    if (posix_spawn_file_actions_init(&fa) != 0) {
        close(fds[0]);
        close(fds[1]);
        return -1;
    }
    posix_spawn_file_actions_adddup2(&fa, fds[1], STDERR_FILENO);
    posix_spawn_file_actions_addclose(&fa, fds[0]);
    if (posix_spawn(&pid, "/usr/bin/codesign", &fa, NULL, argv, environ) != 0) {
        posix_spawn_file_actions_destroy(&fa);
        close(fds[0]);
        close(fds[1]);
        return -1;
    }
    posix_spawn_file_actions_destroy(&fa);
    close(fds[1]);
    while (got + 1 < sizeof buf) {
        ssize_t r = read(fds[0], buf + got, sizeof buf - 1 - got);
        if (r < 0) { close(fds[0]); wait_child(pid, 10); return -1; }
        if (r == 0) break;
        got += (size_t)r;
    }
    buf[got] = '\0';
    close(fds[0]);
    if (wait_child(pid, 10) != 0 && !strstr(buf, "Authority=")) return -1;
    p = strstr(buf, "Authority=");
    if (!p) return -1;
    p += 10;
    e = strchr(p, '\n');
    if (!e) e = p + strlen(p);
    len = (size_t)(e - p);
    while (len && (p[len - 1] == '\r' || p[len - 1] == ' ')) len--;
    if (len == 0 || len >= n) return -1;
    memcpy(out, p, len);
    out[len] = '\0';
    return 0;
}

static int sign_bundle(const char *app, const char *identity, const char *ent) {
    char arg0[] = "codesign";
    char arg1[] = "--force";
    char arg2[] = "--sign";
    char arg3[] = "--options";
    char arg4[] = "runtime";
    char arg5[] = "--timestamp=none";
    char arg6[] = "--generate-entitlement-der";
    char arg7[] = "--entitlements";
    char *argv[12];

    argv[0] = arg0;
    argv[1] = arg1;
    argv[2] = arg2;
    argv[3] = (char *)identity;
    argv[4] = arg3;
    argv[5] = arg4;
    argv[6] = arg5;
    argv[7] = arg6;
    argv[8] = arg7;
    argv[9] = (char *)ent;
    argv[10] = (char *)app;
    argv[11] = NULL;
    return run_argv(argv, 60);
}

int w32z_host_appsave(const char *path) {
    char dest[PATH_MAX];
    char tmp[PATH_MAX];
    char templ[PATH_MAX];
    char entpath[] = "/tmp/w32z-ent.XXXXXX";
    char exe_name[256];
    char ident[256];
    char shortv[64];
    char bundlev[64];
    char minos[64];
    char icon_name[256];
    char icon_file[256];
    char stem[256];
    char stem_xml[512];
    char exe_xml[512];
    char ident_xml[512];
    char signer[256];
    char plist_path[PATH_MAX];
    char img_path[PATH_MAX];
    char exe_path[PATH_MAX];
    char contents_src[PATH_MAX];
    char contents_dst[PATH_MAX];
    char profile[PATH_MAX];
    char *xml = NULL;
    int entfd = -1;
    int rc = -1;
    const char *used = "-";
    struct stat st;

    if (!g_rw || !path || !path[0]) {
        appsave_msg("needs a name");
        return -1;
    }
    if (resolve_dest(path, dest, sizeof dest) != 0) {
        appsave_msg("cannot use that filename");
        return -1;
    }
    if (strlen(dest) + 10 >= sizeof tmp) {
        appsave_msg("filename is too long");
        return -1;
    }
    snprintf(tmp, sizeof tmp, "%s.building", dest);
    if (find_template(templ, sizeof templ) != 0) {
        appsave_msg("not running inside an application");
        return -1;
    }
    if (strcmp(templ, dest) == 0 || path_prefix(templ, dest) ||
        path_prefix(dest, templ) || strcmp(templ, tmp) == 0 ||
        path_prefix(templ, tmp) || path_prefix(tmp, templ)) {
        appsave_msg("cannot replace the running application");
        return -1;
    }
    if (lstat(dest, &st) == 0 && !S_ISDIR(st.st_mode)) {
        appsave_msg("destination is not an application");
        return -1;
    }

    exe_name[0] = ident[0] = shortv[0] = bundlev[0] = minos[0] = '\0';
    icon_name[0] = icon_file[0] = '\0';
    if (path_join(plist_path, sizeof plist_path, templ, "Contents/Info.plist") == 0) {
        xml = read_small(plist_path, 65536);
        if (xml) {
            plist_string(xml, "CFBundleExecutable", exe_name, sizeof exe_name);
            plist_string(xml, "CFBundleIdentifier", ident, sizeof ident);
            plist_string(xml, "CFBundleShortVersionString", shortv, sizeof shortv);
            plist_string(xml, "CFBundleVersion", bundlev, sizeof bundlev);
            plist_string(xml, "LSMinimumSystemVersion", minos, sizeof minos);
            plist_string(xml, "CFBundleIconName", icon_name, sizeof icon_name);
            plist_string(xml, "CFBundleIconFile", icon_file, sizeof icon_file);
            free(xml);
            xml = NULL;
        }
    }
    if (!exe_name[0]) snprintf(exe_name, sizeof exe_name, "Win32ForthZ");
    if (!ident[0]) snprintf(ident, sizeof ident, "com.win32forth.Win32ForthZ");
    if (!shortv[0]) snprintf(shortv, sizeof shortv, "0.6.0");
    if (!bundlev[0]) snprintf(bundlev, sizeof bundlev, "4");
    if (!minos[0]) snprintf(minos, sizeof minos, "14.0");
    app_stem(dest, stem, sizeof stem);
    xml_escape(stem, stem_xml, sizeof stem_xml);
    xml_escape(exe_name, exe_xml, sizeof exe_xml);
    xml_escape(ident, ident_xml, sizeof ident_xml);

    if (lstat(tmp, &st) == 0 && rm_rf(tmp) != 0) {
        appsave_msg("cannot replace a previous build");
        return -1;
    }
    if (mkdir(tmp, 0755) != 0) {
        appsave_msg("cannot create the application");
        return -1;
    }
    if (path_join(contents_src, sizeof contents_src, templ, "Contents") ||
        path_join(contents_dst, sizeof contents_dst, tmp, "Contents") ||
        copy_dir(contents_src, contents_dst) != 0) {
        appsave_msg("cannot copy the application");
        rm_rf(tmp);
        return -1;
    }
    if (path_join(plist_path, sizeof plist_path, tmp, "Contents/Info.plist") ||
        write_plist(plist_path, exe_xml, ident_xml, stem_xml, shortv, bundlev,
                    minos, icon_name, icon_file) != 0) {
        appsave_msg("cannot write Info.plist");
        rm_rf(tmp);
        return -1;
    }
    if (path_join(img_path, sizeof img_path, tmp, "Contents/Resources") ||
        mkdir_p(img_path) != 0 ||
        path_join(img_path, sizeof img_path, tmp, "Contents/Resources/tkernel.img") ||
        write_dictionary(img_path) != 0) {
        appsave_msg("cannot write the dictionary");
        rm_rf(tmp);
        return -1;
    }
    {
        char macos[PATH_MAX];
        if (strchr(exe_name, '/') ||
            path_join(macos, sizeof macos, tmp, "Contents/MacOS") ||
            path_join(exe_path, sizeof exe_path, macos, exe_name) ||
            lstat(exe_path, &st) != 0 || !S_ISREG(st.st_mode)) {
            appsave_msg("cannot find the executable");
            rm_rf(tmp);
            return -1;
        }
    }
    chmod(exe_path, 0755);

    entfd = mkstemp(entpath);
    if (entfd < 0 ||
        write(entfd, appsave_ents, strlen(appsave_ents)) != (ssize_t)strlen(appsave_ents)) {
        appsave_msg("cannot write entitlements");
        if (entfd >= 0) {
            close(entfd);
            unlink(entpath);
        }
        rm_rf(tmp);
        return -1;
    }
    close(entfd);

    signer[0] = '\0';
    template_signer(templ, signer, sizeof signer);
    if (signer[0] && sign_bundle(tmp, signer, entpath) == 0) {
        used = signer;
    } else {
        if (path_join(profile, sizeof profile, tmp,
                      "Contents/embedded.provisionprofile") == 0)
            unlink(profile);
        if (sign_bundle(tmp, "-", entpath) != 0) {
            unlink(entpath);
            appsave_msg("cannot sign the application");
            rm_rf(tmp);
            return -1;
        }
        used = "ad-hoc";
        appsave_msg("signed ad-hoc");
    }
    unlink(entpath);

    if (lstat(dest, &st) == 0 && rm_rf(dest) != 0) {
        appsave_msg("cannot replace the existing application");
        rm_rf(tmp);
        return -1;
    }
    if (rename(tmp, dest) != 0) {
        appsave_msg("cannot finish the application");
        rm_rf(tmp);
        return -1;
    }
    fprintf(stderr, "APPSAVE: wrote %s (%s)\n", dest, used);
    rc = 0;
    return rc;
}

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
