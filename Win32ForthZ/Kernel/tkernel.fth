\ TKERNEL.FTH — ARM64 target kernel for the Win32ForthZ metacompiler
\ Public domain. Lineage: Win32Forth Fkernel.f (McKewan / Zimmer).
\ Original Fkernel.f is x86 and is not loaded. Produces build/tkernel.img.
\
\ System area 0..0xFFF matches the host kernel offsets so the MAP_JIT
\ loader can plant HOST_EMIT/KEY/RETC and stacks at known cells.
\   0x00 ORIG  0x04 MAGIC  0x08 APPSIZE  0x0C AACTUAL
\   0x10 SYSSIZE  0x14 SACTUAL  0x18 SSEPARATION  0x1C ENTRY
\   0x80 HOST_EMIT  0x88 HOST_KEY  0x90 HOST_KEYQ  0x98 HOST_RETC
\   0xA0 HOST_INCLUDED  0xB0 HOST_REFILL  0xB8 HOST_CLOSE
\   0xC0 xt of (DODOES-GO)
\   0x100 DP  0x104 SDP  0x108 >IN  0x10C STATE  0x110 BASE
\   0x11C CURRENT  0x120 CONTEXT (16 cells)  0x160 SOURCE-A  0x164 SOURCE-L
\   0x174 VOC-LINK  0x184 SP0  0x188 RP0  0x200 POCKET  0x320 TIB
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

256 CONSTANT DP
260 CONSTANT SDP
264 CONSTANT >IN
268 CONSTANT STATE
272 CONSTANT BASE
284 CONSTANT CURRENT
288 CONSTANT CONTEXT
352 CONSTANT SOURCE-A
356 CONSTANT SOURCE-L
372 CONSTANT VOC-LINK
388 CONSTANT SP0
392 CONSTANT RP0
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

CODE DEPTH
        STR     W20 , -4 [X22] !
        LDR     W0 , 388 [X25]
        ADD     X0 , X25 , W0 , UXTW
        SUB     X0 , X0 , X22
        LSR     W20 , W0 , # 2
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
: /STRING  DUP >R - SWAP R> + SWAP ;
: WITHIN  OVER - >R - R> U< ;
: COUNT  DUP 1+ SWAP C@ ;
: MOVE   CMOVE ;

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

: SEARCH-1WORDLIST  ( addr len thread-addr -- 0 | cfa flag )
        @ DUP 0= IF DROP 2DROP 0 EXIT THEN
        SW-LFA !
        BEGIN SW-LFA @ WHILE
                2DUP SW-LFA @ L>NAME MATCH
                IF 2DROP SW-LFA @ L>NAME DUP NAME> SWAP C@ 128 AND
                   IF 1 ELSE -1 THEN EXIT
                THEN
                SW-LFA @ @ SW-LFA !
        REPEAT
        2DROP 0 ;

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

: FIND  ( str -- str 0 | cfa flag )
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

: DIGIT  ( c -- n )
        DUP [CHAR] 0 [CHAR] : WITHIN IF [CHAR] 0 - EXIT THEN
        DUP [CHAR] A [CHAR] [ WITHIN IF [CHAR] 7 - EXIT THEN
        DUP [CHAR] a [CHAR] { WITHIN IF [CHAR] W - EXIT THEN
        DROP -1 ;

: NUMBER?  ( addr len -- n f )
        DUP 0= IF 2DROP 0 0 EXIT THEN
        OVER C@ [CHAR] - = DUP >R IF 1 /STRING THEN
        DUP 0= IF R> DROP 2DROP 0 0 EXIT THEN
        0 -ROT
        BEGIN DUP WHILE
                OVER C@ DIGIT
                DUP 0< IF DROP 2DROP DROP R> DROP 0 0 EXIT THEN
                DUP BASE @ < 0= IF DROP 2DROP DROP R> DROP 0 0 EXIT THEN
                >R ROT BASE @ * R> +  -ROT
                1 /STRING
        REPEAT
        2DROP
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
                        ELSE DROP COUNT TYPE SPACE [CHAR] ? EMIT CR EXIT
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

: HEADER  ( -- )
        HALIGN ALIGN
        BL WORD ?UPPERCASE COUNT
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
        ' >BODY
        STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN ; IMMEDIATE
: IS
        ' >BODY
        STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN ; IMMEDIATE

: RECURSE  LAST @ NAME> COMPILE, ; IMMEDIATE

: IMMEDIATE  LAST @ DUP C@ 128 OR SWAP C! ;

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

: NFA-FROM-CFA  ( cfa -- nfa | 0 )
        CONTEXT
        16 0 DO
                DUP @ ?DUP IF
                        >R OVER R> NFA-IN-WID ?DUP
                        IF NIP NIP UNLOOP EXIT THEN
                THEN
                CELL+
        LOOP DROP
        DUP CURRENT @ NFA-IN-WID ?DUP IF NIP EXIT THEN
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

: PARSE  ( delim -- addr u )
        >R
        SOURCE-A @ >IN @ +  0
        BEGIN
                >IN @ SOURCE-L @ <
        WHILE
                SOURCE-A @ >IN @ + C@
                1 >IN +!
                R@ = IF R> DROP EXIT THEN
                1+
        REPEAT
        R> DROP ;

: PLACE  ( addr u dest -- )
        2DUP C!  1+ SWAP CMOVE ;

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

: GET-CURRENT  CURRENT @ ;
: SET-CURRENT  CURRENT ! ;

: LINK,  ( var -- )
        HERE OVER @ , SWAP ! ;

: #WORDLIST  ( n -- wid )
        DUP ,
        VOC-LINK LINK,
        HERE SWAP CELLS DUP ALLOT 0 FILL ;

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

VARIABLE HEAP-PTR
: ALLOCATE  ( n -- addr ior )
        ALIGNED HEAP-PTR @ SWAP OVER + HEAP-PTR ! 0 ;
: FREE  ( addr -- ior )  DROP 0 ;

VARIABLE HANDLER

: CATCH  ( xt -- n )
        SP@ >R
        HANDLER @ >R
        RP@ HANDLER !
        EXECUTE
        R> HANDLER !
        R> DROP
        0 ;

: THROW  ( n -- )
        ?DUP 0= IF EXIT THEN
        HANDLER @ DUP 0= IF DROP 0 STATE ! EXIT THEN
        RP!
        R> HANDLER !
        R> SWAP >R
        SP! DROP
        R> ;

: ABORT  -1 THROW ;

: ]  -1 STATE ! ;
: [   0 STATE ! ; IMMEDIATE

: :  HEADER SMUDGE (DOCOL) , ] ;
: ;  (UNNEST) , REVEAL  0 STATE ! ; IMMEDIATE

: IF     ['] ?BRANCH COMPILE,  HERE  0 , ; IMMEDIATE
: THEN   HERE OVER - SWAP ! ; IMMEDIATE
: ELSE   ['] BRANCH COMPILE,  HERE  0 ,  SWAP  HERE OVER - SWAP ! ; IMMEDIATE

: BEGIN  HERE ; IMMEDIATE
: AGAIN  ['] BRANCH  COMPILE,  HERE - , ; IMMEDIATE
: UNTIL  ['] ?BRANCH COMPILE,  HERE - , ; IMMEDIATE
: WHILE  ['] ?BRANCH COMPILE,  HERE  0 , SWAP ; IMMEDIATE
: REPEAT ['] BRANCH  COMPILE,  HERE - ,  HERE OVER - SWAP ! ; IMMEDIATE

: DO     ['] (DO)   COMPILE,  HERE  0 , ; IMMEDIATE
: LOOP   ['] (LOOP) COMPILE,  DUP 4 + HERE - ,  HERE OVER - SWAP ! ; IMMEDIATE

: \  SOURCE-L @ >IN ! ; IMMEDIATE
: (
        BEGIN
                >IN @ SOURCE-L @ < 0= IF EXIT THEN
                SOURCE-A @ >IN @ + C@
                1 >IN +!
                [CHAR] ) =
        UNTIL ; IMMEDIATE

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

: WORDS  ( -- )
        0 WCOL ! CR
        CONTEXT @ DUP VOC#THREADS 0
        DO
                DUP I CELLS +
                BEGIN @ DUP WHILE
                        DUP L>NAME .ID
                REPEAT DROP
        LOOP DROP CR ;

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

: QUIT
        BEGIN
                0 HANDLER !
                CR QUERY
                ['] INTERPRET CATCH
                ?DUP IF ." err " . CR 0 STATE ! THEN
                STATE @ 0= IF SPACE ." ok" THEN
        AGAIN ;

: COLD
        10 BASE !
        0 STATE !
        262144 HEAP-PTR !
        ." Win32ForthZ tkernel" CR
        QUIT ;

' (S") RESOLVES <(S")>
' (.") RESOLVES <(.")>

VARIABLE TV
42 CONSTANT ANSWER

HERE-T ORIGIN -  ORIGIN 12 + !-T
HERE-H ORIGIN SSEPARATION + -  ORIGIN 20 + !-T
HERE-T DP !-T
HERE-H SDP !-T
10 BASE !-T
0 STATE !-T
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

' COLD ORIGIN 28 + !-T
' (DODOES-GO) ORIGIN 192 + !-T
262144 ' HEAP-PTR >BODY !-T

CR ." Target HERE-T: " HERE-T ORIGIN - . CR
CR ." Target HERE-H: " HERE-H ORIGIN SSEPARATION + - . CR
CR ." ENTRY: " ORIGIN 28 + @-T . CR
CR ." stack: " DEPTH . CR
.UNRESOLVED

HIMAGE HERE-H ORIGIN SSEPARATION + - IMAGE HERE-T ORIGIN - DUAL-SAVE build/tkernel.img

CR HERE-T ORIGIN - . ." bytes dictionary + "
HERE-H ORIGIN SSEPARATION + - . ." bytes heads written to build/tkernel.img" CR
