// ============================================================================
// Win32ForthZ — 32-bit ITC Forth kernel for ARM64
// Public domain. Lineage: Win32Forth (McKewan / Zimmer, 1994–2002).
//
// Cells are 32-bit. Forth addresses are offsets from the image origin (x25),
// matching classic Win32Forth EDI-relative addressing.
//
// Registers:
//   x19 = IP   (host pointer)
//   x20 = TOS  (32-bit value in w20)
//   x21 = W    (host pointer to CFA)
//   x22 = DSP  (data stack, grows down)
//   x23 = RSP  (return stack, grows down)
//   x25 = ORIGIN (host pointer to image)
//   x27 = code origin (p_noop in .text). CFA cell holds offset from x27.
// ============================================================================

        .text
        .align  4
        .globl  _w32z_vm_boot
        .globl  _w32z_vm_eval
        .globl  _w32z_vm_depth
        .globl  _w32z_vm_interpret_tib

        .equ    CELL, 4
        .equ    MAGICN, 26350037
        .equ    MAXBUFFER, 260
        .equ    HASH_THREADS, 157
        .equ    NAME_MAX, 63

        .equ    HOST_EMIT, 0x80
        .equ    HOST_KEY,  0x88
        .equ    HOST_KEYQ, 0x90
        .equ    HOST_RETC, 0x98
        .equ    HOST_INCLUDED, 0xA0
        .equ    HOST_SAVE2,    0xA8
        .equ    HOST_REFILL,   0xB0

        .equ    V_DP,       0x100
        .equ    V_SDP,      0x104
        .equ    V_TIN,      0x108
        .equ    V_STATE,    0x10C
        .equ    V_BASE,     0x110
        .equ    V_LAST,     0x114
        .equ    V_LASTLINK, 0x118
        .equ    V_CURRENT,  0x11C
        .equ    V_CONTEXT,  0x120
        .equ    V_SOURCEA,  0x160
        .equ    V_SOURCEL,  0x164
        .equ    V_SPAN,     0x168
        .equ    V_HLD,      0x16C
        .equ    V_CAPS,     0x170
        .equ    V_VOCLINK,  0x174
        .equ    V_LATESTNFA,0x178
        .equ    V_CSP,      0x17C
        .equ    V_FORTHWID, 0x180
        .equ    V_SP0,      0x184
        .equ    V_RP0,      0x188
        .equ    V_ENTRY,    0x18C
        .equ    V_TIBN,     0x190
        .equ    POCKET,     0x200
        .equ    TIB,        0x320
        .equ    TIB_SIZE,   1024
        .equ    SCRATCH,    0x800           // one-cell IP for interp_exec RETC
        .equ    PATHBUF_N,  272             // CPU-stack path copy (not SCRATCH)
        .equ    CODE_OFF,   0x1000
        .equ    SYS_SEP,    (768 * 1024)

        .macro  NEXT
        ldr     w0, [x19], #4
        add     x21, x25, w0, uxtw
        ldr     w0, [x21]
        add     x1, x27, w0, uxtw
        br      x1
        .endm

        .macro  DPUSH
        str     w20, [x22, #-4]!
        .endm

        .macro  DPOP
        ldr     w20, [x22], #4
        .endm

// ----------------------------------------------------------------------
// C ABI
// ----------------------------------------------------------------------
        .align  4
_w32z_vm_boot:
        stp     x29, x30, [sp, #-16]!
        stp     x19, x20, [sp, #-16]!
        stp     x21, x22, [sp, #-16]!
        stp     x23, x24, [sp, #-16]!
        stp     x25, x26, [sp, #-16]!
        stp     x27, x28, [sp, #-16]!
        mov     x25, x0                     // origin
        mov     x26, x1                     // size
        adrp    x27, p_noop@PAGE
        add     x27, x27, p_noop@PAGEOFF
        adrp    x0, code_origin@PAGE
        str     x27, [x0, code_origin@PAGEOFF]
        bl      boot_image
        mov     w0, wzr
        ldp     x27, x28, [sp], #16
        ldp     x25, x26, [sp], #16
        ldp     x23, x24, [sp], #16
        ldp     x21, x22, [sp], #16
        ldp     x19, x20, [sp], #16
        ldp     x29, x30, [sp], #16
        ret

_w32z_vm_eval:
        stp     x29, x30, [sp, #-16]!
        stp     x19, x20, [sp, #-16]!
        stp     x21, x22, [sp, #-16]!
        stp     x23, x24, [sp, #-16]!
        stp     x25, x26, [sp, #-16]!
        stp     x27, x28, [sp, #-16]!
        adrp    x2, _g_image@PAGE
        ldr     x25, [x2, _g_image@PAGEOFF]
        cbz     x25, eval_fail
        mov     x26, x0                     // line ptr (x27 is code origin)
        mov     x28, x1                     // len
        bl      vm_load
        mov     x0, x26
        mov     x1, x28
        bl      interpret_line
        bl      vm_save
        mov     w0, wzr
        b       eval_out
eval_fail:
        mov     w0, #-1
eval_out:
        ldp     x27, x28, [sp], #16
        ldp     x25, x26, [sp], #16
        ldp     x23, x24, [sp], #16
        ldp     x21, x22, [sp], #16
        ldp     x19, x20, [sp], #16
        ldp     x29, x30, [sp], #16
        ret

_w32z_vm_depth:
        adrp    x2, _g_image@PAGE
        ldr     x25, [x2, _g_image@PAGEOFF]
        cbz     x25, 1f
        ldr     w0, [x25, #V_SP0]
        adrp    x2, saved_dsp@PAGE
        ldr     x1, [x2, saved_dsp@PAGEOFF]
        cbz     x1, 1f
        add     x0, x25, w0, uxtw
        sub     x0, x0, x1
        lsr     w0, w0, #2
        ret
1:      mov     w0, wzr
        ret

_w32z_vm_interpret_tib:
        stp     x29, x30, [sp, #-16]!
        stp     x19, x20, [sp, #-16]!
        stp     x21, x22, [sp, #-16]!
        stp     x23, x24, [sp, #-16]!
        stp     x25, x26, [sp, #-16]!
        stp     x27, x28, [sp, #-16]!
        adrp    x2, _g_image@PAGE
        ldr     x25, [x2, _g_image@PAGEOFF]
        cbz     x25, itib_fail
        adrp    x0, interp_x29@PAGE
        ldr     x1, [x0, interp_x29@PAGEOFF]
        adrp    x0, interp_x30@PAGE
        ldr     x2, [x0, interp_x30@PAGEOFF]
        stp     x1, x2, [sp, #-16]!
        ldr     x1, [x25, #HOST_RETC]
        str     x1, [sp, #-16]!
        bl      vm_load
        bl      interp_enter
        bl      vm_save
        ldr     x1, [sp], #16
        str     x1, [x25, #HOST_RETC]
        ldp     x1, x2, [sp], #16
        adrp    x0, interp_x29@PAGE
        str     x1, [x0, interp_x29@PAGEOFF]
        adrp    x0, interp_x30@PAGE
        str     x2, [x0, interp_x30@PAGEOFF]
        mov     w0, wzr
        b       itib_out
itib_fail:
        mov     w0, #-1
itib_out:
        ldp     x27, x28, [sp], #16
        ldp     x25, x26, [sp], #16
        ldp     x23, x24, [sp], #16
        ldp     x21, x22, [sp], #16
        ldp     x19, x20, [sp], #16
        ldp     x29, x30, [sp], #16
        ret

        .data
        .align  3
saved_dsp:      .quad   0
saved_rsp:      .quad   0
saved_tos:      .quad   0
code_origin:    .quad   0
interp_x29:     .quad   0
interp_x30:     .quad   0
        .align  2
exit_cfa_rel:   .word   0
retc_cfa_rel:   .word   0
lit_cfa_rel:    .word   0
docol_code_off: .word   0
docon_code_off: .word   0
dovar_code_off: .word   0
dodoes_code_off:.word   0
zbranch_cfa_rel:.word   0
branch_cfa_rel: .word   0
ido_cfa_rel:    .word   0
iloop_cfa_rel:  .word   0

        .text
vm_save:
        adrp    x0, saved_dsp@PAGE
        str     x22, [x0, saved_dsp@PAGEOFF]
        adrp    x0, saved_rsp@PAGE
        str     x23, [x0, saved_rsp@PAGEOFF]
        adrp    x0, saved_tos@PAGE
        str     x20, [x0, saved_tos@PAGEOFF]
        ret

vm_load:
        adrp    x0, code_origin@PAGE
        ldr     x27, [x0, code_origin@PAGEOFF]
        ldr     w0, [x25, #V_SP0]
        add     x22, x25, w0, uxtw
        ldr     w0, [x25, #V_RP0]
        add     x23, x25, w0, uxtw
        adrp    x0, saved_dsp@PAGE
        ldr     x1, [x0, saved_dsp@PAGEOFF]
        cbz     x1, 1f
        mov     x22, x1
        adrp    x0, saved_rsp@PAGE
        ldr     x23, [x0, saved_rsp@PAGEOFF]
        adrp    x0, saved_tos@PAGE
        ldr     x20, [x0, saved_tos@PAGEOFF]
1:      ret

// ----------------------------------------------------------------------
// Boot
// ----------------------------------------------------------------------
boot_image:
        stp     x29, x30, [sp, #-16]!
        str     wzr, [x25, #0]
        mov     w0, #(MAGICN & 0xFFFF)
        movk    w0, #((MAGICN >> 16) & 0xFFFF), lsl #16
        str     w0, [x25, #4]
        movz    w0, #((8 * 1024 * 1024) >> 16), lsl #16
        str     w0, [x25, #8]               // APPSIZE
        movz    w0, #((2 * 1024 * 1024) >> 16), lsl #16
        str     w0, [x25, #0x10]            // SYSSIZE
        movz    w0, #(SYS_SEP >> 16), lsl #16
        str     w0, [x25, #0x18]            // SSEPARATION

        adrp    x0, _w32z_host_emit@PAGE
        add     x0, x0, _w32z_host_emit@PAGEOFF
        str     x0, [x25, #HOST_EMIT]
        adrp    x0, _w32z_host_key@PAGE
        add     x0, x0, _w32z_host_key@PAGEOFF
        str     x0, [x25, #HOST_KEY]
        adrp    x0, _w32z_host_keyq@PAGE
        add     x0, x0, _w32z_host_keyq@PAGEOFF
        str     x0, [x25, #HOST_KEYQ]
        str     xzr, [x25, #HOST_RETC]
        adrp    x0, _w32z_host_included@PAGE
        add     x0, x0, _w32z_host_included@PAGEOFF
        str     x0, [x25, #HOST_INCLUDED]
        adrp    x0, _w32z_host_save2@PAGE
        add     x0, x0, _w32z_host_save2@PAGEOFF
        str     x0, [x25, #HOST_SAVE2]
        adrp    x0, _w32z_host_refill@PAGE
        add     x0, x0, _w32z_host_refill@PAGEOFF
        str     x0, [x25, #HOST_REFILL]

        sub     x0, x26, #0x2000
        str     w0, [x25, #V_SP0]
        add     x22, x25, x0
        sub     x0, x26, #0x1000
        str     w0, [x25, #V_RP0]
        add     x23, x25, x0
        mov     w20, wzr

        mov     w0, #10
        str     w0, [x25, #V_BASE]
        str     wzr, [x25, #V_STATE]
        str     wzr, [x25, #V_TIN]
        mov     w0, #-1
        str     w0, [x25, #V_CAPS]

        mov     w0, #CODE_OFF
        str     w0, [x25, #V_DP]
        movz    w0, #(SYS_SEP >> 16), lsl #16
        str     w0, [x25, #V_SDP]

        bl      create_forth_voc
        bl      install_all_code
        mov     w20, wzr
        bl      vm_save
        bl      cold_highlevel
        ldp     x29, x30, [sp], #16
        ret

// FORTH vocabulary at SDP: [vlink] [#threads] [thread 0 .. 156]
create_forth_voc:
        ldr     w9, [x25, #V_DP]
        add     w10, w9, #4
        str     w10, [x25, w9, uxtw]
        add     w9, w9, #8
        str     w9, [x25, #V_DP]

        ldr     w11, [x25, #V_SDP]
        str     wzr, [x25, w11, uxtw]       // vlink
        add     w11, w11, #4
        mov     w0, #HASH_THREADS
        str     w0, [x25, w11, uxtw]
        add     w11, w11, #4
        str     w11, [x25, #V_FORTHWID]
        str     w11, [x25, #V_CURRENT]
        str     w11, [x25, #V_CONTEXT]
        str     wzr, [x25, #(V_CONTEXT + 4)]
        mov     w0, #HASH_THREADS
1:      str     wzr, [x25, w11, uxtw]
        add     w11, w11, #4
        subs    w0, w0, #1
        b.ne    1b
        str     w11, [x25, #V_SDP]
        ret

// hash: a1 n1 #threads -- byte-offset of thread (Win32Forth "#HASH")
hash_threads:
        cbz     w1, 2f
        mov     w3, w1
        add     x4, x25, w0, uxtw
1:      ror     w3, w3, #25                 // rol 7
        ldrb    w5, [x4], #1
        add     w3, w3, w5
        subs    w1, w1, #1
        b.ne    1b
        udiv    w4, w3, w2
        msub    w3, w4, w2, w3
        lsl     w0, w3, #2
        ret
2:      mov     w0, wzr
        ret

// build_header(name zstring, cfa_rel, immediate_flag in w2)
build_header:
        stp     x29, x30, [sp, #-16]!
        mov     x6, x0
        mov     w7, w1
        mov     w8, w2
        mov     x0, x6
        mov     w1, wzr
1:      ldrb    w3, [x0], #1
        cbz     w3, 2f
        add     w1, w1, #1
        b       1b
2:      cmp     w1, #NAME_MAX
        b.ls    3f
        mov     w1, #NAME_MAX
3:      mov     w9, w1
        sub     sp, sp, #80
        mov     x10, sp
        mov     w11, w9
        mov     x0, x6
4:      cbz     w11, 5f
        ldrb    w3, [x0], #1
        cmp     w3, #'a'
        b.lo    41f
        cmp     w3, #'z'
        b.hi    41f
        sub     w3, w3, #32
41:     strb    w3, [x10], #1
        sub     w11, w11, #1
        b       4b
5:
        add     x12, x25, #POCKET
        add     x12, x12, #1
        mov     x10, sp
        mov     w11, w9
6:      cbz     w11, 7f
        ldrb    w3, [x10], #1
        strb    w3, [x12], #1
        sub     w11, w11, #1
        b       6b
7:      mov     w0, #POCKET
        add     w0, w0, #1
        mov     w1, w9
        mov     w2, #HASH_THREADS
        bl      hash_threads
        ldr     w1, [x25, #V_CURRENT]
        add     w13, w1, w0
        str     w13, [x25, #V_LASTLINK]

        ldr     w14, [x25, #V_SDP]
        add     w14, w14, #3
        and     w14, w14, #~3
        mov     w0, #-1
        str     w0, [x25, w14, uxtw]
        add     w14, w14, #4
        add     w0, w14, w9
        add     w0, w0, #1
        add     w0, w0, #3
        and     w0, w0, #~3
        sub     w14, w0, w9
        sub     w14, w14, #1
        add     x10, x25, w14, uxtw
        mov     x12, sp
        mov     w11, w9
8:      cbz     w11, 9f
        ldrb    w3, [x12], #1
        strb    w3, [x10], #1
        sub     w11, w11, #1
        b       8b
9:      add     w15, w14, w9
        mov     w3, w9
        cmp     w8, #0
        b.eq    10f
        orr     w3, w3, #128
10:     strb    w3, [x25, w15, uxtw]
        add     w16, w15, #1
        str     wzr, [x25, w16, uxtw]
        add     w16, w15, #5
        ldr     w0, [x25, w13, uxtw]
        str     w0, [x25, w16, uxtw]
        str     w16, [x25, w13, uxtw]
        add     w16, w15, #9
        str     w7, [x25, w16, uxtw]
        add     w16, w16, #4
        str     w16, [x25, #V_SDP]
        str     w15, [x25, #V_LAST]
        add     sp, sp, #80
        ldp     x29, x30, [sp], #16
        ret

// CFA cell := (start - x27). Code stays in .text.
install_one_code:
        ldr     w3, [x25, #V_DP]
        add     w3, w3, #3
        and     w3, w3, #~3
        sub     x4, x0, x27
        str     w4, [x25, w3, uxtw]
        add     w0, w3, #4
        str     w0, [x25, #V_DP]
        mov     w0, w3
        ret

install_all_code:
        stp     x29, x30, [sp, #-16]!
        adrp    x19, boot_tab@PAGE
        add     x19, x19, boot_tab@PAGEOFF
1:      ldr     x0, [x19]
        cbz     x0, 2f
        ldr     x1, [x19, #8]
        ldr     x2, [x19, #16]
        ldr     w20, [x19, #24]
        mov     x0, x1
        mov     x1, x2
        bl      install_one_code
        mov     w1, w0
        ldr     x0, [x19]
        mov     w2, w20
        bl      build_header
        add     x19, x19, #32
        b       1b
2:      ldp     x29, x30, [sp], #16
        ret

// ----------------------------------------------------------------------
// Interpreter
// ----------------------------------------------------------------------
interpret_line:
        stp     x29, x30, [sp, #-16]!
        mov     x6, x0
        mov     x7, x1
        cmp     x7, #TIB_SIZE-1
        b.ls    1f
        mov     x7, #TIB_SIZE-1
1:      str     w7, [x25, #V_SOURCEL]
        mov     w0, #TIB
        str     w0, [x25, #V_SOURCEA]
        add     x2, x25, #TIB
        mov     x3, x7
2:      cbz     x3, 3f
        ldrb    w4, [x6], #1
        strb    w4, [x2], #1
        sub     x3, x3, #1
        b       2b
3:      strb    wzr, [x2]
        str     wzr, [x25, #V_TIN]
        bl      interp_enter
        ldp     x29, x30, [sp], #16
        ret

word_bl:
        ldr     w2, [x25, #V_SOURCEA]
        ldr     w3, [x25, #V_SOURCEL]
        ldr     w4, [x25, #V_TIN]
        add     x5, x25, w2, uxtw
1:      cmp     w4, w3
        b.hs    4f
        ldrb    w6, [x5, w4, uxtw]
        cmp     w6, #32
        b.hi    2f
        add     w4, w4, #1
        b       1b
2:      mov     w7, w4
3:      cmp     w4, w3
        b.hs    5f
        ldrb    w6, [x5, w4, uxtw]
        cmp     w6, #32
        b.ls    5f
        add     w4, w4, #1
        b       3b
5:      sub     w1, w4, w7
        cmp     w4, w3
        b.hs    6f
        add     w4, w4, #1
6:      str     w4, [x25, #V_TIN]
        cmp     w1, #255
        b.ls    7f
        mov     w1, #255
7:      add     x8, x25, #POCKET
        strb    w1, [x8]
        add     x9, x5, w7, uxtw
        add     x10, x8, #1
        mov     w11, w1
8:      cbz     w11, 9f
        ldrb    w6, [x9], #1
        strb    w6, [x10], #1
        sub     w11, w11, #1
        b       8b
9:      strb    wzr, [x10]
        mov     w0, #POCKET
        ret
4:      str     w4, [x25, #V_TIN]
        add     x8, x25, #POCKET
        strb    wzr, [x8]
        strb    wzr, [x8, #1]
        mov     w0, #POCKET
        mov     w1, wzr
        ret

find_counted:
        stp     x29, x30, [sp, #-16]!
        add     x2, x25, w0, uxtw
        ldrb    w1, [x2]
        cbz     w1, find_miss0
        add     x3, x2, #1
        add     x4, x25, #POCKET
        add     x4, x4, #128
        mov     w5, w1
        mov     x6, x3
1:      cbz     w5, 2f
        ldrb    w7, [x6], #1
        cmp     w7, #'a'
        b.lo    11f
        cmp     w7, #'z'
        b.hi    11f
        sub     w7, w7, #32
11:     strb    w7, [x4], #1
        sub     w5, w5, #1
        b       1b
2:      mov     w9, w1
        mov     w0, #(POCKET + 128)
        mov     w1, w9
        mov     w2, #HASH_THREADS
        bl      hash_threads
        str     x0, [sp, #-16]!             // thread byte-offset
        str     xzr, [sp, #-16]!            // context slot
find_slot:
        ldr     w28, [sp]
        cmp     w28, #16
        b.hs    find_miss
        lsl     w1, w28, #2
        add     w1, w1, #V_CONTEXT
        ldr     w2, [x25, w1, uxtw]         // wid
        cbz     w2, find_miss
        ldr     x0, [sp, #16]
        add     w10, w2, w0
        ldr     w11, [x25, w10, uxtw]
find_loop:
        cbz     w11, find_next_slot
        sub     w12, w11, #5
        ldrb    w13, [x25, w12, uxtw]
        and     w14, w13, #63
        cmp     w14, w9
        b.ne    find_next
        sub     w15, w12, w14
        add     x16, x25, w15, uxtw
        add     x17, x25, #POCKET
        add     x17, x17, #128
        mov     w0, w14
3:      cbz     w0, find_hit
        ldrb    w1, [x16], #1
        ldrb    w2, [x17], #1
        cmp     w1, w2
        b.ne    find_next
        sub     w0, w0, #1
        b       3b
find_hit:
        add     sp, sp, #32
        add     w0, w12, #9
        ldr     w0, [x25, w0, uxtw]
        tst     w13, #128
        mov     w1, #1
        b.ne    find_ok
        mov     w1, #-1
find_ok:
        ldp     x29, x30, [sp], #16
        ret
find_next:
        ldr     w11, [x25, w11, uxtw]
        b       find_loop
find_next_slot:
        ldr     w28, [sp]
        add     w28, w28, #1
        str     w28, [sp]
        b       find_slot
find_miss:
        add     sp, sp, #32
find_miss0:
        mov     w0, wzr
        mov     w1, wzr
        ldp     x29, x30, [sp], #16
        ret

number_counted:
        add     x2, x25, w0, uxtw
        ldrb    w1, [x2]
        cbz     w1, num_fail
        add     x3, x2, #1
        mov     w4, wzr
        ldrb    w5, [x3]
        cmp     w5, #'-'
        b.ne    1f
        mov     w4, #1
        add     x3, x3, #1
        sub     w1, w1, #1
        cbz     w1, num_fail
1:      ldr     w6, [x25, #V_BASE]
        ldrb    w5, [x3]
        cmp     w5, #'$'
        b.ne    11f
        mov     w6, #16
        add     x3, x3, #1
        sub     w1, w1, #1
        cbz     w1, num_fail
11:     mov     w7, wzr
2:      cbz     w1, 5f
        ldrb    w5, [x3], #1
        cmp     w5, #'a'
        b.lo    21f
        sub     w5, w5, #32
21:     cmp     w5, #'0'
        b.lo    num_fail
        cmp     w5, #'9'
        b.hi    22f
        sub     w5, w5, #'0'
        b       23f
22:     cmp     w5, #'A'
        b.lo    num_fail
        sub     w5, w5, #'A'
        add     w5, w5, #10
23:     cmp     w5, w6
        b.hs    num_fail
        umull   x7, w7, w6
        add     w7, w7, w5
        sub     w1, w1, #1
        b       2b
5:      cbz     w4, 6f
        neg     w7, w7
6:      mov     w0, w7
        mov     w1, #1
        ret
num_fail:
        mov     w0, wzr
        mov     w1, wzr
        ret

compile_xt:
        ldr     w1, [x25, #V_DP]
        str     w0, [x25, w1, uxtw]
        add     w1, w1, #4
        str     w1, [x25, #V_DP]
        ret

interp_enter:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, interp_x29@PAGE
        str     x29, [x0, interp_x29@PAGEOFF]
        adrp    x0, interp_x30@PAGE
        str     x30, [x0, interp_x30@PAGEOFF]
        adrp    x0, interpret_continue@PAGE
        add     x0, x0, interpret_continue@PAGEOFF
        str     x0, [x25, #HOST_RETC]
        b       interp_loop

interpret_continue:
        adrp    x0, interp_x30@PAGE
        ldr     x30, [x0, interp_x30@PAGEOFF]
        adrp    x0, interp_x29@PAGE
        ldr     x29, [x0, interp_x29@PAGEOFF]
        b       interp_loop

interp_loop:
        bl      word_bl
        cbz     w1, interp_done
        mov     w24, w0                     // pocket rel (not IP)
        bl      find_counted
        cbnz    w1, interp_found
        mov     w0, w24
        bl      number_counted
        cbz     w1, interp_undef
        ldr     w2, [x25, #V_STATE]
        cbnz    w2, interp_lit
        DPUSH
        mov     w20, w0
        b       interp_loop
interp_lit:
        adrp    x1, lit_cfa_rel@PAGE
        ldr     w1, [x1, lit_cfa_rel@PAGEOFF]
        mov     w2, w0
        mov     w0, w1
        bl      compile_xt
        mov     w0, w2
        bl      compile_xt
        b       interp_loop
interp_found:
        ldr     w2, [x25, #V_STATE]
        cbz     w2, interp_exec
        cmp     w1, #1
        b.eq    interp_exec
        bl      compile_xt
        b       interp_loop
interp_exec:
        // Plant RETC at SCRATCH so a CODE/colon word NEXTs back to C.
        // Path copies in (INCLUDED)/SAVE2 must not use this cell.
        adrp    x1, retc_cfa_rel@PAGE
        ldr     w1, [x1, retc_cfa_rel@PAGEOFF]
        mov     w2, #SCRATCH
        str     w1, [x25, w2, uxtw]
        add     x19, x25, w2, uxtw
        add     x21, x25, w0, uxtw
        ldr     w0, [x21]
        add     x1, x27, w0, uxtw
        br      x1
interp_undef:
        add     x0, x25, #POCKET
        ldrb    w1, [x0], #1
1:      cbz     w1, 2f
        ldrb    w2, [x0], #1
        stp     x0, x1, [sp, #-16]!
        mov     w0, w2
        bl      _w32z_host_emit
        ldp     x0, x1, [sp], #16
        sub     w1, w1, #1
        b       1b
2:      mov     w0, #' '
        bl      _w32z_host_emit
        mov     w0, #'?'
        bl      _w32z_host_emit
        mov     w0, #10
        bl      _w32z_host_emit
        b       interp_done
interp_done:
        ldp     x29, x30, [sp], #16
        ret

cold_highlevel:
        stp     x29, x30, [sp, #-16]!
        bl      patch_from_names
        adrp    x0, kernel_fth@PAGE
        add     x0, x0, kernel_fth@PAGEOFF
        adrp    x1, kernel_fth_end@PAGE
        add     x1, x1, kernel_fth_end@PAGEOFF
        sub     x1, x1, x0
        bl      eval_blob
        ldp     x29, x30, [sp], #16
        ret

eval_blob:
        stp     x29, x30, [sp, #-16]!
        mov     x6, x0
        add     x7, x0, x1
blob_line:
        cmp     x6, x7
        b.hs    blob_done
        mov     x8, x6
1:      cmp     x6, x7
        b.hs    2f
        ldrb    w9, [x6]
        cmp     w9, #10
        b.eq    2f
        cmp     w9, #13
        b.eq    2f
        add     x6, x6, #1
        b       1b
2:      sub     x1, x6, x8
        mov     x0, x8
        stp     x6, x7, [sp, #-16]!
        stp     x8, xzr, [sp, #-16]!
        bl      interpret_line
        ldp     x8, xzr, [sp], #16
        ldp     x6, x7, [sp], #16
        cmp     x6, x7
        b.hs    blob_done
        ldrb    w9, [x6]
        cmp     w9, #13
        b.ne    3f
        add     x6, x6, #1
3:      cmp     x6, x7
        b.hs    blob_done
        ldrb    w9, [x6]
        cmp     w9, #10
        b.ne    blob_line
        add     x6, x6, #1
        b       blob_line
blob_done:
        ldp     x29, x30, [sp], #16
        ret

patch_from_names:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, name_LIT@PAGE
        add     x0, x0, name_LIT@PAGEOFF
        bl      lookup_zname
        adrp    x1, lit_cfa_rel@PAGE
        str     w0, [x1, lit_cfa_rel@PAGEOFF]
        adrp    x0, name_RETC@PAGE
        add     x0, x0, name_RETC@PAGEOFF
        bl      lookup_zname
        adrp    x1, retc_cfa_rel@PAGE
        str     w0, [x1, retc_cfa_rel@PAGEOFF]
        adrp    x0, name_EXIT@PAGE
        add     x0, x0, name_EXIT@PAGEOFF
        bl      lookup_zname
        adrp    x1, exit_cfa_rel@PAGE
        str     w0, [x1, exit_cfa_rel@PAGEOFF]
        str     w0, [x25, #V_ENTRY]
        adrp    x0, name_ZBR@PAGE
        add     x0, x0, name_ZBR@PAGEOFF
        bl      lookup_zname
        adrp    x1, zbranch_cfa_rel@PAGE
        str     w0, [x1, zbranch_cfa_rel@PAGEOFF]
        adrp    x0, name_BR@PAGE
        add     x0, x0, name_BR@PAGEOFF
        bl      lookup_zname
        adrp    x1, branch_cfa_rel@PAGE
        str     w0, [x1, branch_cfa_rel@PAGEOFF]
        adrp    x0, name_PDO@PAGE
        add     x0, x0, name_PDO@PAGEOFF
        bl      lookup_zname
        adrp    x1, ido_cfa_rel@PAGE
        str     w0, [x1, ido_cfa_rel@PAGEOFF]
        adrp    x0, name_PLOOP@PAGE
        add     x0, x0, name_PLOOP@PAGEOFF
        bl      lookup_zname
        adrp    x1, iloop_cfa_rel@PAGE
        str     w0, [x1, iloop_cfa_rel@PAGEOFF]

        adrp    x0, p_docol@PAGE
        add     x0, x0, p_docol@PAGEOFF
        sub     x0, x0, x27
        adrp    x1, docol_code_off@PAGE
        str     w0, [x1, docol_code_off@PAGEOFF]
        adrp    x0, p_docon@PAGE
        add     x0, x0, p_docon@PAGEOFF
        sub     x0, x0, x27
        adrp    x1, docon_code_off@PAGE
        str     w0, [x1, docon_code_off@PAGEOFF]
        adrp    x0, p_dovar@PAGE
        add     x0, x0, p_dovar@PAGEOFF
        sub     x0, x0, x27
        adrp    x1, dovar_code_off@PAGE
        str     w0, [x1, dovar_code_off@PAGEOFF]
        adrp    x0, p_dodoes@PAGE
        add     x0, x0, p_dodoes@PAGEOFF
        sub     x0, x0, x27
        adrp    x1, dodoes_code_off@PAGE
        str     w0, [x1, dodoes_code_off@PAGEOFF]
        ldp     x29, x30, [sp], #16
        ret

lookup_zname:
        stp     x29, x30, [sp, #-16]!
        add     x1, x25, #POCKET
        mov     w2, wzr
        add     x3, x1, #1
1:      ldrb    w4, [x0], #1
        cbz     w4, 2f
        cmp     w4, #'a'
        b.lo    11f
        cmp     w4, #'z'
        b.hi    11f
        sub     w4, w4, #32
11:     strb    w4, [x3], #1
        add     w2, w2, #1
        b       1b
2:      strb    w2, [x1]
        strb    wzr, [x3]
        mov     w0, #POCKET
        bl      find_counted
        ldp     x29, x30, [sp], #16
        ret

        .data
name_LIT:       .asciz  "LIT"
name_RETC:      .asciz  "RETC"
name_EXIT:      .asciz  "EXIT"
name_ZBR:       .asciz  "?BRANCH"
name_BR:        .asciz  "BRANCH"
name_PDO:       .asciz  "(DO)"
name_PLOOP:     .asciz  "(LOOP)"

// ----------------------------------------------------------------------
// CODE primitives
// ----------------------------------------------------------------------
        .text
        .align  4

p_noop:
        NEXT
p_noop_end:

p_exit:
        ldr     w0, [x23], #4
        add     x19, x25, w0, uxtw
        NEXT
p_exit_end:

p_lit:
        DPUSH
        ldr     w20, [x19], #4
        NEXT
p_lit_end:

p_execute:
        mov     w0, w20
        DPOP
        add     x21, x25, w0, uxtw
        ldr     w0, [x21]
        add     x1, x27, w0, uxtw
        br      x1
p_execute_end:

p_branch:
        ldr     w0, [x19]
        add     x19, x19, w0, sxtw
        NEXT
p_branch_end:

p_zbranch:
        ldr     w0, [x19]
        add     x1, x19, #4
        add     x2, x19, w0, sxtw
        cmp     w20, #0
        csel    x19, x2, x1, eq
        DPOP
        NEXT
p_zbranch_end:

p_drop:
        DPOP
        NEXT
p_drop_end:

p_dup:
        DPUSH
        NEXT
p_dup_end:

p_swap:
        ldr     w0, [x22]
        str     w20, [x22]
        mov     w20, w0
        NEXT
p_swap_end:

p_over:
        DPUSH
        ldr     w20, [x22, #4]
        NEXT
p_over_end:

p_rot:
        ldr     w0, [x22, #4]
        ldr     w1, [x22]
        str     w20, [x22]
        str     w1, [x22, #4]
        mov     w20, w0
        NEXT
p_rot_end:

p_nrot:
        ldr     w0, [x22]
        ldr     w1, [x22, #4]
        str     w20, [x22, #4]
        str     w1, [x22]
        mov     w20, w0
        NEXT
p_nrot_end:

p_qdup:
        cbz     w20, 1f
        DPUSH
1:      NEXT
p_qdup_end:

p_nip:
        add     x22, x22, #4
        NEXT
p_nip_end:

p_tuck:
        ldr     w0, [x22]
        str     w20, [x22]
        str     w0, [x22, #-4]!
        NEXT
p_tuck_end:

p_tor:
        str     w20, [x23, #-4]!
        DPOP
        NEXT
p_tor_end:

p_rfrom:
        DPUSH
        ldr     w20, [x23], #4
        NEXT
p_rfrom_end:

p_rfetch:
        DPUSH
        ldr     w20, [x23]
        NEXT
p_rfetch_end:

p_rtdrop:
        add     x23, x23, #4
        NEXT
p_rtdrop_end:

p_fetch:
        ldr     w20, [x25, w20, uxtw]
        NEXT
p_fetch_end:

p_store:
        ldr     w0, [x22], #4
        str     w0, [x25, w20, uxtw]
        DPOP
        NEXT
p_store_end:

p_plusstore:
        ldr     w0, [x22], #4
        ldr     w1, [x25, w20, uxtw]
        add     w1, w1, w0
        str     w1, [x25, w20, uxtw]
        DPOP
        NEXT
p_plusstore_end:

p_cfetch:
        ldrb    w20, [x25, w20, uxtw]
        NEXT
p_cfetch_end:

p_cstore:
        ldr     w0, [x22], #4
        strb    w0, [x25, w20, uxtw]
        DPOP
        NEXT
p_cstore_end:

p_plus:
        ldr     w0, [x22], #4
        add     w20, w0, w20
        NEXT
p_plus_end:

p_minus:
        ldr     w0, [x22], #4
        sub     w20, w0, w20
        NEXT
p_minus_end:

p_and:
        ldr     w0, [x22], #4
        and     w20, w0, w20
        NEXT
p_and_end:

p_or:
        ldr     w0, [x22], #4
        orr     w20, w0, w20
        NEXT
p_or_end:

p_xor:
        ldr     w0, [x22], #4
        eor     w20, w0, w20
        NEXT
p_xor_end:

p_invert:
        mvn     w20, w20
        NEXT
p_invert_end:

p_negate:
        neg     w20, w20
        NEXT
p_negate_end:

p_oneplus:
        add     w20, w20, #1
        NEXT
p_oneplus_end:

p_oneminus:
        sub     w20, w20, #1
        NEXT
p_oneminus_end:

p_twostar:
        lsl     w20, w20, #1
        NEXT
p_twostar_end:

p_twoslash:
        asr     w20, w20, #1
        NEXT
p_twoslash_end:

p_lshift:
        ldr     w0, [x22], #4
        lsl     w20, w0, w20
        NEXT
p_lshift_end:

p_rshift:
        ldr     w0, [x22], #4
        lsr     w20, w0, w20
        NEXT
p_rshift_end:

p_star:
        ldr     w0, [x22], #4
        mul     w20, w0, w20
        NEXT
p_star_end:

p_slash:
        ldr     w0, [x22], #4
        sdiv    w20, w0, w20
        NEXT
p_slash_end:

p_zneq:
        cmp     w20, #0
        csetm   w20, eq
        NEXT
p_zneq_end:

p_zlt:
        cmp     w20, #0
        csetm   w20, lt
        NEXT
p_zlt_end:

p_eq:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csetm   w20, eq
        NEXT
p_eq_end:

p_lt:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csetm   w20, lt
        NEXT
p_lt_end:

p_ult:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csetm   w20, lo
        NEXT
p_ult_end:

p_cellplus:
        add     w20, w20, #4
        NEXT
p_cellplus_end:

p_cells:
        lsl     w20, w20, #2
        NEXT
p_cells_end:

p_relabs:
        NEXT
p_relabs_end:

p_absrel:
        NEXT
p_absrel_end:

p_spfetch:
        DPUSH
        sub     x0, x22, x25
        mov     w20, w0
        NEXT
p_spfetch_end:

p_spstore:
        add     x22, x25, w20, uxtw
        DPOP
        NEXT
p_spstore_end:

p_rpfetch:
        DPUSH
        sub     x0, x23, x25
        mov     w20, w0
        NEXT
p_rpfetch_end:

p_rpstore:
        add     x23, x25, w20, uxtw
        DPOP
        NEXT
p_rpstore_end:

p_depth:
        ldr     w0, [x25, #V_SP0]
        add     x0, x25, w0, uxtw
        sub     x0, x0, x22
        lsr     w0, w0, #2
        DPUSH
        mov     w20, w0
        NEXT
p_depth_end:

p_emit:
        ldr     x1, [x25, #HOST_EMIT]
        cbz     x1, 1f
        mov     w0, w20
        blr     x1
1:      DPOP
        NEXT
p_emit_end:

p_key:
        DPUSH
        ldr     x1, [x25, #HOST_KEY]
        cbz     x1, 1f
        blr     x1
        mov     w20, w0
        NEXT
1:      mov     w20, #-1
        NEXT
p_key_end:

p_here:
        DPUSH
        ldr     w20, [x25, #V_DP]
        NEXT
p_here_end:

p_allot:
        ldr     w0, [x25, #V_DP]
        add     w0, w0, w20
        str     w0, [x25, #V_DP]
        DPOP
        NEXT
p_allot_end:

p_comma:
        ldr     w0, [x25, #V_DP]
        str     w20, [x25, w0, uxtw]
        add     w0, w0, #4
        str     w0, [x25, #V_DP]
        DPOP
        NEXT
p_comma_end:

p_ccomma:
        ldr     w0, [x25, #V_DP]
        strb    w20, [x25, w0, uxtw]
        add     w0, w0, #1
        str     w0, [x25, #V_DP]
        DPOP
        NEXT
p_ccomma_end:

p_state:
        DPUSH
        mov     w20, #V_STATE
        NEXT
p_state_end:

p_base:
        DPUSH
        mov     w20, #V_BASE
        NEXT
p_base_end:

p_tin:
        DPUSH
        mov     w20, #V_TIN
        NEXT
p_tin_end:

p_dp:
        DPUSH
        mov     w20, #V_DP
        NEXT
p_dp_end:

p_sdp:
        DPUSH
        mov     w20, #V_SDP
        NEXT
p_sdp_end:

p_last:
        DPUSH
        mov     w20, #V_LAST
        NEXT
p_last_end:

p_count:
        ldrb    w0, [x25, w20, uxtw]
        add     w20, w20, #1
        DPUSH
        mov     w20, w0
        NEXT
p_count_end:

p_cr:
        ldr     x1, [x25, #HOST_EMIT]
        cbz     x1, 1f
        mov     w0, #10
        blr     x1
1:      NEXT
p_cr_end:

p_on:
        mov     w0, #-1
        str     w0, [x25, w20, uxtw]
        DPOP
        NEXT
p_on_end:

p_off:
        str     wzr, [x25, w20, uxtw]
        DPOP
        NEXT
p_off_end:

p_docol:
        sub     x0, x19, x25
        str     w0, [x23, #-4]!
        add     x19, x21, #4
        NEXT
p_docol_end:

p_dovar:
        DPUSH
        sub     x0, x21, x25
        add     w20, w0, #4
        NEXT
p_dovar_end:

p_docon:
        DPUSH
        ldr     w20, [x21, #4]
        NEXT
p_docon_end:

p_dodefer:
        ldr     w0, [x21, #4]
        add     x21, x25, w0, uxtw
        ldr     w0, [x21]
        add     x1, x27, w0, uxtw
        br      x1
p_dodefer_end:

p_retc:
        ldr     x1, [x25, #HOST_RETC]
        br      x1
p_retc_end:

p_fill:
        mov     w2, w20
        ldr     w1, [x22], #4
        ldr     w0, [x22], #4
        DPOP
        add     x0, x25, w0, uxtw
1:      cbz     w1, 2f
        strb    w2, [x0], #1
        sub     w1, w1, #1
        b       1b
2:      NEXT
p_fill_end:

p_cmove:
        mov     w2, w20
        ldr     w1, [x22], #4
        ldr     w0, [x22], #4
        DPOP
        add     x0, x25, w0, uxtw
        add     x1, x25, w1, uxtw
1:      cbz     w2, 2f
        ldrb    w3, [x0], #1
        strb    w3, [x1], #1
        sub     w2, w2, #1
        b       1b
2:      NEXT
p_cmove_end:

p_umstar:
        ldr     w0, [x22]
        umull   x1, w0, w20
        str     w1, [x22]
        lsr     x20, x1, #32
        NEXT
p_umstar_end:

p_pick:
        cbz     w20, 1f
        sub     w0, w20, #1
        lsl     w0, w0, #2
        ldr     w20, [x22, w0, uxtw]
        NEXT
1:      DPUSH
        NEXT
p_pick_end:

p_gt:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csetm   w20, gt
        NEXT
p_gt_end:

p_ne:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csetm   w20, ne
        NEXT
p_ne_end:

p_zgt:
        cmp     w20, #0
        csetm   w20, gt
        NEXT
p_zgt_end:

p_ido:
        ldr     w0, [x22], #4
        str     wzr, [x23, #-4]!
        str     w0, [x23, #-4]!
        str     w20, [x23, #-4]!
        DPOP
        NEXT
p_ido_end:

p_iloop:
        ldr     w0, [x23]
        add     w0, w0, #1
        str     w0, [x23]
        ldr     w1, [x23, #4]
        cmp     w0, w1
        b.eq    1f
        ldr     w0, [x19]
        add     x19, x19, w0, sxtw
        NEXT
1:      add     x23, x23, #12
        add     x19, x19, #4
        NEXT
p_iloop_end:

p_i:
        DPUSH
        ldr     w20, [x23]
        NEXT
p_i_end:

p_unloop:
        add     x23, x23, #12
        NEXT
p_unloop_end:

p_mod:
        ldr     w0, [x22], #4
        sdiv    w1, w0, w20
        msub    w20, w1, w20, w0
        NEXT
p_mod_end:

p_syshere:
        DPUSH
        ldr     w20, [x25, #V_SDP]
        NEXT
p_syshere_end:

p_sysallot:
        ldr     w0, [x25, #V_SDP]
        add     w0, w0, w20
        str     w0, [x25, #V_SDP]
        DPOP
        NEXT
p_sysallot_end:

p_current:
        DPUSH
        mov     w20, #V_CURRENT
        NEXT
p_current_end:

p_context:
        DPUSH
        mov     w20, #V_CONTEXT
        NEXT
p_context_end:

p_forthwid:
        DPUSH
        ldr     w20, [x25, #V_FORTHWID]
        NEXT
p_forthwid_end:

p_type:
        mov     w1, w20
        ldr     w0, [x22], #4
        DPOP
        add     x0, x25, w0, uxtw
        ldr     x3, [x25, #HOST_EMIT]
1:      cbz     w1, 2f
        ldrb    w4, [x0], #1
        cbz     x3, 11f
        stp     x0, x1, [sp, #-16]!
        stp     x3, x30, [sp, #-16]!
        mov     w0, w4
        blr     x3
        ldp     x3, x30, [sp], #16
        ldp     x0, x1, [sp], #16
11:     sub     w1, w1, #1
        b       1b
2:      NEXT
p_type_end:

p_source:
        DPUSH
        ldr     w20, [x25, #V_SOURCEA]
        DPUSH
        ldr     w20, [x25, #V_SOURCEL]
        NEXT
p_source_end:

p_parse:
        ldr     w2, [x25, #V_SOURCEA]
        ldr     w3, [x25, #V_SOURCEL]
        ldr     w4, [x25, #V_TIN]
        add     x5, x25, w2, uxtw
        mov     w7, w4
1:      cmp     w4, w3
        b.hs    2f
        ldrb    w6, [x5, w4, uxtw]
        cmp     w6, w20
        b.eq    3f
        add     w4, w4, #1
        b       1b
3:      add     w8, w4, #1
        str     w8, [x25, #V_TIN]
        b       4f
2:      str     w4, [x25, #V_TIN]
4:      sub     w1, w4, w7
        add     w0, w2, w7
        mov     w20, w0
        DPUSH
        mov     w20, w1
        NEXT
p_parse_end:

p_colon:
        stp     x29, x30, [sp, #-16]!
        bl      word_bl
        cbz     w1, 1f
        ldr     w3, [x25, #V_DP]
        add     w3, w3, #3
        and     w3, w3, #~3
        adrp    x1, docol_code_off@PAGE
        ldr     w4, [x1, docol_code_off@PAGEOFF]
        str     w4, [x25, w3, uxtw]
        add     w5, w3, #4
        str     w5, [x25, #V_DP]
        add     x0, x25, #POCKET
        add     x0, x0, #1
        mov     w1, w3
        mov     w2, wzr
        bl      build_header
        mov     w0, #-1
        str     w0, [x25, #V_STATE]
1:      ldp     x29, x30, [sp], #16
        NEXT
p_colon_end:

p_semi:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, exit_cfa_rel@PAGE
        ldr     w0, [x0, exit_cfa_rel@PAGEOFF]
        bl      compile_xt
        str     wzr, [x25, #V_STATE]
        ldp     x29, x30, [sp], #16
        NEXT
p_semi_end:

p_lbracket:
        str     wzr, [x25, #V_STATE]
        NEXT
p_lbracket_end:

p_rbracket:
        mov     w0, #-1
        str     w0, [x25, #V_STATE]
        NEXT
p_rbracket_end:

p_immediate:
        ldr     w0, [x25, #V_LAST]
        ldrb    w1, [x25, w0, uxtw]
        orr     w1, w1, #128
        strb    w1, [x25, w0, uxtw]
        NEXT
p_immediate_end:

p_create:
        stp     x29, x30, [sp, #-16]!
        bl      word_bl
        cbz     w1, 1f
        ldr     w3, [x25, #V_DP]
        add     w3, w3, #3
        and     w3, w3, #~3
        adrp    x1, dovar_code_off@PAGE
        ldr     w4, [x1, dovar_code_off@PAGEOFF]
        str     w4, [x25, w3, uxtw]
        add     w5, w3, #4
        str     w5, [x25, #V_DP]
        add     x0, x25, #POCKET
        add     x0, x0, #1
        mov     w1, w3
        mov     w2, wzr
        bl      build_header
1:      ldp     x29, x30, [sp], #16
        NEXT
p_create_end:

p_variable:
        stp     x29, x30, [sp, #-16]!
        bl      word_bl
        cbz     w1, 1f
        ldr     w3, [x25, #V_DP]
        add     w3, w3, #3
        and     w3, w3, #~3
        adrp    x1, dovar_code_off@PAGE
        ldr     w4, [x1, dovar_code_off@PAGEOFF]
        str     w4, [x25, w3, uxtw]
        add     w5, w3, #4
        str     wzr, [x25, w5, uxtw]
        add     w5, w5, #4
        str     w5, [x25, #V_DP]
        add     x0, x25, #POCKET
        add     x0, x0, #1
        mov     w1, w3
        mov     w2, wzr
        bl      build_header
1:      ldp     x29, x30, [sp], #16
        NEXT
p_variable_end:

p_constant:
        stp     x29, x30, [sp, #-16]!
        bl      word_bl
        cbz     w1, 1f
        ldr     w3, [x25, #V_DP]
        add     w3, w3, #3
        and     w3, w3, #~3
        adrp    x1, docon_code_off@PAGE
        ldr     w4, [x1, docon_code_off@PAGEOFF]
        str     w4, [x25, w3, uxtw]
        add     w5, w3, #4
        str     w20, [x25, w5, uxtw]
        add     w5, w5, #4
        str     w5, [x25, #V_DP]
        add     x0, x25, #POCKET
        add     x0, x0, #1
        mov     w1, w3
        mov     w2, wzr
        bl      build_header
        DPOP
1:      ldp     x29, x30, [sp], #16
        NEXT
p_constant_end:

p_word:
        DPOP
        stp     x29, x30, [sp, #-16]!
        bl      word_bl
        ldp     x29, x30, [sp], #16
        DPUSH
        mov     w20, w0
        NEXT
p_word_end:

p_find:
        mov     w0, w20
        stp     x29, x30, [sp, #-16]!
        bl      find_counted
        ldp     x29, x30, [sp], #16
        cbz     w1, 1f
        mov     w20, w0
        DPUSH
        mov     w20, w1
        NEXT
1:      DPUSH
        mov     w20, wzr
        NEXT
p_find_end:

p_compile_comma:
        mov     w0, w20
        stp     x29, x30, [sp, #-16]!
        bl      compile_xt
        ldp     x29, x30, [sp], #16
        DPOP
        NEXT
p_compile_comma_end:

p_if:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, zbranch_cfa_rel@PAGE
        ldr     w0, [x0, zbranch_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        DPUSH
        mov     w20, w1
        mov     w0, wzr
        bl      compile_xt
        ldp     x29, x30, [sp], #16
        NEXT
p_if_end:

p_then:
        ldr     w1, [x25, #V_DP]
        sub     w0, w1, w20
        str     w0, [x25, w20, uxtw]
        DPOP
        NEXT
p_then_end:

p_else:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, branch_cfa_rel@PAGE
        ldr     w0, [x0, branch_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        mov     w0, wzr
        str     w0, [x25, w1, uxtw]
        add     w2, w1, #4
        str     w2, [x25, #V_DP]
        sub     w0, w2, w20
        str     w0, [x25, w20, uxtw]
        mov     w20, w1
        ldp     x29, x30, [sp], #16
        NEXT
p_else_end:

p_begin:
        DPUSH
        ldr     w20, [x25, #V_DP]
        NEXT
p_begin_end:

p_until:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, zbranch_cfa_rel@PAGE
        ldr     w0, [x0, zbranch_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        sub     w0, w20, w1
        bl      compile_xt
        DPOP
        ldp     x29, x30, [sp], #16
        NEXT
p_until_end:

p_again:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, branch_cfa_rel@PAGE
        ldr     w0, [x0, branch_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        sub     w0, w20, w1
        bl      compile_xt
        DPOP
        ldp     x29, x30, [sp], #16
        NEXT
p_again_end:

p_while:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, zbranch_cfa_rel@PAGE
        ldr     w0, [x0, zbranch_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        mov     w0, wzr
        bl      compile_xt
        // stack: begin-mark  while-mark(TOS was begin, we DPUSH then TOS=wmark)
        // After compile placeholder, HERE-4 is while-mark.
        ldr     w2, [x25, #V_DP]
        sub     w2, w2, #4
        // TOS currently begin-mark; push while-mark under? We want (wmark bmark)
        // Currently TOS=bmark from BEGIN. DPUSH, TOS=wmark, then SWAP → wmark under, bmark TOS.
        DPUSH
        mov     w20, w2
        ldr     w0, [x22]
        str     w20, [x22]
        mov     w20, w0
        ldp     x29, x30, [sp], #16
        NEXT
p_while_end:

p_repeat:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, branch_cfa_rel@PAGE
        ldr     w0, [x0, branch_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        sub     w0, w20, w1
        bl      compile_xt
        DPOP                            // while-mark
        ldr     w1, [x25, #V_DP]
        sub     w0, w1, w20
        str     w0, [x25, w20, uxtw]
        DPOP
        ldp     x29, x30, [sp], #16
        NEXT
p_repeat_end:

p_do:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, ido_cfa_rel@PAGE
        ldr     w0, [x0, ido_cfa_rel@PAGEOFF]
        bl      compile_xt
        DPUSH
        ldr     w20, [x25, #V_DP]
        ldp     x29, x30, [sp], #16
        NEXT
p_do_end:

p_loop:
        stp     x29, x30, [sp, #-16]!
        adrp    x0, iloop_cfa_rel@PAGE
        ldr     w0, [x0, iloop_cfa_rel@PAGEOFF]
        bl      compile_xt
        ldr     w1, [x25, #V_DP]
        sub     w0, w20, w1
        bl      compile_xt
        DPOP
        ldp     x29, x30, [sp], #16
        NEXT
p_loop_end:

p_paren:
        ldr     w2, [x25, #V_SOURCEA]
        ldr     w3, [x25, #V_SOURCEL]
        ldr     w4, [x25, #V_TIN]
        add     x5, x25, w2, uxtw
1:      cmp     w4, w3
        b.hs    2f
        ldrb    w6, [x5, w4, uxtw]
        add     w4, w4, #1
        cmp     w6, #')'
        b.ne    1b
2:      str     w4, [x25, #V_TIN]
        NEXT
p_paren_end:

p_backslash:
        ldr     w3, [x25, #V_SOURCEL]
        str     w3, [x25, #V_TIN]
        NEXT
p_backslash_end:

p_dot:
        stp     x29, x30, [sp, #-16]!
        mov     w0, w20
        DPOP
        bl      print_int
        ldr     x1, [x25, #HOST_EMIT]
        cbz     x1, 1f
        mov     w0, #' '
        blr     x1
1:      ldp     x29, x30, [sp], #16
        NEXT
p_dot_end:

print_int:
        stp     x29, x30, [sp, #-16]!
        mov     w1, w0
        cmp     w1, #0
        b.ge    1f
        ldr     x2, [x25, #HOST_EMIT]
        cbz     x2, 0f
        mov     w0, #'-'
        stp     x1, x2, [sp, #-16]!
        blr     x2
        ldp     x1, x2, [sp], #16
0:      neg     w1, w1
1:      ldr     w2, [x25, #V_BASE]
        cmp     w2, #2
        b.hs    2f
        mov     w2, #10
2:      mov     w3, wzr
        cbnz    w1, 3f
        mov     w0, #'0'
        ldr     x1, [x25, #HOST_EMIT]
        cbz     x1, 7f
        blr     x1
        b       7f
3:      udiv    w4, w1, w2
        msub    w5, w4, w2, w1
        cmp     w5, #10
        b.lo    4f
        add     w5, w5, #('A' - 10)
        b       5f
4:      add     w5, w5, #'0'
5:      str     w5, [sp, #-16]!
        add     w3, w3, #1
        mov     w1, w4
        cbnz    w1, 3b
6:      ldr     w0, [sp], #16
        ldr     x1, [x25, #HOST_EMIT]
        cbz     x1, 61f
        stp     x3, xzr, [sp, #-16]!
        blr     x1
        ldp     x3, xzr, [sp], #16
61:     subs    w3, w3, #1
        b.ne    6b
7:      ldp     x29, x30, [sp], #16
        ret

p_words:
        stp     x29, x30, [sp, #-16]!
        ldr     w10, [x25, #V_CURRENT]
        mov     w11, #HASH_THREADS
        mov     w12, wzr                    // col
w_thr:
        cbz     w11, w_done
        ldr     w13, [x25, w10, uxtw]
w_name:
        cbz     w13, w_next
        sub     w14, w13, #5
        ldrb    w15, [x25, w14, uxtw]
        and     w15, w15, #63
        sub     w16, w14, w15
        add     x0, x25, w16, uxtw
        mov     w1, w15
        ldr     x3, [x25, #HOST_EMIT]
1:      cbz     w1, 2f
        ldrb    w4, [x0], #1
        cbz     x3, 11f
        stp     x0, x1, [sp, #-16]!
        stp     x3, x10, [sp, #-16]!
        stp     x11, x12, [sp, #-16]!
        stp     x13, x14, [sp, #-16]!
        str     x15, [sp, #-16]!
        mov     w0, w4
        blr     x3
        ldr     x15, [sp], #16
        ldp     x13, x14, [sp], #16
        ldp     x11, x12, [sp], #16
        ldp     x3, x10, [sp], #16
        ldp     x0, x1, [sp], #16
11:     sub     w1, w1, #1
        b       1b
2:      mov     w0, #' '
        cbz     x3, 21f
        stp     x10, x11, [sp, #-16]!
        stp     x12, x13, [sp, #-16]!
        str     x3, [sp, #-16]!
        blr     x3
        ldr     x3, [sp], #16
        ldp     x12, x13, [sp], #16
        ldp     x10, x11, [sp], #16
21:     add     w12, w12, #1
        cmp     w12, #8
        b.lo    3f
        mov     w12, wzr
        mov     w0, #10
        cbz     x3, 3f
        stp     x10, x11, [sp, #-16]!
        stp     x12, x13, [sp, #-16]!
        blr     x3
        ldp     x12, x13, [sp], #16
        ldp     x10, x11, [sp], #16
3:      ldr     w13, [x25, w13, uxtw]
        b       w_name
w_next:
        add     w10, w10, #4
        sub     w11, w11, #1
        b       w_thr
w_done:
        ldr     x1, [x25, #HOST_EMIT]
        cbz     x1, 1f
        mov     w0, #10
        blr     x1
1:      ldp     x29, x30, [sp], #16
        NEXT
p_words_end:

p_max:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csel    w20, w0, w20, gt
        NEXT
p_max_end:

p_min:
        ldr     w0, [x22], #4
        cmp     w0, w20
        csel    w20, w0, w20, lt
        NEXT
p_min_end:

p_twodup:
        ldr     w0, [x22]
        DPUSH
        DPUSH
        str     w0, [x22]
        NEXT
p_twodup_end:

p_twodrop:
        add     x22, x22, #4
        DPOP
        NEXT
p_twodrop_end:

p_twoswap:
        ldr     w0, [x22]
        ldr     w1, [x22, #4]
        ldr     w2, [x22, #8]
        str     w0, [x22, #8]
        str     w20, [x22, #4]
        str     w2, [x22]
        mov     w20, w1
        NEXT
p_twoswap_end:

p_wfetch:
        ldrh    w20, [x25, w20, uxtw]
        NEXT
p_wfetch_end:

p_wstore:
        ldr     w0, [x22], #4
        strh    w0, [x25, w20, uxtw]
        DPOP
        NEXT
p_wstore_end:

p_hash:
        mov     w2, w20
        ldr     w1, [x22], #4
        ldr     w0, [x22], #4
        DPOP
        stp     x29, x30, [sp, #-16]!
        bl      hash_threads
        ldp     x29, x30, [sp], #16
        DPUSH
        mov     w20, w0
        NEXT
p_hash_end:

p_number:
        mov     w5, w20
        ldr     w4, [x22], #4
        DPOP
        cmp     w5, #255
        b.ls    1f
        mov     w5, #255
1:      add     x0, x25, #POCKET
        strb    w5, [x0]
        add     x1, x0, #1
        add     x2, x25, w4, uxtw
        mov     w3, w5
2:      cbz     w3, 3f
        ldrb    w6, [x2], #1
        strb    w6, [x1], #1
        sub     w3, w3, #1
        b       2b
3:      mov     w0, #POCKET
        stp     x29, x30, [sp, #-16]!
        bl      number_counted
        ldp     x29, x30, [sp], #16
        DPUSH
        mov     w20, w0
        DPUSH
        cmp     w1, #0
        csetm   w20, ne
        NEXT
p_number_end:

// w7=cfa, w2=wid -> w0=nfa or 0. Clobbers w9-w13.
nfa_in_wid:
        cbz     w2, 2f
        mov     w9, #HASH_THREADS
        mov     w10, w2
1:      cbz     w9, 2f
        ldr     w11, [x25, w10, uxtw]
10:     cbz     w11, 11f
        sub     w12, w11, #5
        add     w13, w12, #9
        ldr     w13, [x25, w13, uxtw]
        cmp     w13, w7
        b.eq    3f
        ldr     w11, [x25, w11, uxtw]
        b       10b
11:     add     w10, w10, #4
        sub     w9, w9, #1
        b       1b
2:      mov     w0, wzr
        ret
3:      mov     w0, w12
        ret

nfa_from_cfa:
        stp     x29, x30, [sp, #-16]!
        mov     w7, w0
        mov     w8, wzr
1:      cmp     w8, #16
        b.hs    4f
        lsl     w1, w8, #2
        add     w1, w1, #V_CONTEXT
        ldr     w2, [x25, w1, uxtw]
        cbz     w2, 2f
        bl      nfa_in_wid
        cbnz    w0, 3f
2:      add     w8, w8, #1
        b       1b
4:      ldr     w2, [x25, #V_CURRENT]
        bl      nfa_in_wid
        cbnz    w0, 3f
        ldr     w2, [x25, #V_FORTHWID]
        bl      nfa_in_wid
3:      ldp     x29, x30, [sp], #16
        ret

p_dodoes:
        DPUSH
        sub     x0, x21, x25
        add     w20, w0, #4
        sub     x1, x19, x25
        str     w1, [x23, #-4]!
        stp     x29, x30, [sp, #-16]!
        bl      nfa_from_cfa
        ldp     x29, x30, [sp], #16
        cbz     w0, 1f
        add     w1, w0, #1
        ldr     w1, [x25, w1, uxtw]
        add     x19, x25, w1, uxtw
        NEXT
1:      ldr     w0, [x23], #4
        add     x19, x25, w0, uxtw
        NEXT
p_dodoes_end:

p_pdoes:
        ldr     w0, [x25, #V_LAST]
        sub     x1, x19, x25
        add     w2, w0, #1
        str     w1, [x25, w2, uxtw]
        add     w2, w0, #9
        ldr     w3, [x25, w2, uxtw]
        adrp    x1, dodoes_code_off@PAGE
        ldr     w4, [x1, dodoes_code_off@PAGEOFF]
        str     w4, [x25, w3, uxtw]
        ldr     w0, [x23], #4
        add     x19, x25, w0, uxtw
        NEXT
p_pdoes_end:

p_included:
        mov     w2, w20
        ldr     w1, [x22], #4
        DPOP
        cmp     w2, #(MAXBUFFER - 1)
        b.ls    1f
        mov     w2, #(MAXBUFFER - 1)
1:      stp     x29, x30, [sp, #-16]!
        sub     sp, sp, #PATHBUF_N
        mov     x3, sp
        add     x4, x25, w1, uxtw
        mov     w5, w2
2:      cbz     w5, 3f
        ldrb    w6, [x4], #1
        strb    w6, [x3], #1
        sub     w5, w5, #1
        b       2b
3:      strb    wzr, [x3]
        bl      vm_save
        mov     x0, sp
        ldr     x1, [x25, #HOST_INCLUDED]
        cbz     x1, 4f
        blr     x1
        b       5f
4:      mov     w0, #-1
5:      mov     w28, w0
        bl      vm_load
        add     sp, sp, #PATHBUF_N
        ldp     x29, x30, [sp], #16
        DPUSH
        mov     w20, w28
        NEXT
p_included_end:

p_refill:
        stp     x29, x30, [sp, #-16]!
        ldr     x0, [x25, #HOST_REFILL]
        cbz     x0, 1f
        blr     x0
        b       2f
1:      mov     w0, wzr
2:      ldp     x29, x30, [sp], #16
        DPUSH
        mov     w20, w0
        NEXT
p_refill_end:

p_save2:
        mov     w6, w20
        ldr     w5, [x22], #4
        ldr     w4, [x22], #4
        ldr     w3, [x22], #4
        ldr     w2, [x22], #4
        ldr     w1, [x22], #4
        DPOP
        cmp     w6, #(MAXBUFFER - 1)
        b.ls    1f
        mov     w6, #(MAXBUFFER - 1)
1:      stp     x29, x30, [sp, #-16]!
        sub     sp, sp, #PATHBUF_N
        mov     x7, sp
        add     x8, x25, w5, uxtw
        mov     w9, w6
2:      cbz     w9, 3f
        ldrb    w10, [x8], #1
        strb    w10, [x7], #1
        sub     w9, w9, #1
        b       2b
3:      strb    wzr, [x7]
        mov     w0, w1
        mov     w1, w2
        mov     w2, w3
        mov     w3, w4
        mov     x4, sp
        ldr     x5, [x25, #HOST_SAVE2]
        cbz     x5, 4f
        blr     x5
        b       5f
4:      mov     w0, #-1
5:      add     sp, sp, #PATHBUF_N
        ldp     x29, x30, [sp], #16
        DPUSH
        mov     w20, w0
        NEXT
p_save2_end:

p_search_wordlist:
        mov     w6, w20
        ldr     w5, [x22], #4
        ldr     w4, [x22], #4
        DPOP
        cmp     w5, #NAME_MAX
        b.ls    1f
        mov     w5, #NAME_MAX
1:      add     x0, x25, #POCKET
        strb    w5, [x0]
        add     x1, x0, #1
        add     x2, x25, w4, uxtw
        mov     w3, w5
2:      cbz     w3, 3f
        ldrb    w7, [x2], #1
        strb    w7, [x1], #1
        sub     w3, w3, #1
        b       2b
3:      strb    wzr, [x1]
        sub     sp, sp, #64
        mov     x1, sp
        add     x2, x25, #V_CONTEXT
        mov     w0, #16
4:      ldr     w3, [x2], #4
        str     w3, [x1], #4
        subs    w0, w0, #1
        b.ne    4b
        str     w6, [x25, #V_CONTEXT]
        str     wzr, [x25, #(V_CONTEXT + 4)]
        mov     w0, #POCKET
        stp     x29, x30, [sp, #-16]!
        bl      find_counted
        ldp     x29, x30, [sp], #16
        mov     x3, sp
        add     x2, x25, #V_CONTEXT
        mov     w4, #16
5:      ldr     w5, [x3], #4
        str     w5, [x2], #4
        subs    w4, w4, #1
        b.ne    5b
        add     sp, sp, #64
        cbz     w1, 6f
        DPUSH
        mov     w20, w0
        DPUSH
        mov     w20, w1
        NEXT
6:      DPUSH
        mov     w20, wzr
        NEXT
p_search_wordlist_end:

// ----------------------------------------------------------------------
// Boot table: name, start, end, immflag
// ----------------------------------------------------------------------
        .data
        .align  3
        .macro  BT name, start, end, imm
        .quad   \name
        .quad   \start
        .quad   \end
        .word   \imm
        .word   0
        .endm

n_NOOP:         .asciz  "NOOP"
n_EXIT:         .asciz  "EXIT"
n_UNNEST:       .asciz  "UNNEST"
n_LIT:          .asciz  "LIT"
n_EXECUTE:      .asciz  "EXECUTE"
n_BRANCH:       .asciz  "BRANCH"
n_ZBRANCH:      .asciz  "?BRANCH"
n_DROP:         .asciz  "DROP"
n_DUP:          .asciz  "DUP"
n_SWAP:         .asciz  "SWAP"
n_OVER:         .asciz  "OVER"
n_ROT:          .asciz  "ROT"
n_NROT:         .asciz  "-ROT"
n_QDUP:         .asciz  "?DUP"
n_NIP:          .asciz  "NIP"
n_TUCK:         .asciz  "TUCK"
n_TOR:          .asciz  ">R"
n_RFROM:        .asciz  "R>"
n_RFETCH:       .asciz  "R@"
n_RTDROP:       .asciz  "R>DROP"
n_FETCH:        .asciz  "@"
n_STORE:        .asciz  "!"
n_PSTORE:       .asciz  "+!"
n_CFETCH:       .asciz  "C@"
n_CSTORE:       .asciz  "C!"
n_PLUS:         .asciz  "+"
n_MINUS:        .asciz  "-"
n_AND:          .asciz  "AND"
n_OR:           .asciz  "OR"
n_XOR:          .asciz  "XOR"
n_INVERT:       .asciz  "INVERT"
n_NEGATE:       .asciz  "NEGATE"
n_1PLUS:        .asciz  "1+"
n_1MINUS:       .asciz  "1-"
n_2STAR:        .asciz  "2*"
n_2SLASH:       .asciz  "2/"
n_LSHIFT:       .asciz  "LSHIFT"
n_RSHIFT:       .asciz  "RSHIFT"
n_STAR:         .asciz  "*"
n_SLASH:        .asciz  "/"
n_MOD:          .asciz  "MOD"
n_0EQ:          .asciz  "0="
n_0LT:          .asciz  "0<"
n_0GT:          .asciz  "0>"
n_EQ:           .asciz  "="
n_LT:           .asciz  "<"
n_GT:           .asciz  ">"
n_NE:           .asciz  "<>"
n_ULT:          .asciz  "U<"
n_CELLPLUS:     .asciz  "CELL+"
n_CELLS:        .asciz  "CELLS"
n_RELABS:       .asciz  "REL>ABS"
n_ABSREL:       .asciz  "ABS>REL"
n_SPAT:         .asciz  "SP@"
n_SPSTORE:      .asciz  "SP!"
n_RPAT:         .asciz  "RP@"
n_RPSTORE:      .asciz  "RP!"
n_DEPTH:        .asciz  "DEPTH"
n_EMIT:         .asciz  "EMIT"
n_KEY:          .asciz  "KEY"
n_HERE:         .asciz  "HERE"
n_ALLOT:        .asciz  "ALLOT"
n_COMMA:        .asciz  ","
n_CCOMMA:       .asciz  "C,"
n_STATE:        .asciz  "STATE"
n_BASE:         .asciz  "BASE"
n_TOIN:         .asciz  ">IN"
n_DP:           .asciz  "DP"
n_SDP:          .asciz  "SDP"
n_LASTV:        .asciz  "LAST"
n_COUNT:        .asciz  "COUNT"
n_CR:           .asciz  "CR"
n_ON:           .asciz  "ON"
n_OFF:          .asciz  "OFF"
n_DOCOL:        .asciz  "DOCOL"
n_DOVAR:        .asciz  "DOVAR"
n_DOCON:        .asciz  "DOCON"
n_DODEFER:      .asciz  "DODEFER"
n_RETC:         .asciz  "RETC"
n_FILL:         .asciz  "FILL"
n_CMOVE:        .asciz  "CMOVE"
n_UMSTAR:       .asciz  "UM*"
n_PICK:         .asciz  "PICK"
n_PDO:          .asciz  "(DO)"
n_PLOOP:        .asciz  "(LOOP)"
n_I:            .asciz  "I"
n_UNLOOP:       .asciz  "UNLOOP"
n_SYSHERE:      .asciz  "SYS-HERE"
n_SYSALLOT:     .asciz  "SYS-ALLOT"
n_CURRENT:      .asciz  "CURRENT"
n_CONTEXT:      .asciz  "CONTEXT"
n_FORTHWID:     .asciz  "FORTH-WORDLIST"
n_TYPE:         .asciz  "TYPE"
n_SOURCE:       .asciz  "SOURCE"
n_PARSE:        .asciz  "PARSE"
n_COLON:        .asciz  ":"
n_SEMI:         .asciz  ";"
n_LBR:          .asciz  "["
n_RBR:          .asciz  "]"
n_IMM:          .asciz  "IMMEDIATE"
n_CREATE:       .asciz  "CREATE"
n_VAR:          .asciz  "VARIABLE"
n_CONST:        .asciz  "CONSTANT"
n_WORD:         .asciz  "WORD"
n_FIND:         .asciz  "FIND"
n_COMPILEC:     .asciz  "COMPILE,"
n_IF:           .asciz  "IF"
n_THEN:         .asciz  "THEN"
n_ELSE:         .asciz  "ELSE"
n_BEGIN:        .asciz  "BEGIN"
n_UNTIL:        .asciz  "UNTIL"
n_AGAIN:        .asciz  "AGAIN"
n_WHILE:        .asciz  "WHILE"
n_REPEAT:       .asciz  "REPEAT"
n_DO:           .asciz  "DO"
n_LOOP:         .asciz  "LOOP"
n_PAREN:        .asciz  "("
n_BSLASH:       .asciz  "\\"
n_DOT:          .asciz  "."
n_WORDS:        .asciz  "WORDS"
n_MAX:          .asciz  "MAX"
n_MIN:          .asciz  "MIN"
n_2DUP:         .asciz  "2DUP"
n_2DROP:        .asciz  "2DROP"
n_2SWAP:        .asciz  "2SWAP"
n_WF:           .asciz  "W@"
n_WS:           .asciz  "W!"
n_HASH:         .asciz  "#HASH"
n_NUMBER:       .asciz  "(NUMBER)"
n_DOES:         .asciz  "(DOES)"
n_INCLUDED:     .asciz  "(INCLUDED)"
n_REFILL:       .asciz  "REFILL"
n_SAVE2:        .asciz  "SAVE2"
n_SWL:          .asciz  "SEARCH-WORDLIST"

        .align  3
boot_tab:
        BT      n_NOOP, p_noop, p_noop_end, 0
        BT      n_EXIT, p_exit, p_exit_end, 0
        BT      n_UNNEST, p_exit, p_exit_end, 0
        BT      n_LIT, p_lit, p_lit_end, 0
        BT      n_EXECUTE, p_execute, p_execute_end, 0
        BT      n_BRANCH, p_branch, p_branch_end, 0
        BT      n_ZBRANCH, p_zbranch, p_zbranch_end, 0
        BT      n_DROP, p_drop, p_drop_end, 0
        BT      n_DUP, p_dup, p_dup_end, 0
        BT      n_SWAP, p_swap, p_swap_end, 0
        BT      n_OVER, p_over, p_over_end, 0
        BT      n_ROT, p_rot, p_rot_end, 0
        BT      n_NROT, p_nrot, p_nrot_end, 0
        BT      n_QDUP, p_qdup, p_qdup_end, 0
        BT      n_NIP, p_nip, p_nip_end, 0
        BT      n_TUCK, p_tuck, p_tuck_end, 0
        BT      n_TOR, p_tor, p_tor_end, 0
        BT      n_RFROM, p_rfrom, p_rfrom_end, 0
        BT      n_RFETCH, p_rfetch, p_rfetch_end, 0
        BT      n_RTDROP, p_rtdrop, p_rtdrop_end, 0
        BT      n_FETCH, p_fetch, p_fetch_end, 0
        BT      n_STORE, p_store, p_store_end, 0
        BT      n_PSTORE, p_plusstore, p_plusstore_end, 0
        BT      n_CFETCH, p_cfetch, p_cfetch_end, 0
        BT      n_CSTORE, p_cstore, p_cstore_end, 0
        BT      n_PLUS, p_plus, p_plus_end, 0
        BT      n_MINUS, p_minus, p_minus_end, 0
        BT      n_AND, p_and, p_and_end, 0
        BT      n_OR, p_or, p_or_end, 0
        BT      n_XOR, p_xor, p_xor_end, 0
        BT      n_INVERT, p_invert, p_invert_end, 0
        BT      n_NEGATE, p_negate, p_negate_end, 0
        BT      n_1PLUS, p_oneplus, p_oneplus_end, 0
        BT      n_1MINUS, p_oneminus, p_oneminus_end, 0
        BT      n_2STAR, p_twostar, p_twostar_end, 0
        BT      n_2SLASH, p_twoslash, p_twoslash_end, 0
        BT      n_LSHIFT, p_lshift, p_lshift_end, 0
        BT      n_RSHIFT, p_rshift, p_rshift_end, 0
        BT      n_STAR, p_star, p_star_end, 0
        BT      n_SLASH, p_slash, p_slash_end, 0
        BT      n_MOD, p_mod, p_mod_end, 0
        BT      n_0EQ, p_zneq, p_zneq_end, 0
        BT      n_0LT, p_zlt, p_zlt_end, 0
        BT      n_0GT, p_zgt, p_zgt_end, 0
        BT      n_EQ, p_eq, p_eq_end, 0
        BT      n_LT, p_lt, p_lt_end, 0
        BT      n_GT, p_gt, p_gt_end, 0
        BT      n_NE, p_ne, p_ne_end, 0
        BT      n_ULT, p_ult, p_ult_end, 0
        BT      n_CELLPLUS, p_cellplus, p_cellplus_end, 0
        BT      n_CELLS, p_cells, p_cells_end, 0
        BT      n_RELABS, p_relabs, p_relabs_end, 0
        BT      n_ABSREL, p_absrel, p_absrel_end, 0
        BT      n_SPAT, p_spfetch, p_spfetch_end, 0
        BT      n_SPSTORE, p_spstore, p_spstore_end, 0
        BT      n_RPAT, p_rpfetch, p_rpfetch_end, 0
        BT      n_RPSTORE, p_rpstore, p_rpstore_end, 0
        BT      n_DEPTH, p_depth, p_depth_end, 0
        BT      n_EMIT, p_emit, p_emit_end, 0
        BT      n_KEY, p_key, p_key_end, 0
        BT      n_HERE, p_here, p_here_end, 0
        BT      n_ALLOT, p_allot, p_allot_end, 0
        BT      n_COMMA, p_comma, p_comma_end, 0
        BT      n_CCOMMA, p_ccomma, p_ccomma_end, 0
        BT      n_STATE, p_state, p_state_end, 0
        BT      n_BASE, p_base, p_base_end, 0
        BT      n_TOIN, p_tin, p_tin_end, 0
        BT      n_DP, p_dp, p_dp_end, 0
        BT      n_SDP, p_sdp, p_sdp_end, 0
        BT      n_LASTV, p_last, p_last_end, 0
        BT      n_COUNT, p_count, p_count_end, 0
        BT      n_CR, p_cr, p_cr_end, 0
        BT      n_ON, p_on, p_on_end, 0
        BT      n_OFF, p_off, p_off_end, 0
        BT      n_DOCOL, p_docol, p_docol_end, 0
        BT      n_DOVAR, p_dovar, p_dovar_end, 0
        BT      n_DOCON, p_docon, p_docon_end, 0
        BT      n_DODEFER, p_dodefer, p_dodefer_end, 0
        BT      n_RETC, p_retc, p_retc_end, 0
        BT      n_FILL, p_fill, p_fill_end, 0
        BT      n_CMOVE, p_cmove, p_cmove_end, 0
        BT      n_UMSTAR, p_umstar, p_umstar_end, 0
        BT      n_PICK, p_pick, p_pick_end, 0
        BT      n_PDO, p_ido, p_ido_end, 0
        BT      n_PLOOP, p_iloop, p_iloop_end, 0
        BT      n_I, p_i, p_i_end, 0
        BT      n_UNLOOP, p_unloop, p_unloop_end, 0
        BT      n_SYSHERE, p_syshere, p_syshere_end, 0
        BT      n_SYSALLOT, p_sysallot, p_sysallot_end, 0
        BT      n_CURRENT, p_current, p_current_end, 0
        BT      n_CONTEXT, p_context, p_context_end, 0
        BT      n_FORTHWID, p_forthwid, p_forthwid_end, 0
        BT      n_TYPE, p_type, p_type_end, 0
        BT      n_SOURCE, p_source, p_source_end, 0
        BT      n_PARSE, p_parse, p_parse_end, 0
        BT      n_COLON, p_colon, p_colon_end, 0
        BT      n_SEMI, p_semi, p_semi_end, 1
        BT      n_LBR, p_lbracket, p_lbracket_end, 1
        BT      n_RBR, p_rbracket, p_rbracket_end, 0
        BT      n_IMM, p_immediate, p_immediate_end, 0
        BT      n_CREATE, p_create, p_create_end, 0
        BT      n_VAR, p_variable, p_variable_end, 0
        BT      n_CONST, p_constant, p_constant_end, 0
        BT      n_WORD, p_word, p_word_end, 0
        BT      n_FIND, p_find, p_find_end, 0
        BT      n_COMPILEC, p_compile_comma, p_compile_comma_end, 0
        BT      n_IF, p_if, p_if_end, 1
        BT      n_THEN, p_then, p_then_end, 1
        BT      n_ELSE, p_else, p_else_end, 1
        BT      n_BEGIN, p_begin, p_begin_end, 1
        BT      n_UNTIL, p_until, p_until_end, 1
        BT      n_AGAIN, p_again, p_again_end, 1
        BT      n_WHILE, p_while, p_while_end, 1
        BT      n_REPEAT, p_repeat, p_repeat_end, 1
        BT      n_DO, p_do, p_do_end, 1
        BT      n_LOOP, p_loop, p_loop_end, 1
        BT      n_PAREN, p_paren, p_paren_end, 1
        BT      n_BSLASH, p_backslash, p_backslash_end, 1
        BT      n_DOT, p_dot, p_dot_end, 0
        BT      n_WORDS, p_words, p_words_end, 0
        BT      n_MAX, p_max, p_max_end, 0
        BT      n_MIN, p_min, p_min_end, 0
        BT      n_2DUP, p_twodup, p_twodup_end, 0
        BT      n_2DROP, p_twodrop, p_twodrop_end, 0
        BT      n_2SWAP, p_twoswap, p_twoswap_end, 0
        BT      n_WF, p_wfetch, p_wfetch_end, 0
        BT      n_WS, p_wstore, p_wstore_end, 0
        BT      n_HASH, p_hash, p_hash_end, 0
        BT      n_NUMBER, p_number, p_number_end, 0
        BT      n_DOES, p_pdoes, p_pdoes_end, 0
        BT      n_INCLUDED, p_included, p_included_end, 0
        BT      n_REFILL, p_refill, p_refill_end, 0
        BT      n_SAVE2, p_save2, p_save2_end, 0
        BT      n_SWL, p_search_wordlist, p_search_wordlist_end, 0
        .quad   0

        .text
        .align  4
kernel_fth:
        .incbin "kernel.fth"
kernel_fth_end:
        .byte   0
