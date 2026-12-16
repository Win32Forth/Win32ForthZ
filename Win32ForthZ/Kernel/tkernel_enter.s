// Win32ForthZ — enter a meta-compiled tkernel image.
// Public domain.
//
// x25 = RW origin (CFA cells, stacks, TIB, HOST_* vectors).
// x27 = RX origin (same offsets; native CODE). Apple Silicon W^X.
// CFA cells hold origin-relative native code addresses.
// HOST_RETC at origin+0x98 returns here.
//
// x0 = rw, x1 = rx, x2 = CFA (0 = origin+28 ENTRY / COLD).
// First enter loads SP0/RP0. Later enters restore DSP/RSP/TOS so
// one-line (EVAL-LINE) keeps the data stack. IP is origin+SCRATCH
// (BYE xt) so a colon word UNNESTs back to C.

        .text
        .align  4
        .globl  _w32z_img_enter
        .globl  _w32z_img_retc

        .equ    V_SP0,  0x184
        .equ    V_RP0,  0x188
        .equ    SCRATCH, 0x800

        .data
        .align  3
saved_fp:       .quad   0
        .globl  _w32z_enter_dbg
_w32z_enter_dbg:
        .quad   0, 0, 0, 0, 0
        .globl  _w32z_saved_dsp
_w32z_saved_dsp:
        .quad   0
        .globl  _w32z_saved_rsp
_w32z_saved_rsp:
        .quad   0
        .globl  _w32z_saved_tos
_w32z_saved_tos:
        .quad   0

        .text
        .align  4
_w32z_img_enter:
        stp     x29, x30, [sp, #-96]!
        stp     x19, x20, [sp, #16]
        stp     x21, x22, [sp, #32]
        stp     x23, x24, [sp, #48]
        stp     x25, x26, [sp, #64]
        stp     x27, x28, [sp, #80]
        mov     x29, sp
        adrp    x3, saved_fp@PAGE
        str     x29, [x3, saved_fp@PAGEOFF]

        mov     x25, x0
        mov     x27, x1
        mov     w4, w2
        cbnz    w4, got_cfa
        ldr     w4, [x25, #28]
got_cfa:
        adrp    x3, _w32z_saved_dsp@PAGE
        ldr     x5, [x3, _w32z_saved_dsp@PAGEOFF]
        cbnz    x5, restore_vm
        ldr     w3, [x25, #V_SP0]
        add     x22, x25, w3, uxtw
        ldr     w3, [x25, #V_RP0]
        add     x23, x25, w3, uxtw
        mov     w20, wzr
        b       go_cfa
restore_vm:
        mov     x22, x5
        ldr     x23, [x3, _w32z_saved_rsp@PAGEOFF]
        ldr     w20, [x3, _w32z_saved_tos@PAGEOFF]
go_cfa:
        mov     w0, #SCRATCH
        add     x19, x25, w0, uxtw
        add     x21, x25, w4, uxtw
        ldr     w0, [x21]
        add     x3, x27, w0, uxtw
        adrp    x5, _w32z_enter_dbg@PAGE
        add     x5, x5, _w32z_enter_dbg@PAGEOFF
        str     x25, [x5]
        str     x27, [x5, #8]
        str     x4,  [x5, #16]
        str     x0,  [x5, #24]
        str     x3,  [x5, #32]
        br      x3

_w32z_img_retc:
        adrp    x2, _w32z_saved_dsp@PAGE
        str     x22, [x2, _w32z_saved_dsp@PAGEOFF]
        str     x23, [x2, _w32z_saved_rsp@PAGEOFF]
        str     x20, [x2, _w32z_saved_tos@PAGEOFF]
        adrp    x2, saved_fp@PAGE
        ldr     x29, [x2, saved_fp@PAGEOFF]
        mov     sp, x29
        ldp     x19, x20, [sp, #16]
        ldp     x21, x22, [sp, #32]
        ldp     x23, x24, [sp, #48]
        ldp     x25, x26, [sp, #64]
        ldp     x27, x28, [sp, #80]
        ldp     x29, x30, [sp], #96
        mov     w0, wzr
        ret
