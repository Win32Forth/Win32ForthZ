\ TKERNEL.FTH — ARM64 target kernel for the Win32ForthZ metacompiler
\ Public domain. Lineage: Win32Forth Fkernel.f (McKewan / Zimmer).
\ Original Fkernel.f is x86 and is not loaded. Produces build/tkernel.img.
\
\ System area 0..0xFFF matches the host kernel offsets so the MAP_JIT
\ loader can plant HOST_EMIT/KEY/RETC and stacks at known cells.
\   0x00 ORIG (&ORIGIN)     0x04 MAGIC (&MAGIC)
\   0x08 APPSIZE (&APP-SIZE)  0x0C AACTUAL (&APP-ACTUAL)
\   0x10 SYSSIZE (&SYS-SIZE)  0x14 SACTUAL (&SYS-ACTUAL)
\   0x18 SSEPARATION (&SYS-SEPARATION)  0x1C ENTRY (&ENTRY)
\   0x80 HOST_EMIT  0x88 HOST_KEY  0x90 HOST_KEYQ  0x98 HOST_RETC
\   0xA0 HOST_INCLUDED  0xA8 HOST_SAVE2  0xB0 HOST_REFILL  0xB8 HOST_CLOSE
\   0xC0 xt of (DODOES-GO)
\   0xC8 WARM  0xD0 (EVAL-LINE)  0xD8 BYE  0xE0 HOST_APPSAVE
\   0xE8 console x  0xEC y  0xF0 cols  0xF4 rows  (loader writes these)
\   0x100 DP  0x104 SDP  0x108 >IN  0x10C STATE  0x110 BASE
\   0x11C CURRENT  0x120 CONTEXT (16 cells)  0x160 SOURCE-A  0x164 SOURCE-L
\   0x168 DOUBLE?  0x16C DOUBLE-HI  0x170 OP  0x174 VOC-LINK
\   0x184 SP0  0x188 RP0  0x18C LP
\   0x200 POCKET  0x320 TIB
\ CODE starts at 0x1000.

DECIMAL

\ Boot literals at origin 0
0 ,                 \ ORIG
26350037 ,          \ MAGIC#
APPSIZE ,
0 ,                 \ AACTUAL
SYSSIZE ,
0 ,                 \ SACTUAL
SSEPARATION ,
0 ,                 \ ENTRY

4096 HERE-T ORIGIN - - ALLOT-T

\ -------------------- Runtime --------------------

LABEL DOCOL
        SUB     X0 , X19 , X25
        STR     W0 , -4 [X23] !
        ADD     X19 , X21 , # 4
        NEXT
        END-CODE

LABEL DOVAR
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        ADD     W20 , W0 , # 4
        NEXT
        END-CODE

LABEL DOCON
        STR     W20 , -4 [X22] !
        LDR     W20 , 4 [X21]
        NEXT
        END-CODE

\ CONTEXT is at origin+0x120 = 288. voc-address = CFA + 3 cells.
LABEL DOVOC
        SUB     X0 , X21 , X25
        ADD     W0 , W0 , # 12
        STR     W0 , 288 [X25]
        NEXT
        END-CODE

\ Body cell is an xt. Same path as EXECUTE, TOS unchanged.
LABEL DODEFER
        LDR     W0 , 4 [X21]
        ADD     X21 , X25 , W0 , UXTW
        LDR     W0 , [X21]
        ADD     X1 , X27 , W0 , UXTW
        BR      X1
        END-CODE

\ CFA of a DOES> word holds this LABEL. Push PFA and CFA, then
\ EXECUTE the colon (DODOES-GO) whose xt lives at origin 0xC0.
LABEL DODOES
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        ADD     W20 , W0 , # 4
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        MOV     W20 , W0
        LDR     W0 , 192 [X25]
        ADD     X21 , X25 , W0 , UXTW
        LDR     W0 , [X21]
        ADD     X1 , X27 , W0 , UXTW
        BR      X1
        END-CODE

\ W = LOCAL n CFA. PFA cell is the signed offset from LP.
LABEL LOCAL@
        STR     W20 , -4 [X22] !
        LDR     W0 , 4 [X21]
        LDR     W1 , 396 [X25]
        ADD     W1 , W1 , W0
        ADD     X0 , X25 , W1 , UXTW
        LDR     W20 , [X0]
        NEXT
        END-CODE

\ W = address of the LOCAL! cell in LOCAL n (offset is the previous cell).
LABEL LOCAL!
        SUB     X0 , X21 , # 4
        LDR     W0 , [X0]
        LDR     W1 , 396 [X25]
        ADD     W1 , W1 , W0
        ADD     X0 , X25 , W1 , UXTW
        STR     W20 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

\ W = address of the LOCAL+! cell (offset is two cells back).
LABEL LOCAL+!
        SUB     X0 , X21 , # 8
        LDR     W0 , [X0]
        LDR     W1 , 396 [X25]
        ADD     W1 , W1 , W0
        ADD     X0 , X25 , W1 , UXTW
        LDR     W2 , [X0]
        ADD     W2 , W2 , W20
        STR     W2 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

\ Class runtimes. CFA cells hold the code offset. DOCLASS / DO|CLASS match
\ DODOES so :Class and |Class are not every DOES> word. OP is origin+368.
\ Ivar layout: CFA, offset, store-runtime, plus-runtime.
\ Method node: link, hash, m0cfa, m1cfa, #locals, #args, pad, pad, body.

LABEL DOOBJ
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        ADD     W20 , W0 , # 8
        NEXT
        END-CODE

LABEL DOCLASS
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        ADD     W20 , W0 , # 4
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        MOV     W20 , W0
        LDR     W0 , 192 [X25]
        ADD     X21 , X25 , W0 , UXTW
        LDR     W0 , [X21]
        ADD     X1 , X27 , W0 , UXTW
        BR      X1
        END-CODE

LABEL DO|CLASS
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        ADD     W20 , W0 , # 4
        STR     W20 , -4 [X22] !
        SUB     X0 , X21 , X25
        MOV     W20 , W0
        LDR     W0 , 192 [X25]
        ADD     X21 , X25 , W0 , UXTW
        LDR     W0 , [X21]
        ADD     X1 , X27 , W0 , UXTW
        BR      X1
        END-CODE

LABEL (&IV)
        STR     W20 , -4 [X22] !
        LDR     W0 , 4 [X21]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        MOV     W20 , W0
        NEXT
        END-CODE

LABEL (IV@)
        STR     W20 , -4 [X22] !
        LDR     W0 , 4 [X21]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDR     W20 , [X0]
        NEXT
        END-CODE

LABEL (IV!)
        SUB     X1 , X21 , # 4
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        STR     W20 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

LABEL (IV+!)
        SUB     X1 , X21 , # 8
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDR     W2 , [X0]
        ADD     W2 , W2 , W20
        STR     W2 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

LABEL (IVC@)
        STR     W20 , -4 [X22] !
        LDR     W0 , 4 [X21]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDRB    W20 , [X0]
        NEXT
        END-CODE

LABEL (IVC!)
        SUB     X1 , X21 , # 4
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        STRB    W20 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

LABEL (IVC+!)
        SUB     X1 , X21 , # 8
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDRB    W2 , [X0]
        ADD     W2 , W2 , W20
        STRB    W2 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

LABEL (IVW@)
        STR     W20 , -4 [X22] !
        LDR     W0 , 4 [X21]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDRB    W2 , [X0]
        ADD     X0 , X0 , # 1
        LDRB    W3 , [X0]
        LSL     W3 , W3 , # 8
        ORR     W20 , W2 , W3
        NEXT
        END-CODE

LABEL (IVW!)
        SUB     X1 , X21 , # 4
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        STRB    W20 , [X0]
        ADD     X0 , X0 , # 1
        LSR     W2 , W20 , # 8
        STRB    W2 , [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

LABEL (IVW+!)
        SUB     X1 , X21 , # 8
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDRB    W2 , [X0]
        ADD     X1 , X0 , # 1
        LDRB    W3 , [X1]
        LSL     W3 , W3 , # 8
        ORR     W2 , W2 , W3
        ADD     W2 , W2 , W20
        STRB    W2 , [X0]
        LSR     W3 , W2 , # 8
        STRB    W3 , [X1]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

\ Doubles match Fkernel: cell+0 is high, cell+4 is low. TOS is high.
LABEL (IVD@)
        STR     W20 , -4 [X22] !
        LDR     W0 , 4 [X21]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDR     W2 , 4 [X0]
        STR     W2 , -4 [X22] !
        LDR     W20 , [X0]
        NEXT
        END-CODE

LABEL (IVD!)
        SUB     X1 , X21 , # 4
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        STR     W20 , [X0]
        LDR     W20 , [X22] , # 4
        STR     W20 , 4 [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

LABEL (IVD+!)
        SUB     X1 , X21 , # 8
        LDR     W0 , [X1]
        LDR     W1 , 368 [X25]
        ADD     W0 , W0 , W1
        ADD     X0 , X25 , W0 , UXTW
        LDR     W4 , [X22] , # 4
        LDR     W2 , 4 [X0]
        ADD     W2 , W2 , W4
        CMP     W2 , W4
        MOV     W5 , # 0
        B.CS    @@1
        MOV     W5 , # 1
@@1:    LDR     W3 , [X0]
        ADD     W3 , W3 , W20
        ADD     W3 , W3 , W5
        STR     W3 , [X0]
        STR     W2 , 4 [X0]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

\ W is the m0cfa cell. Save IP, OP, LP. Object is TOS.
LABEL M0CFA
        SUB     X0 , X19 , X25
        STR     W0 , -4 [X23] !
        LDR     W0 , 368 [X25]
        STR     W0 , -4 [X23] !
        LDR     W0 , 396 [X25]
        STR     W0 , -4 [X23] !
        SUB     X0 , X23 , X25
        STR     W0 , 396 [X25]
        SUB     X0 , X21 , X25
        ADD     W0 , W0 , # 8
        ADD     X19 , X25 , W0 , UXTW
        STR     W20 , 368 [X25]
        LDR     W20 , [X22] , # 4
        LDRB    W0 , [X19] , # 1
        LDRB    W1 , [X19] , # 1
        ADD     X19 , X19 , # 2
        LSL     W0 , W0 , # 2
        SUB     X23 , X23 , X0
        CBZ     W1 , @@2
@@1:    STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        SUB     W1 , W1 , # 1
        CBNZ    W1 , @@1
@@2:    NEXT
        END-CODE

\ W is the m1cfa cell. Inline offset is at IP.
\ Fkernel adds that offset to the current OP. It does not pop TOS.
LABEL M1CFA
        LDR     W2 , [X19] , # 4
        SUB     X0 , X19 , X25
        STR     W0 , -4 [X23] !
        LDR     W0 , 368 [X25]
        STR     W0 , -4 [X23] !
        LDR     W0 , 396 [X25]
        STR     W0 , -4 [X23] !
        SUB     X0 , X23 , X25
        STR     W0 , 396 [X25]
        SUB     X0 , X21 , X25
        ADD     W0 , W0 , # 4
        ADD     X19 , X25 , W0 , UXTW
        LDR     W0 , 368 [X25]
        ADD     W0 , W0 , W2
        STR     W0 , 368 [X25]
        LDRB    W0 , [X19] , # 1
        LDRB    W1 , [X19] , # 1
        ADD     X19 , X19 , # 2
        LSL     W0 , W0 , # 2
        SUB     X23 , X23 , X0
        CBZ     W1 , @@2
@@1:    STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        SUB     W1 , W1 , # 1
        CBNZ    W1 , @@1
@@2:    NEXT
        END-CODE

CODE UNNESTM
        LDR     W0 , 396 [X25]
        ADD     X23 , X25 , W0 , UXTW
        LDR     W0 , [X23] , # 4
        STR     W0 , 396 [X25]
        LDR     W0 , [X23] , # 4
        STR     W0 , 368 [X25]
        LDR     W0 , [X23] , # 4
        ADD     X19 , X25 , W0 , UXTW
        NEXT
        END-CODE

256 CONSTANT DP
260 CONSTANT SDP
264 CONSTANT >IN
268 CONSTANT STATE
272 CONSTANT BASE
284 CONSTANT CURRENT
288 CONSTANT CONTEXT
352 CONSTANT SOURCE-A
356 CONSTANT SOURCE-L
360 CONSTANT DOUBLE?
364 CONSTANT DOUBLE-HI
368 CONSTANT OP
372 CONSTANT VOC-LINK
388 CONSTANT SP0
392 CONSTANT RP0
396 CONSTANT LP
512 CONSTANT POCKET
800 CONSTANT TIB

4 CONSTANT CELL
32 CONSTANT BL
0 CONSTANT FALSE
-1 CONSTANT TRUE

ASSEMBLER DOVOC META RESOLVES <VOCABULARY>
VOCABULARY FORTH
' FORTH >BODY 2 CELLS + CONSTANT FORTH-WORDLIST
ASSEMBLER DODOES META CONSTANT (DODOES)
ASSEMBLER LOCAL@ META CONSTANT (LOCAL@)
ASSEMBLER LOCAL! META CONSTANT (LOCAL!)
ASSEMBLER LOCAL+! META CONSTANT (LOCAL+!)
ASSEMBLER DOOBJ META CONSTANT DOOBJ
ASSEMBLER DOCLASS META CONSTANT (DOCLASS)
ASSEMBLER DO|CLASS META CONSTANT (DO|CLASS)
ASSEMBLER (&IV) META CONSTANT (&IV)
ASSEMBLER (IV@) META CONSTANT (IV@)
ASSEMBLER (IV!) META CONSTANT (IV!)
ASSEMBLER (IV+!) META CONSTANT (IV+!)
ASSEMBLER (IVC@) META CONSTANT (IVC@)
ASSEMBLER (IVC!) META CONSTANT (IVC!)
ASSEMBLER (IVC+!) META CONSTANT (IVC+!)
ASSEMBLER (IVW@) META CONSTANT (IVW@)
ASSEMBLER (IVW!) META CONSTANT (IVW!)
ASSEMBLER (IVW+!) META CONSTANT (IVW+!)
ASSEMBLER (IVD@) META CONSTANT (IVD@)
ASSEMBLER (IVD!) META CONSTANT (IVD!)
ASSEMBLER (IVD+!) META CONSTANT (IVD+!)
ASSEMBLER M0CFA META CONSTANT M0CFA
ASSEMBLER M1CFA META CONSTANT M1CFA

CODE UNNEST
        LDR     W0 , [X23] , # 4
        ADD     X19 , X25 , W0 , UXTW
        NEXT
        END-CODE

CODE EXIT
        LDR     W0 , [X23] , # 4
        ADD     X19 , X25 , W0 , UXTW
        NEXT
        END-CODE

CODE LIT
        STR     W20 , -4 [X22] !
        LDR     W20 , [X19] , # 4
        NEXT
        END-CODE

\ Inline operand of the colon word that called us. Fkernel @(IP)
\ reads the return address, not the interpreter IP. A colon R>
\ would see this word's own return instead of that operand.
CODE @(IP)
        STR     W20 , -4 [X22] !
        LDR     W0 , [X23]
        ADD     X1 , X25 , W0 , UXTW
        LDR     W20 , [X1]
        ADD     W0 , W0 , # 4
        STR     W0 , [X23]
        NEXT
        END-CODE

CODE EXECUTE
        MOV     W0 , W20
        LDR     W20 , [X22] , # 4
        ADD     X21 , X25 , W0 , UXTW
        LDR     W0 , [X21]
        ADD     X1 , X27 , W0 , UXTW
        BR      X1
        END-CODE

CODE NOOP
        NEXT
        END-CODE

CODE BYE
        LDR     X1 , 152 [X25]
        BR      X1
        END-CODE

CODE EMIT
        LDR     X1 , 128 [X25]
        CBZ     X1 , @@1
        MOV     W0 , W20
        BLR     X1
@@1:    LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE KEY
        STR     W20 , -4 [X22] !
        LDR     X1 , 136 [X25]
        CBZ     X1 , @@1
        BLR     X1
        MOV     W20 , W0
        NEXT
@@1:    MOV     W20 , # -1
        NEXT
        END-CODE

\ Path copy on the CPU stack (PATHBUF_N=272), then C fopen.
\ ADD Xn, SP, #0 copies SP; MOV Xn, SP encodes XZR in logical ORR.
CODE (OPEN-INC)
        MOV     W2 , W20
        LDR     W1 , [X22] , # 4
        CMP     W2 , # 259
        B.LS    @@1
        MOV     W2 , # 259
@@1:    STP     X29 , X30 , -16 [SP] !
        SUB     SP , SP , # 272
        ADD     X3 , SP , # 0
        ADD     X4 , X25 , W1 , UXTW
        MOV     W5 , W2
@@2:    CBZ     W5 , @@3
        LDRB    W6 , [X4] , # 1
        STRB    W6 , [X3] , # 1
        SUB     W5 , W5 , # 1
        B       @@2
@@3:    STRB    WZR , [X3]
        ADD     X0 , SP , # 0
        LDR     X1 , 160 [X25]
        CBZ     X1 , @@4
        BLR     X1
        B       @@5
@@4:    MOV     W0 , # 0
@@5:    MOV     W20 , W0
        ADD     SP , SP , # 272
        LDP     X29 , X30 , [SP] , # 16
        NEXT
        END-CODE

CODE REFILL
        STR     W20 , -4 [X22] !
        LDR     X1 , 176 [X25]
        CBZ     X1 , @@1
        BLR     X1
        MOV     W20 , W0
        NEXT
@@1:    MOV     W20 , # 0
        NEXT
        END-CODE

CODE (CLOSE-INC)
        LDR     X1 , 184 [X25]
        CBZ     X1 , @@1
        BLR     X1
@@1:    NEXT
        END-CODE

\ ( haddr hlen daddr dlen addr u -- ior )
\ Same picture as host p_save2. The cell under haddr stays put: it is the
\ previous TOS, and DEPTH does not count the register. x20 is not needed
\ across the BLR. 168 is HOST_SAVE2. Path cap 259 leaves a null in the
\ 272-byte CPU-stack buffer. MOV Xn, SP is not used (encodes XZR).
CODE SAVE2
        MOV     W6 , W20
        LDR     W5 , [X22] , # 4
        LDR     W4 , [X22] , # 4
        LDR     W3 , [X22] , # 4
        LDR     W2 , [X22] , # 4
        LDR     W1 , [X22] , # 4
        CMP     W6 , # 259
        B.LS    @@1
        MOV     W6 , # 259
@@1:    STP     X29 , X30 , -16 [SP] !
        SUB     SP , SP , # 272
        ADD     X7 , SP , # 0
        ADD     X8 , X25 , W5 , UXTW
        MOV     W9 , W6
@@2:    CBZ     W9 , @@3
        LDRB    W10 , [X8] , # 1
        STRB    W10 , [X7] , # 1
        SUB     W9 , W9 , # 1
        B       @@2
@@3:    STRB    WZR , [X7]
        MOV     W0 , W1
        MOV     W1 , W2
        MOV     W2 , W3
        MOV     W3 , W4
        ADD     X4 , SP , # 0
        LDR     X5 , 168 [X25]
        CBZ     X5 , @@4
        BLR     X5
        B       @@5
@@4:    MOV     W0 , # -1
@@5:    ADD     SP , SP , # 272
        LDP     X29 , X30 , [SP] , # 16
        MOV     W20 , W0
        NEXT
        END-CODE

\ ( addr u -- ior )  Build a double-clickable .app around this dictionary.
\ 224 is HOST_APPSAVE. Path cap 1023 leaves a null in the 1024-byte buffer.
CODE (APPSAVE)
        MOV     W6 , W20
        LDR     W5 , [X22] , # 4
        CMP     W6 , # 1023
        B.LS    @@1
        MOV     W6 , # 1023
@@1:    STP     X29 , X30 , -16 [SP] !
        SUB     SP , SP , # 1024
        ADD     X7 , SP , # 0
        ADD     X8 , X25 , W5 , UXTW
        MOV     W9 , W6
@@2:    CBZ     W9 , @@3
        LDRB    W10 , [X8] , # 1
        STRB    W10 , [X7] , # 1
        SUB     W9 , W9 , # 1
        B       @@2
@@3:    STRB    WZR , [X7]
        ADD     X0 , SP , # 0
        LDR     X5 , 224 [X25]
        CBZ     X5 , @@4
        BLR     X5
        B       @@5
@@4:    MOV     W0 , # -1
@@5:    ADD     SP , SP , # 1024
        LDP     X29 , X30 , [SP] , # 16
        MOV     W20 , W0
        NEXT
        END-CODE

\ -------------------- Branching & looping --------------------

CODE BRANCH
        LDR     W0 , [X19]
        ADD     X19 , X19 , W0 , SXTW
        NEXT
        END-CODE

CODE ?BRANCH
        LDR     W0 , [X19]
        ADD     X1 , X19 , # 4
        ADD     X2 , X19 , W0 , SXTW
        CMP     W20 , # 0
        CSEL    X19 , X2 , X1 , EQ
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE (DO)
        LDR     W0 , [X19]
        SUB     X1 , X19 , X25
        ADD     X1 , X1 , W0 , SXTW
        ADD     X19 , X19 , # 4
        LDR     W2 , [X22] , # 4
        STR     W1 , -4 [X23] !
        STR     W2 , -4 [X23] !
        STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE (?DO)
        LDR     W0 , [X19]
        SUB     X1 , X19 , X25
        ADD     X1 , X1 , W0 , SXTW
        ADD     X19 , X19 , # 4
        LDR     W2 , [X22] , # 4
        CMP     W20 , W2
        B.EQ    @@1
        STR     W1 , -4 [X23] !
        STR     W2 , -4 [X23] !
        STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        NEXT
@@1:    ADD     X19 , X25 , W1 , UXTW
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE (LOOP)
        LDR     W0 , [X23]
        ADD     W0 , W0 , # 1
        STR     W0 , [X23]
        LDR     W1 , 4 [X23]
        CMP     W0 , W1
        B.EQ    @@1
        LDR     W0 , [X19]
        ADD     X19 , X19 , W0 , SXTW
        NEXT
@@1:    ADD     X23 , X23 , # 12
        ADD     X19 , X19 , # 4
        NEXT
        END-CODE

CODE (+LOOP)
        LDR     W1 , [X23]
        MOV     W3 , W20
        ADD     W2 , W1 , W20
        STR     W2 , [X23]
        LDR     W20 , [X22] , # 4
        LDR     W4 , 4 [X23]
        CMP     W3 , # 0
        B.LT    @@1
        CMP     W2 , W4
        B.GE    @@3
        B       @@2
@@1:    CMP     W2 , W4
        B.LE    @@3
@@2:    LDR     W0 , [X19]
        ADD     X19 , X19 , W0 , SXTW
        NEXT
@@3:    ADD     X23 , X23 , # 12
        ADD     X19 , X19 , # 4
        NEXT
        END-CODE

CODE UNLOOP
        ADD     X23 , X23 , # 12
        NEXT
        END-CODE

CODE I
        STR     W20 , -4 [X22] !
        LDR     W20 , [X23]
        NEXT
        END-CODE

CODE LEAVE
        LDR     W0 , 8 [X23]
        ADD     X23 , X23 , # 12
        ADD     X19 , X25 , W0 , UXTW
        NEXT
        END-CODE

\ -------------------- Stack --------------------

CODE DROP
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE DUP
        STR     W20 , -4 [X22] !
        NEXT
        END-CODE

CODE SWAP
        LDR     W0 , [X22]
        STR     W20 , [X22]
        MOV     W20 , W0
        NEXT
        END-CODE

CODE OVER
        STR     W20 , -4 [X22] !
        LDR     W20 , 4 [X22]
        NEXT
        END-CODE

CODE ROT
        LDR     W0 , 4 [X22]
        LDR     W1 , [X22]
        STR     W20 , [X22]
        STR     W1 , 4 [X22]
        MOV     W20 , W0
        NEXT
        END-CODE

CODE -ROT
        LDR     W0 , [X22]
        LDR     W1 , 4 [X22]
        STR     W20 , 4 [X22]
        STR     W1 , [X22]
        MOV     W20 , W0
        NEXT
        END-CODE

CODE ?DUP
        CBZ     W20 , @@1
        STR     W20 , -4 [X22] !
@@1:    NEXT
        END-CODE

CODE NIP
        ADD     X22 , X22 , # 4
        NEXT
        END-CODE

CODE TUCK
        LDR     W0 , [X22]
        STR     W20 , [X22]
        STR     W0 , -4 [X22] !
        NEXT
        END-CODE

CODE >R
        STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE R>
        STR     W20 , -4 [X22] !
        LDR     W20 , [X23] , # 4
        NEXT
        END-CODE

CODE R@
        STR     W20 , -4 [X22] !
        LDR     W20 , [X23]
        NEXT
        END-CODE

CODE SP@
        STR     W20 , -4 [X22] !
        SUB     X0 , X22 , X25
        MOV     W20 , W0
        NEXT
        END-CODE

CODE SP!
        ADD     X22 , X25 , W20 , UXTW
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE RP@
        STR     W20 , -4 [X22] !
        SUB     X0 , X23 , X25
        MOV     W20 , W0
        NEXT
        END-CODE

CODE RP!
        ADD     X23 , X25 , W20 , UXTW
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE IP!
        ADD     X19 , X25 , W20 , UXTW
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

\ Following 4 bytes: #uninit, #args, pad, pad. Locals live on RP.
\ LP is origin-relative and points at the saved previous LP.
CODE INIT-LOCALS
        LDRB    W0 , [X19] , # 1
        LDRB    W1 , [X19] , # 1
        ADD     X19 , X19 , # 2
        LDR     W2 , 396 [X25]
        STR     W2 , -4 [X23] !
        SUB     X2 , X23 , X25
        STR     W2 , 396 [X25]
        LSL     W0 , W0 , # 2
        SUB     X23 , X23 , X0
        CBZ     W1 , @@2
@@1:    STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        SUB     W1 , W1 , # 1
        CBNZ    W1 , @@1
@@2:    NEXT
        END-CODE

CODE UNNESTP
        LDR     W0 , 396 [X25]
        ADD     X23 , X25 , W0 , UXTW
        LDR     W0 , [X23] , # 4
        STR     W0 , 396 [X25]
        LDR     W0 , [X23] , # 4
        ADD     X19 , X25 , W0 , UXTW
        NEXT
        END-CODE

CODE _LOCALALLOCP
        ADD     W0 , W20 , # 3
        LSR     W0 , W0 , # 2
        LSL     W0 , W0 , # 2
        SUB     X23 , X23 , X0
        SUB     X0 , X23 , X25
        MOV     W20 , W0
        NEXT
        END-CODE

CODE _LOCALALLOC
        LDR     W2 , 396 [X25]
        STR     W2 , -4 [X23] !
        SUB     X2 , X23 , X25
        STR     W2 , 396 [X25]
        ADD     W0 , W20 , # 3
        LSR     W0 , W0 , # 2
        LSL     W0 , W0 , # 2
        SUB     X23 , X23 , X0
        SUB     X0 , X23 , X25
        MOV     W20 , W0
        NEXT
        END-CODE

\ (SP0-DSP)/4, then push that. TOS in x20 is not an extra cell, so
\ DSP at SP0 is empty (0). Signed ASR so DSP past SP0 is negative.
CODE DEPTH
        LDR     W0 , 388 [X25]
        ADD     X0 , X25 , W0 , UXTW
        SUB     X0 , X0 , X22
        ASR     W0 , W0 , # 2
        STR     W20 , -4 [X22] !
        MOV     W20 , W0
        NEXT
        END-CODE

\ Data stack only. Do not touch RSP: CATCH still has (EVAL-LINE)'s
\ return IP, and wiping RP0 makes UNNEST BR 0. DSP=SP0 TOS=0 is empty.
CODE RESET-STACKS
        LDR     W0 , 388 [X25]
        ADD     X22 , X25 , W0 , UXTW
        MOV     W20 , # 0
        NEXT
        END-CODE

\ -------------------- Memory --------------------

CODE @
        ADD     X0 , X25 , W20 , UXTW
        LDR     W20 , [X0]
        NEXT
        END-CODE

CODE !
        LDR     W0 , [X22] , # 4
        ADD     X1 , X25 , W20 , UXTW
        STR     W0 , [X1]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE +!
        LDR     W0 , [X22] , # 4
        ADD     X1 , X25 , W20 , UXTW
        LDR     W2 , [X1]
        ADD     W2 , W2 , W0
        STR     W2 , [X1]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE C@
        ADD     X0 , X25 , W20 , UXTW
        LDRB    W20 , [X0]
        NEXT
        END-CODE

CODE C!
        LDR     W0 , [X22] , # 4
        ADD     X1 , X25 , W20 , UXTW
        STRB    W0 , [X1]
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE CMOVE
        MOV     W2 , W20
        LDR     W1 , [X22] , # 4
        LDR     W0 , [X22] , # 4
        LDR     W20 , [X22] , # 4
        ADD     X0 , X25 , W0 , UXTW
        ADD     X1 , X25 , W1 , UXTW
@@1:    CBZ     W2 , @@2
        LDRB    W3 , [X0] , # 1
        STRB    W3 , [X1] , # 1
        SUB     W2 , W2 , # 1
        B       @@1
@@2:    NEXT
        END-CODE

\ Copy from the last byte so overlapping ALSO/PREVIOUS is safe.
CODE CMOVE>
        MOV     W2 , W20
        LDR     W1 , [X22] , # 4
        LDR     W0 , [X22] , # 4
        LDR     W20 , [X22] , # 4
        ADD     X0 , X25 , W0 , UXTW
        ADD     X1 , X25 , W1 , UXTW
        ADD     X0 , X0 , W2 , UXTW
        ADD     X1 , X1 , W2 , UXTW
@@1:    CBZ     W2 , @@2
        SUB     X0 , X0 , # 1
        SUB     X1 , X1 , # 1
        LDRB    W3 , [X0]
        STRB    W3 , [X1]
        SUB     W2 , W2 , # 1
        B       @@1
@@2:    NEXT
        END-CODE

CODE FILL
        MOV     W2 , W20
        LDR     W1 , [X22] , # 4
        LDR     W0 , [X22] , # 4
        LDR     W20 , [X22] , # 4
        ADD     X0 , X25 , W0 , UXTW
@@1:    CBZ     W1 , @@2
        STRB    W2 , [X0] , # 1
        SUB     W1 , W1 , # 1
        B       @@1
@@2:    NEXT
        END-CODE

\ -------------------- ALU --------------------

CODE +
        LDR     W0 , [X22] , # 4
        ADD     W20 , W0 , W20
        NEXT
        END-CODE

CODE -
        LDR     W0 , [X22] , # 4
        SUB     W20 , W0 , W20
        NEXT
        END-CODE

CODE *
        LDR     W0 , [X22] , # 4
        MUL     W20 , W0 , W20
        NEXT
        END-CODE

CODE /
        LDR     W0 , [X22] , # 4
        SDIV    W20 , W0 , W20
        NEXT
        END-CODE

CODE U/
        LDR     W0 , [X22] , # 4
        UDIV    W20 , W0 , W20
        NEXT
        END-CODE

CODE AND
        LDR     W0 , [X22] , # 4
        AND     W20 , W0 , W20
        NEXT
        END-CODE

CODE OR
        LDR     W0 , [X22] , # 4
        ORR     W20 , W0 , W20
        NEXT
        END-CODE

CODE XOR
        LDR     W0 , [X22] , # 4
        EOR     W20 , W0 , W20
        NEXT
        END-CODE

CODE INVERT
        MVN     W20 , W20
        NEXT
        END-CODE

CODE NEGATE
        NEG     W20 , W20
        NEXT
        END-CODE

CODE 1+
        ADD     W20 , W20 , # 1
        NEXT
        END-CODE

CODE 1-
        SUB     W20 , W20 , # 1
        NEXT
        END-CODE

CODE 2*
        LSL     W20 , W20 , # 1
        NEXT
        END-CODE

CODE 2/
        ASR     W20 , W20 , # 1
        NEXT
        END-CODE

CODE LSHIFT
        LDR     W0 , [X22] , # 4
        LSL     W20 , W0 , W20
        NEXT
        END-CODE

CODE RSHIFT
        LDR     W0 , [X22] , # 4
        LSR     W20 , W0 , W20
        NEXT
        END-CODE

CODE 0=
        CMP     W20 , # 0
        CSETM   W20 , EQ
        NEXT
        END-CODE

CODE 0<
        CMP     W20 , # 0
        CSETM   W20 , LT
        NEXT
        END-CODE

CODE =
        LDR     W0 , [X22] , # 4
        CMP     W0 , W20
        CSETM   W20 , EQ
        NEXT
        END-CODE

CODE <
        LDR     W0 , [X22] , # 4
        CMP     W0 , W20
        CSETM   W20 , LT
        NEXT
        END-CODE

CODE U<
        LDR     W0 , [X22] , # 4
        CMP     W0 , W20
        CSETM   W20 , LO
        NEXT
        END-CODE

CODE CELL+
        ADD     W20 , W20 , # 4
        NEXT
        END-CODE

CODE CELLS
        LSL     W20 , W20 , # 2
        NEXT
        END-CODE

\ Inline counted string after the CFA: count, chars, 0, align.
CODE (S")
        STR     W20 , -4 [X22] !
        LDRB    W1 , [X19]
        SUB     X0 , X19 , X25
        ADD     W0 , W0 , # 1
        STR     W0 , -4 [X22] !
        MOV     W20 , W1
        ADD     W2 , W1 , # 2
        ADD     X19 , X19 , W2 , UXTW
        ADD     X19 , X19 , # 3
        LSR     X19 , X19 , # 2
        LSL     X19 , X19 , # 2
        NEXT
        END-CODE

\ -------------------- Colon --------------------

: 2DROP  DROP DROP ;
: 2DUP   OVER OVER ;
: 2SWAP  ROT >R ROT R> ;

CODE 2>R
        LDR     W0 , [X22] , # 4
        STR     W0 , -4 [X23] !
        STR     W20 , -4 [X23] !
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE

CODE 2R>
        STR     W20 , -4 [X22] !
        LDR     W1 , [X23] , # 4
        LDR     W0 , [X23] , # 4
        STR     W0 , -4 [X22] !
        MOV     W20 , W1
        NEXT
        END-CODE

CODE 2R@
        STR     W20 , -4 [X22] !
        LDR     W1 , [X23]
        LDR     W0 , 4 [X23]
        STR     W0 , -4 [X22] !
        MOV     W20 , W1
        NEXT
        END-CODE

CODE DUP>R
        STR     W20 , -4 [X23] !
        NEXT
        END-CODE

CODE R>DROP
        LDR     W0 , [X23] , # 4
        NEXT
        END-CODE

: 2@     DUP @ SWAP CELL+ @ ;
: 0<>    0= 0= ;
: >      SWAP < ;
: <>     = 0= ;
: ABS    DUP 0< IF NEGATE THEN ;
: MIN    2DUP < IF DROP ELSE NIP THEN ;
: MAX    2DUP < IF NIP ELSE DROP THEN ;
: SQUARE DUP * ;
: MOD    2DUP / * - ;
: /MOD   2DUP MOD -ROT / ;
\ Fkernel /STRING. A positive n past the end yields length 0.
\ A negative n still extends the string. Class do_message does
\ 1 /STRING on a zero-length SCAN remainder.
: /STRING  ( addr len n -- addr' len' )
        DUP 0 >
        IF
                2DUP SWAP U< 0=
                IF DROP DUP THEN
        THEN
        DUP >R - SWAP R> + SWAP ;
: WITHIN  OVER - >R - R> U< ;
: COUNT  DUP 1+ SWAP C@ ;
: MOVE  ( from to len -- )
        DUP 0= IF DROP 2DROP EXIT THEN
        >R 2DUP SWAP - R@ U< IF R> CMOVE> ELSE R> CMOVE THEN ;
: PLACE  ( addr u dest -- )
        2DUP C!  1+ SWAP CMOVE ;

: COMPARE  ( a1 n1 a2 n2 -- n )
        ROT DUP >R SWAP DUP >R SWAP MIN >R
        BEGIN R@ WHILE
                OVER C@ OVER C@ <> IF
                        C@ SWAP C@ SWAP -
                        R> DROP R> DROP R> DROP EXIT
                THEN
                1+ SWAP 1+ SWAP
                R> 1- >R
        REPEAT
        2DROP R> DROP
        R> R> SWAP - ;

: WORD  ( delim -- pocket )
        DROP
        SOURCE-A @ SOURCE-L @ >IN @ /STRING
        BEGIN
                DUP 0= IF 2DROP 0 POCKET C! POCKET EXIT THEN
                OVER C@ 33 <
        WHILE  1 /STRING  1 >IN +!  REPEAT
        0 >R
        BEGIN
                DUP 0= IF 2DROP R@ POCKET C! 0 POCKET 1+ R> + C! POCKET EXIT THEN
                OVER C@ 32 > R@ 255 < AND
        WHILE
                OVER C@  POCKET 1+ R@ + C!
                R> 1+ >R
                1 /STRING  1 >IN +!
        REPEAT
        DUP IF 1 >IN +! THEN
        2DROP
        R@ POCKET C!
        0 POCKET 1+ R> + C!
        POCKET ;
: OFF    0 SWAP ! ;
: ON     -1 SWAP ! ;
: HERE   DP @ ;
: ALLOT  DP +! ;
: ,      HERE !  4 ALLOT ;
: C,     HERE C!  1 ALLOT ;
: COMPILE,  , ;
: CR     10 EMIT ;
: SPACE  BL EMIT ;
: TYPE   DUP 0= IF 2DROP EXIT THEN  0 DO DUP I + C@ EMIT LOOP DROP ;
: ALIGNED  3 + -4 AND ;
\ ." compiles (.") then the counted string in the caller. DOCOL has
\ already pushed that IP; (S") uses X19 and would see TYPE instead.
: (.")   R> COUNT 2DUP + 1+ ALIGNED >R TYPE ;
: DECIMAL  10 BASE ! ;
: HEX      16 BASE ! ;

: 7ROL   DUP 7 LSHIFT SWAP 25 RSHIFT OR ;

: #HASH  ( addr len #threads -- offset )
        >R
        DUP 0= IF R> DROP NIP 0 EXIT THEN
        DUP >R SWAP
        BEGIN R@ WHILE
                SWAP 7ROL  OVER C@ +  SWAP 1+
                R> 1- >R
        REPEAT
        R> DROP DROP R>
        2DUP U/ * - CELLS ;

: L>NAME  5 - ;
: N>LINK  5 + ;
: NAME>   9 + @ ;
: NFA-COUNT  ( nfa -- addr len )
        DUP C@ 63 AND SWAP OVER - SWAP ;

: MATCH  ( addr len nfa -- f )
        >R
        DUP R@ C@ 63 AND <> IF R> DROP 2DROP 0 EXIT THEN
        R@ SWAP - SWAP
        R> C@ 63 AND
        BEGIN DUP WHILE
                >R
                2DUP C@ SWAP C@ <> IF R> DROP 2DROP 0 EXIT THEN
                SWAP 1+ SWAP 1+
                R> 1-
        REPEAT
        DROP 2DROP -1 ;

VARIABLE SW-LFA

\ Fkernel address constants. Each value is the origin-relative address
\ of that image-header cell, not the number stored in the cell.
0  CONSTANT &ORIGIN
4  CONSTANT &MAGIC
8  CONSTANT &APP-SIZE          \ requested dictionary bytes
12 CONSTANT &APP-ACTUAL        \ dictionary bytes in this image
16 CONSTANT &SYS-SIZE          \ requested head bytes
20 CONSTANT &SYS-ACTUAL        \ head bytes in this image
24 CONSTANT &SYS-SEPARATION    \ split between dictionary and heads
28 CONSTANT &ENTRY             \ cold-start CFA

\ Vectors the loader and COLD share. See the map at the top of this file.
192 CONSTANT &DODOES-GO
200 CONSTANT &WARM-VEC
208 CONSTANT &EVAL-VEC
216 CONSTANT &BYE-VEC

\ LFA lives in SYS (&SYS-SEPARATION .. SDP). A smashed link is ended,
\ not followed; MATCH of a garbage nfa can BR to non-code.
: (SYS-LFA?)  ( lfa -- lfa f )
        DUP &SYS-SEPARATION @ U< OVER SDP @ SWAP U< OR 0= ;

: SEARCH-1WORDLIST  ( addr len thread-addr -- 0 | cfa flag )
        @ DUP 0= IF DROP 2DROP 0 EXIT THEN
        SW-LFA !
        BEGIN SW-LFA @ DUP WHILE
                (SYS-LFA?) 0= IF DROP 2DROP 0 EXIT THEN DROP
                2DUP SW-LFA @ L>NAME MATCH
                IF 2DROP SW-LFA @ L>NAME DUP NAME> SWAP C@ 128 AND
                   IF 1 ELSE -1 THEN EXIT
                THEN
                SW-LFA @ @ SW-LFA !
        REPEAT
        DROP 2DROP 0 ;

: VOC#THREADS  8 - @ ;

: _SEARCH-WORDLIST  ( addr len voc -- 0 | cfa flag )
        >R 2DUP R@ VOC#THREADS #HASH R> + SEARCH-1WORDLIST ;

: SEARCH-WORDLIST  _SEARCH-WORDLIST ;

: ?UPPERCASE  ( addr -- addr )
        DUP COUNT
        BEGIN DUP WHILE
                OVER DUP C@ DUP [CHAR] a [CHAR] { WITHIN
                IF 32 - SWAP C! ELSE 2DROP THEN
                1 /STRING
        REPEAT 2DROP ;

VARIABLE SPAN

: (FIND)  ( str -- str 0 | cfa flag )
        DUP C@ 0= IF 0 EXIT THEN
        ?UPPERCASE
        CONTEXT
        BEGIN DUP @ WHILE
                DUP 2@ <>
                IF
                        DUP @ >R OVER COUNT R> _SEARCH-WORDLIST ?DUP
                        IF 2SWAP 2DROP EXIT THEN
                THEN
                CELL+
        REPEAT
        DROP 0 ;

: FIND  (FIND) ;

: DIGIT  ( c -- n )
        DUP [CHAR] 0 [CHAR] : WITHIN IF [CHAR] 0 - EXIT THEN
        DUP [CHAR] A [CHAR] [ WITHIN IF [CHAR] 7 - EXIT THEN
        DUP [CHAR] a [CHAR] { WITHIN IF [CHAR] W - EXIT THEN
        DROP -1 ;

: SCAN  ( addr len char -- addr' len' )
        >R
        BEGIN DUP WHILE
                OVER C@ R@ = IF R> DROP EXIT THEN
                1 /STRING
        REPEAT R> DROP ;

: DIGITS>N  ( addr len -- n f )
        DUP 0= IF DROP DROP 0 0 EXIT THEN
        0 -ROT
        BEGIN DUP WHILE
                OVER C@ DIGIT
                DUP 0< IF DROP 2DROP DROP 0 0 EXIT THEN
                DUP BASE @ < 0= IF DROP 2DROP DROP 0 0 EXIT THEN
                >R ROT BASE @ * R> +  -ROT
                1 /STRING
        REPEAT 2DROP -1 ;

: NUMBER?  ( addr len -- n f )
        0 DOUBLE? !  0 DOUBLE-HI !
        DUP 0= IF 2DROP 0 0 EXIT THEN
        OVER C@ [CHAR] - = DUP >R IF 1 /STRING THEN
        BASE @ >R
        DUP 3 = IF OVER C@ [CHAR] ' = IF
                   OVER 2 + C@ [CHAR] ' = IF
                DROP 1+ C@ R> BASE ! R> IF NEGATE THEN -1 EXIT THEN THEN THEN
        DUP 1 > IF OVER C@ [CHAR] $ = IF 1 /STRING 16 BASE ! THEN THEN
        DUP 1 > IF OVER C@ [CHAR] 0 = IF
                   OVER 1+ C@ DUP [CHAR] X = SWAP [CHAR] x = OR IF
                2 /STRING 16 BASE ! THEN THEN THEN
        2DUP [CHAR] . SCAN DUP 1 > IF
                -1 DOUBLE? !
                2>R OVER OVER R@ - 2SWAP 2DROP
                DIGITS>N 0= IF 2R> 2DROP R> BASE ! R> DROP 0 0 EXIT THEN
                DOUBLE-HI !
                2R> 1 /STRING DIGITS>N 0= IF
                        R> BASE ! R> DROP 0 0 EXIT THEN
                R> BASE ! R> IF NEGATE THEN -1 EXIT
        THEN 2DROP
        DUP IF 2DUP + 1- C@ [CHAR] . = IF 1- THEN THEN
        DUP 0= IF R> BASE ! R> DROP 2DROP 0 0 EXIT THEN
        DIGITS>N 0= IF R> BASE ! R> DROP 0 0 EXIT THEN
        R> BASE !
        R> IF NEGATE THEN
        -1 ;

' LIT CONSTANT (LIT)
: NUMBER,  ( n -- )  STATE @ IF (LIT) COMPILE, , THEN ;
: LITERAL  (LIT) COMPILE, , ; IMMEDIATE

: INTERPRET
        BEGIN
                BL WORD DUP C@
        WHILE
                FIND ?DUP
                IF
                        STATE @ =
                        IF COMPILE, ELSE EXECUTE THEN
                ELSE
                        DUP COUNT NUMBER?
                        IF NIP NUMBER,
                        ELSE 2DROP COUNT TYPE SPACE [CHAR] ? EMIT CR
                             0 STATE ! EXIT
                        THEN
                THEN
        REPEAT DROP ;

\ -------------------- Defining words --------------------
\ Colon CFAs hold the DOCOL code offset (LABEL address). Native CODE
\ is already in the dual-map; new colon words only plant tokens in APP.
\ TRANSITION [ exits the meta compiler, so target ; inlines STATE OFF.

: ALIGN  HERE ALIGNED HERE - ALLOT ;

: SYS-HERE   SDP @ ;
: SYS-ALLOT  SDP +! ;
: SYS-C,     SYS-HERE C!  1 SYS-ALLOT ;
: SYS-,      SYS-HERE !   4 SYS-ALLOT ;

: HALIGN  SYS-HERE ALIGNED SYS-HERE - SYS-ALLOT ;

: ALIGN-HEADER  ( len -- )
        1+ SYS-HERE + DUP ALIGNED SWAP - SYS-ALLOT ;

VARIABLE LAST
VARIABLE LAST-LINK

: THREAD  ( addr len -- 'thread )
        CURRENT @ >R  R@ VOC#THREADS #HASH  R> + ;

: "HEADER  ( addr len -- )
        63 MIN
        DUP POCKET C!  POCKET 1+ SWAP MOVE
        POCKET ?UPPERCASE COUNT
        HALIGN ALIGN
        -1 SYS-,
        DUP ALIGN-HEADER
        2DUP SYS-HERE SWAP MOVE
        DUP SYS-ALLOT
        SYS-HERE LAST !
        DUP SYS-C,
        0 SYS-,
        THREAD
        DUP LAST-LINK !
        DUP @ SYS-HERE ROT !
        SYS-,
        HERE SYS-, ;

: HEADER  ( -- )  BL WORD COUNT "HEADER ;

\ Unlink/relink LAST on its hash thread (Win32Forth HIDE/REVEAL).
: SMUDGE  LAST @ N>LINK @ LAST-LINK @ ! ;
: HIDE    SMUDGE ;
: REVEAL  LAST @ N>LINK LAST-LINK @ ! ;

ASSEMBLER DOCOL META CONSTANT (DOCOL)
ASSEMBLER DOVAR META CONSTANT (DOVAR)
ASSEMBLER DOCON META CONSTANT (DOCON)
ASSEMBLER DODEFER META CONSTANT (DODEFER)
' UNNEST CONSTANT (UNNEST)
' NOOP CONSTANT (NOOP)

: CREATE    HEADER (DOVAR) , ;
: VARIABLE  CREATE 0 , ;
: CONSTANT  HEADER (DOCON) , , ;
: VALUE     HEADER (DOCON) , , ;
: DEFER     HEADER (DODEFER) , (NOOP) , ;

: >BODY  4 + ;
: '  BL WORD FIND 0= IF DROP 0 THEN ;
: [']  ' (LIT) COMPILE, , ; IMMEDIATE
: CHAR  BL WORD COUNT DROP C@ ;
: [CHAR]  CHAR (LIT) COMPILE, , ; IMMEDIATE

: TO
        '
        DUP @ (LOCAL@) =
        IF >BODY CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN
        ELSE >BODY
           STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN
        THEN ; IMMEDIATE
: +TO
        '
        DUP @ (LOCAL@) =
        IF >BODY CELL+ CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN
        ELSE >BODY
           STATE @ IF (LIT) COMPILE, , ['] +! COMPILE, ELSE +! THEN
        THEN ; IMMEDIATE
: IS
        ' >BODY
        STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN ; IMMEDIATE

: RECURSE  LAST @ NAME> COMPILE, ; IMMEDIATE

: IMMEDIATE  LAST @ DUP C@ 128 OR SWAP C! ;

VARIABLE HANDLER

: CATCH  ( xt -- n )
        LP @ >R
        SP@ >R
        HANDLER @ >R
        RP@ HANDLER !
        EXECUTE
        R> HANDLER !
        R> DROP
        R> LP !
        0 ;

: THROW  ( n -- )
        ?DUP 0= IF EXIT THEN
        HANDLER @ DUP 0= IF DROP 0 STATE ! EXIT THEN
        RP!
        R> HANDLER !
        R> SWAP >R
        SP! DROP
        R>
        R> LP ! ;

: ABORT  -1 THROW ;

\ -------------------- Locals { }  (Win32Forth Fkernel.f) --------------------
\ Runtime is ARM. Compiler text follows the original: INIT-LOCALS, LOCAL0..11,
\ PARMLIST, { }, LOCALALLOC, LOCALALLOC:, PFIND. TO of a local plants LOCAL!.

0 LOCAL LOCAL0
1 LOCAL LOCAL1
2 LOCAL LOCAL2
3 LOCAL LOCAL3
4 LOCAL LOCAL4
5 LOCAL LOCAL5
6 LOCAL LOCAL6
7 LOCAL LOCAL7
8 LOCAL LOCAL8
9 LOCAL LOCAL9
10 LOCAL LOCAL10
11 LOCAL LOCAL11

12 CONSTANT #-LOCALS
63 CONSTANT NAME-MAX-CHARS
260 CONSTANT MAXSTRING

CREATE LOCAL-PTRS
        ' LOCAL0 , ' LOCAL1 , ' LOCAL2 , ' LOCAL3 ,
        ' LOCAL4 , ' LOCAL5 , ' LOCAL6 , ' LOCAL7 ,
        ' LOCAL8 , ' LOCAL9 , ' LOCAL10 , ' LOCAL11 ,

: >LOC  ( n -- cfa )  CELLS LOCAL-PTRS + @ ;

CREATE PARMLIST  #-LOCALS 1+ NAME-MAX-CHARS 1+ * ALLOT

VARIABLE PARMS
VARIABLE INPARMS
VARIABLE LOCFLG

: PARMS-OFF  PARMS OFF ;

: "FIRSTPARM  ( addr cnt -- )
        NAME-MAX-CHARS MIN PARMLIST PLACE ;

: ADDPARM  ( addr cnt -- )
        PARMS @ 11 > IF ." Too many parameters" CR ABORT THEN
        1 PARMS +!
        2DUP "FIRSTPARM
        NAME-MAX-CHARS MIN PARMLIST PARMS @
        NAME-MAX-CHARS 1+ * + PLACE ;

: PARMS,  ( -- )
        ['] INIT-LOCALS COMPILE,
        INPARMS @ DUP PARMS @ SWAP - C, C,  0 C, 0 C, ;

: FIRSTCHR  ( addr cnt -- addr cnt chr )
        OVER C@ ;

: (LOCAL)  ( addr cnt -- )
        DUP 0= IF 2DROP EXIT THEN
        ADDPARM  INPARMS @ LOCFLG @ + INPARMS ! ;

\ No ELSE: META T: ELSE 2SWAP with a nested IF plants a short branch.
: (LOCAL?)  ( addr cnt -- )
        FIRSTCHR 92 =
        IF 0 LOCFLG ! 2DROP EXIT THEN
        FIRSTCHR [CHAR] } =
        IF ." Args missing" CR ABORT THEN
        (LOCAL) ;

: NEXTWORD  ( char -- adr flag )
        BEGIN   DUP WORD DUP C@ 0=
        WHILE   REFILL 0=
                IF NIP 0 EXIT THEN
                DROP
        REPEAT  NIP -1 ;

: ?COMP  STATE @ 0= IF ." compilation only" CR ABORT THEN ;

\ Terminator } or -- 2DROPs the name. Nested ELSE is in (LOCAL?),
\ not here: META T: ELSE 2SWAP would steal this word's IF marks.
: {     ( -- )
        ?COMP
        PARMS @ IF ." Locals may be defined only once per definition." CR ABORT THEN
        0 INPARMS !
        1 LOCFLG !
        BEGIN   BL NEXTWORD 0=
                IF ." EOF in locals" CR ABORT THEN
                ?UPPERCASE COUNT
                FIRSTCHR [CHAR] } =
                IF      2DROP PARMS @ IF PARMS, THEN EXIT THEN
                FIRSTCHR [CHAR] - =
                IF      2DROP PARMS @ IF PARMS, THEN
                        BEGIN   BL NEXTWORD 0=
                                IF ." Args missing brace" CR ABORT THEN
                                COUNT FIRSTCHR [CHAR] } = NIP NIP
                        UNTIL EXIT THEN
                (LOCAL?)
        AGAIN
        ; IMMEDIATE

: LOCALALLOC  ( n1 -- a1 )
        ?COMP
        PARMS @
        IF      ['] _LOCALALLOCP COMPILE,
        ELSE    -1 PARMS !
                ['] _LOCALALLOC COMPILE,
        THEN    ; IMMEDIATE

: LOCALALLOC:  ( n1 -<name>- )
        ?COMP
        ['] LOCALALLOC EXECUTE  ['] TO EXECUTE ; IMMEDIATE

\ Fkernel.f PFIND. No DO: META T: DO plants a leave cell.
\ FALSE stays under the slot index, so a miss is (addr 0).
\ Do not DUP before ?UPPERCASE — that left a second POCKET (512).
: PFIND  ( addr -- addr 0 | cfa flag )
        0
        STATE @ 0=  PARMS @ 1 < OR IF EXIT THEN
        SWAP ?UPPERCASE SWAP
        OVER COUNT "FIRSTPARM
        1 BEGIN
                DUP PARMS @ 1+ < 0=
                IF DROP EXIT THEN
                DUP NAME-MAX-CHARS 1+ * PARMLIST + COUNT
                PARMLIST COUNT COMPARE 0=
                IF PARMS @ SWAP - >R 2DROP R> >LOC -1 EXIT THEN
                1+
        AGAIN ;

: CHAR+  1+ ;
: SOURCE  SOURCE-A @ SOURCE-L @ ;

: NFA-IN-THREAD  ( cfa thread-addr -- nfa | 0 )
        @
        BEGIN DUP WHILE
                OVER OVER L>NAME NAME> =
                IF NIP L>NAME EXIT THEN
                @
        REPEAT NIP ;

: NFA-IN-WID  ( cfa wid -- nfa | 0 )
        DUP VOC#THREADS 0 DO
                OVER OVER I CELLS + NFA-IN-THREAD ?DUP
                IF NIP NIP UNLOOP EXIT THEN
        LOOP 2DROP 0 ;

\ Walk VOC-LINK, not CONTEXT. ONLY erases CONTEXT before ROOT (DOES>)
\ runs, and original _>NAME searches every vocabulary.
: NFA-FROM-CFA  ( cfa -- nfa | 0 )
        VOC-LINK @
        BEGIN DUP WHILE
                OVER OVER 4 + NFA-IN-WID ?DUP IF
                        >R 2DROP R> EXIT
                THEN
                @
        REPEAT DROP
        DUP FORTH-WORDLIST NFA-IN-WID ?DUP IF NIP EXIT THEN
        DROP 0 ;

: (DODOES-GO)  ( pfa cfa -- )
        NFA-FROM-CFA ?DUP 0= IF DROP EXIT THEN
        1+ @ IP! ;

: (DOES)
        R@ LAST @ 1+ !
        (DODOES) LAST @ NAME> !
        R> DROP ;

: DOES>  ['] (DOES) COMPILE, ; IMMEDIATE

\ If the delimiter is absent, >IN stops at the end of the line.
\ Adding one past that made WORD scan the byte after SOURCE.
: PARSE  ( char -- addr len )
        >R SOURCE >IN @ /STRING
        2DUP R> SCAN NIP -
        DUP >R
        SOURCE NIP >IN @ -
        R@ =
        IF R> >IN +!
        ELSE R> 1+ >IN +! THEN ;

: +PLACE  ( addr u dest -- )
        >R
        R@ C@ R@ 1+ + SWAP
        DUP R@ C@ + R@ C!
        CMOVE R> DROP ;

: (SLIT)  R> COUNT 2DUP + ALIGNED >R ;

: SLITERAL  ( addr u -- )
        ['] (SLIT) COMPILE,  DUP C,  HERE SWAP DUP ALLOT MOVE  ALIGN ; IMMEDIATE

: POSTPONE
        BL WORD FIND DUP 0= IF 2DROP [CHAR] ? EMIT CR EXIT THEN
        0< IF (LIT) COMPILE, ,  ['] COMPILE, COMPILE,
        ELSE COMPILE, THEN ; IMMEDIATE

\ POSTPONE is MAKE-CODE during meta compile, so ." / S" inline SLITERAL.
: (SLIT,)  ( addr u -- )
        ['] (SLIT) COMPILE,  DUP C,  HERE SWAP DUP ALLOT MOVE  ALIGN ;
: ."  34 PARSE STATE @ IF (SLIT,) ['] TYPE COMPILE, ELSE TYPE THEN ; IMMEDIATE
: S"  34 PARSE STATE @ IF (SLIT,) THEN ; IMMEDIATE
: .(  41 PARSE TYPE ; IMMEDIATE

: (ABORT")  ( f -- )
        R> COUNT ROT IF TYPE CR ABORT THEN + 1+ ALIGNED >R ;
: ABORT"  ( -- )
        34 PARSE
        STATE @ IF ['] (ABORT") COMPILE, DUP C, HERE SWAP DUP ALLOT MOVE 0 C, ALIGN
        ELSE ROT IF TYPE CR ABORT ELSE 2DROP THEN THEN ; IMMEDIATE

: GET-CURRENT  CURRENT @ ;
: SET-CURRENT  CURRENT ! ;

: LINK,  ( var -- )
        HERE OVER @ , SWAP ! ;

: #WORDLIST  ( n -- wid )
        1 MAX 511 MIN DUP ,
        VOC-LINK LINK,
        HERE DUP>R OVER CELLS ALLOT
        SWAP CELLS 0 FILL R> ;

: WORDLIST  ( -- wid )  157 #WORDLIST ;

: GET-ORDER  ( -- widn ... wid1 n )
        0  16 0 DO
                CONTEXT 15 I - CELLS + @ ?DUP IF SWAP 1+ THEN
        LOOP ;

: SET-ORDER  ( widn ... wid1 n -- )
        CONTEXT 16 CELLS 0 FILL
        DUP 0= IF DROP EXIT THEN
        0 DO CONTEXT I CELLS + ! LOOP ;

: ALSO  GET-ORDER OVER SWAP 1+ SET-ORDER ;
: PREVIOUS  GET-ORDER DUP IF NIP 1- THEN SET-ORDER ;
: ONLY  FORTH-WORDLIST 1 SET-ORDER ;
: DEFINITIONS  CONTEXT @ CURRENT ! ;

: VOCABULARY
        CREATE  157 #WORDLIST DROP
        DOES>  2 CELLS + CONTEXT ! ;

\ Wid is the thread table. Kernel VOCABULARY and Order.f's DOES> (PFA-4+12)
\ both land on PFA+8. Host >WORDLIST is >BODY @ and must stay that way.
: >WORDLIST  >BODY 2 CELLS + ;

VARIABLE HEAP-PTR
: ALLOCATE  ( n -- addr ior )
        ALIGNED HEAP-PTR @ SWAP OVER + HEAP-PTR ! 0 ;
: FREE  ( addr -- ior )  DROP 0 ;

: ]  -1 STATE ! ;
: [   0 STATE ! ; IMMEDIATE

: :  PARMS-OFF  HEADER SMUDGE (DOCOL) , ] ;
: ;  PARMS @ IF ['] UNNESTP ELSE ['] UNNEST THEN COMPILE,
     REVEAL  0 STATE !  PARMS-OFF ; IMMEDIATE

: EXIT
        PARMS @ IF ['] UNNESTP ELSE ['] UNNEST THEN COMPILE, ; IMMEDIATE

: IF     ['] ?BRANCH COMPILE,  HERE  0 , ; IMMEDIATE
: THEN   HERE OVER - SWAP ! ; IMMEDIATE
: ELSE   ['] BRANCH COMPILE,  HERE  0 ,  SWAP  HERE OVER - SWAP ! ; IMMEDIATE

: BEGIN  HERE ; IMMEDIATE
: AGAIN  ['] BRANCH  COMPILE,  HERE - , ; IMMEDIATE
: UNTIL  ['] ?BRANCH COMPILE,  HERE - , ; IMMEDIATE
: WHILE  ['] ?BRANCH COMPILE,  HERE  0 , SWAP ; IMMEDIATE
: REPEAT ['] BRANCH  COMPILE,  HERE - ,  HERE OVER - SWAP ! ; IMMEDIATE

: DO     ['] (DO)   COMPILE,  HERE  0 , ; IMMEDIATE
: ?DO    ['] (?DO)  COMPILE,  HERE  0 , ; IMMEDIATE
: LOOP   ['] (LOOP) COMPILE,  DUP 4 + HERE - ,  HERE OVER - SWAP ! ; IMMEDIATE
: +LOOP  ['] (+LOOP) COMPILE, DUP 4 + HERE - ,  HERE OVER - SWAP ! ; IMMEDIATE

: \  SOURCE-L @ >IN ! ; IMMEDIATE
: (
        BEGIN
                >IN @ SOURCE-L @ < 0= IF EXIT THEN
                SOURCE-A @ >IN @ + C@
                1 >IN +!
                [CHAR] ) =
        UNTIL ; IMMEDIATE

\ Fkernel FIND is a defer: Class.fth does ' msgFind IS FIND.
\ FIND-XT 0 runs the kernel search. A non-zero xt replaces it.
VARIABLE FIND-XT
: FIND  ( str -- str 0 | cfa flag )
        FIND-XT @ ?DUP IF EXECUTE EXIT THEN
        PARMS @ 1 < STATE @ 0= OR IF (FIND) EXIT THEN
        PFIND ?DUP 0= IF (FIND) THEN ;

: '  BL WORD FIND 0= IF DROP 0 THEN ;
: [']  ' (LIT) COMPILE, , ; IMMEDIATE

: TO
        '
        DUP @ (LOCAL@) =
        IF >BODY CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN
        ELSE >BODY
           STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN
        THEN ; IMMEDIATE
: +TO
        '
        DUP @ (LOCAL@) =
        IF >BODY CELL+ CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN
        ELSE >BODY
           STATE @ IF (LIT) COMPILE, , ['] +! COMPILE, ELSE +! THEN
        THEN ; IMMEDIATE

: LOCALALLOC:  ( n1 -<name>- )
        ?COMP
        ['] LOCALALLOC EXECUTE  ['] TO EXECUTE ; IMMEDIATE

\ ABORT" is target-IMMEDIATE; the metacompiler would MAKE-CODE it and
\ then interpret the message. S" / ." are TRANSITION words.
: ?STACK  ( -- )
        DEPTH 0< IF S" stack underflow" TYPE CR ABORT THEN ;

: INTERPRET
        BEGIN
                BL WORD DUP C@
        WHILE
                FIND ?DUP
                IF
                        STATE @ =
                        IF COMPILE, ELSE EXECUTE ?STACK THEN
                ELSE
                        DUP COUNT NUMBER?
                        IF NIP
                           DOUBLE? @ IF DOUBLE-HI @ THEN
                           NUMBER,
                        ELSE 2DROP COUNT TYPE SPACE
                             S" is undefined" TYPE CR
                             0 STATE ! ABORT
                        THEN
                THEN
        REPEAT DROP ;

: (INC-LOOP)
        BEGIN REFILL WHILE INTERPRET REPEAT ;

: INCLUDED  ( a u -- )
        2DUP (OPEN-INC) 0= IF CR TYPE SPACE [CHAR] ? EMIT CR EXIT THEN 2DROP
        ['] (INC-LOOP) CATCH
        (CLOSE-INC)
        THROW ;

: INCLUDE   BL WORD COUNT INCLUDED ;
: FLOAD     INCLUDE ;

VARIABLE WCOL

: .ID  ( nfa -- )
        NFA-COUNT DUP 1+ WCOL @ + DUP 64 >
        IF CR DROP DUP 1+ THEN WCOL ! TYPE SPACE ;

\ WORDS is defined near the top of the dictionary. This is a backup definition.
\ : WORDS  ( -- )
\         0 WCOL ! CR
\         CONTEXT @ DUP VOC#THREADS
\         DUP 1 512 WITHIN 0= IF 2DROP CR EXIT THEN
\         0
\         DO
\                 DUP I CELLS +
\                 BEGIN @ DUP WHILE
\                         (SYS-LFA?) 0= IF DROP 0
\                         ELSE DUP L>NAME
\                              DUP C@ 63 AND 1 32 WITHIN
\                              IF .ID ELSE 2DROP 0 THEN
\                         THEN
\                 REPEAT DROP
\         LOOP DROP CR ;

: ACCEPT  ( addr u -- n )
        0 SPAN !
        SWAP >R >R
        BEGIN
                KEY
                DUP 0< OVER 10 = OR OVER 13 = OR IF
                        DROP R> DROP R> DROP SPAN @ EXIT
                THEN
                DUP 8 = OVER 127 = OR IF
                        DROP SPAN @ IF
                                -1 SPAN +!  8 EMIT BL EMIT 8 EMIT
                        THEN
                ELSE
                        SPAN @ R@ < IF
                                DUP EMIT
                                DUP R> R@ SWAP >R SPAN @ + C!
                                1 SPAN +!
                        THEN
                        DROP
                THEN
        AGAIN ;

: QUERY
        TIB DUP 255 ACCEPT
        SOURCE-L ! SOURCE-A !
        0 >IN ! ;

: (U.)  ( u -- )
        BASE @ /MOD  DUP IF (U.) ELSE DROP THEN
        DUP 9 > IF 7 + THEN  [CHAR] 0 + EMIT ;

: U.  (U.) SPACE ;
: .   DUP 0< IF [CHAR] - EMIT NEGATE THEN U. ;

: COUNTER  0 5 0 DO 1+ LOOP ;

\ One-line eval for the Swift console / w32z_eval. CATCH INTERPRET, then
\ UNNEST to SCRATCH (BYE) so HOST_RETC returns to C. ABORT (-1) is silent
\ extra text (ABORT" already printed). COLD uses (QUIT-LOOP) for CLI KEY.
: (EVAL-LINE)
        ['] INTERPRET CATCH
        ?DUP IF DUP 1+ IF ." err " . CR THEN 0 STATE ! RESET-STACKS THEN ;

\ -1 in a saved application. The development image keeps 0, so COLD and
\ the console still load autoload.fth. WARM does not clear this cell.
VARIABLE APP-TURNKEY

: AUTOLOAD
        APP-TURNKEY @ IF EXIT THEN
        S" Win32ForthZ/Resources/AutoLoad/autoload.fth" INCLUDED ;

\ One word, no spaces. .app is added when the name does not end in it.
\ The snapshot includes the dictionary as it is now. AutoLoad does not
\ run again in the saved application. &APP-ACTUAL and &SYS-ACTUAL are
\ restored here so the development image keeps its previous lengths.
: APPSAVE ( -<filename>- )
        BL WORD COUNT
        DUP 0= IF 2DROP ." APPSAVE needs a filename" CR EXIT THEN
        HERE &SYS-SEPARATION @ U< 0= IF
                2DROP ." Application dictionary is full" CR EXIT
        THEN
        SDP @ &SYS-SEPARATION @ &SYS-SIZE @ + U< 0= IF
                2DROP ." Application heads are full" CR EXIT
        THEN
        &APP-ACTUAL @ >R
        &SYS-ACTUAL @ >R
        HERE &APP-ACTUAL !
        SDP @ &SYS-SEPARATION @ - &SYS-ACTUAL !
        APP-TURNKEY @ >R
        APP-TURNKEY ON
        2DUP (APPSAVE)
        R> APP-TURNKEY !
        R> &SYS-ACTUAL !
        R> &APP-ACTUAL !
        IF 2DROP ." Cannot write application" CR
        ELSE ." Application " TYPE ."  written" CR THEN ;

: WARM
        10 BASE !
        0 STATE !
        0 LP !
        &SYS-SEPARATION @ &SYS-SIZE @ + HEAP-PTR ! ;

\ App / typed QUIT: empty the stacks and ABORT back to CATCH so eval
\ returns. Do not QUERY — KEY is a trampoline and that loop never UNNESTs.
: QUIT
        0 STATE !
        0 LP !
        RESET-STACKS
        ABORT ;

: (QUIT-LOOP)
        BEGIN
                0 HANDLER !
                CR QUERY
                ['] INTERPRET CATCH
                ?DUP
                IF DUP 1+ IF ." err " . CR THEN 0 STATE ! RESET-STACKS
                ELSE STATE @ 0= IF SPACE ." ok" THEN THEN
        AGAIN ;

: COLD
        WARM
        ." Win32ForthZ tkernel" CR
        AUTOLOAD
        (QUIT-LOOP) ;

' (S") RESOLVES <(S")>
' (.") RESOLVES <(.")>

VARIABLE TV
42 CONSTANT ANSWER

HERE-T ORIGIN -  ORIGIN &APP-ACTUAL + !-T
HERE-H ORIGIN SSEPARATION + -  ORIGIN &SYS-ACTUAL + !-T
HERE-T DP !-T
HERE-H SDP !-T
10 BASE !-T
0 STATE !-T
0 LP !-T
TIB SOURCE-A !-T
0 SOURCE-L !-T
0 >IN !-T

' FORTH >BODY 2 CELLS +
FORTH-THREADS OVER THERE #THREADS CELLS MOVE
DUP CURRENT !-T
DUP CONTEXT !-T
DUP CONTEXT CELL+ !-T
DUP 4 - VOC-LINK !-T
DROP

' COLD ORIGIN &ENTRY + !-T
' (DODOES-GO) ORIGIN &DODOES-GO + !-T
' WARM ORIGIN &WARM-VEC + !-T
' (EVAL-LINE) ORIGIN &EVAL-VEC + !-T
' BYE ORIGIN &BYE-VEC + !-T
SSEPARATION SYSSIZE + ' HEAP-PTR >BODY !-T

CR ." Target HERE-T: " HERE-T ORIGIN - . CR
CR ." Target HERE-H: " HERE-H ORIGIN SSEPARATION + - . CR
CR ." ENTRY: " ORIGIN &ENTRY + @-T . CR
CR ." stack: " DEPTH . CR
.UNRESOLVED

HIMAGE HERE-H ORIGIN SSEPARATION + - IMAGE HERE-T ORIGIN - DUAL-SAVE build/tkernel.img

CR HERE-T ORIGIN - . ." bytes dictionary + "
HERE-H ORIGIN SSEPARATION + - . ." bytes heads written" CR
