\ COMPAT.FTH — tkernel words original Win32Forth Library files expect
\ Public domain. Originals in this folder are not trimmed. Win32/x86
\ pieces are stubbed so the portable EXTEND.F sources can FLOAD.

DECIMAL

16 CONSTANT #VOCS
260 CONSTANT MAX-PATH
255 CONSTANT MAXCOUNTED

VARIABLE DEFER-LIST  DEFER-LIST OFF

: '"'  34 ;
: '''  39 ;

: ((  ( -- )
        BEGIN
                BL WORD COUNT
                2DUP S" ))" COMPARE 0= IF 2DROP EXIT THEN
                NIP 0= IF REFILL 0= ABORT" missing ))" THEN
        AGAIN ; IMMEDIATE

: \S  BEGIN REFILL 0= UNTIL ; IMMEDIATE

\ _?CR is redefined once GETXY exists. Primutil's _M?CR calls that word.
: SET-CONSIZE  2DROP ;

VARIABLE ?LOADING  ?LOADING ON
0 VALUE SOURCE-ID
0 VALUE SCREENDELAY
0 VALUE SYS-WARNING?
FALSE VALUE IN-SYSTEM?
0 VALUE TRANSIENT-PTR
0 VALUE ?:M

VARIABLE CSP
: !CSP  SP@ CSP ! ;
: ?CSP  ;
: SP-CLEAR  BEGIN DEPTH 0 > WHILE DROP REPEAT ;

VARIABLE [UNKNOWN]

: 3DROP  DROP DROP DROP ;
: CELL-  4 - ;
: BOUNDS  OVER + SWAP ;
: ERASE  0 FILL ;
: BLANK  BL FILL ;
: TOGGLE  OVER @ XOR SWAP ! ;
: C+!   DUP C@ ROT + SWAP C! ;
: BETWEEN  1+ WITHIN ;
: 0MAX  0 MAX ;
: UMIN  2DUP U< IF DROP ELSE NIP THEN ;
: UMAX  2DUP U< IF NIP ELSE DROP THEN ;
: U>    SWAP U< ;
: S>D   DUP 0< ;

: D+  ( d1 d2 -- d )
        >R SWAP >R + DUP R> U< 1 AND R> + + ;

: DNEGATE  SWAP INVERT SWAP INVERT 1 0 D+ ;
: DABS     DUP 0< IF DNEGATE THEN ;
: D>S      DROP ;

: U/MOD ( u n -- rem quot )
        2DUP U/ DUP >R * - R> ;

: UM*     * 0 ;
: UM/MOD  NIP U/MOD ;
: M+      S>D D+ ;

: W@  @ 65535 AND ;
: W!  OVER 255 AND OVER C!  SWAP 8 RSHIFT SWAP 1+ C! ;
: W,  DUP C,  8 RSHIFT C, ;

: 2OVER  2>R 2DUP 2R> 2SWAP ;
: 3DUP   DUP 2OVER ROT ;

: PICK  ( n -- x )
        DUP 0= IF DROP DUP EXIT THEN
        DUP 1 = IF DROP OVER EXIT THEN
        CELLS SP@ + CELL+ @ ;

: SCAN  ( addr len char -- addr' len' )
        >R
        BEGIN DUP WHILE
                OVER C@ R@ = IF R> DROP EXIT THEN
                1 /STRING
        REPEAT R> DROP ;

: SKIP  ( addr len char -- addr' len' )
        >R
        BEGIN DUP WHILE
                OVER C@ R@ <> IF R> DROP EXIT THEN
                1 /STRING
        REPEAT R> DROP ;

: UPPER  ( addr len -- )
        BEGIN DUP WHILE
                OVER DUP C@ DUP [CHAR] a [CHAR] { WITHIN
                IF 32 - SWAP C! ELSE 2DROP THEN
                1 /STRING
        REPEAT 2DROP ;

: "CLIP"  0 MAX MAXCOUNTED MIN ;

CREATE NEWBUF  260 ALLOT
: NEW$  NEWBUF ;

: (("))  R> COUNT 2DUP + 1+ ALIGNED >R ;

CREATE PICTBUF  80 ALLOT
VARIABLE HLD

: <#    PICTBUF 80 + HLD ! ;
: HOLD  -1 HLD +!  HLD @ C! ;
: SIGN  0< IF [CHAR] - HOLD THEN ;
: #     BASE @ U/MOD SWAP DUP 9 > IF 7 + THEN [CHAR] 0 + HOLD ;
: #S    BEGIN # DUP 0= UNTIL ;
: #>    DROP HLD @  PICTBUF 80 + OVER - ;

: 0>  0 > ;
: ?  @ . ;
: SPACES  DUP 0> IF 0 DO BL EMIT LOOP ELSE DROP THEN ;

\ # is one cell. "0 <#" is the double idiom, so # divided the 0 and
\ left the number under the picture. .WORD then CELL+ that number and @ crashed.
: (UDIGITS) ( u -- )
        <#
        BEGIN BASE @ U/MOD SWAP
                DUP 9 > IF 7 + THEN [CHAR] 0 + HOLD
                ?DUP 0=
        UNTIL ;
: .R   ( n w -- )
        >R DUP 0< >R ABS (UDIGITS)
        R> IF [CHAR] - HOLD THEN
        HLD @ DUP PICTBUF 80 + SWAP -
        R> OVER - 0 MAX SPACES TYPE ;
: U.R  ( u w -- )
        >R (UDIGITS)
        HLD @ DUP PICTBUF 80 + SWAP -
        R> OVER - 0 MAX SPACES TYPE ;

: H.N  ( n d -- )
        BASE @ >R HEX >R 0 <# R> DUP 0> IF 0 DO # LOOP ELSE DROP THEN
        #> TYPE R> BASE ! ;
: H.   BASE @ >R HEX U. R> BASE ! ;
: H.R  BASE @ >R HEX U.R R> BASE ! ;
: H.2  2 H.N ;
: H.4  4 H.N ;
: H.8  8 H.N ;

: BINARY  2 BASE ! ;
: OCTAL   8 BASE ! ;

: ?EXEC    STATE @ ABORT" execution only" ;
: ?PAIRS   XOR ABORT" conditionals not paired" ;
: >MARK      HERE 0 , ;
: >RESOLVE   HERE OVER - SWAP ! ;
: <MARK      HERE ;
: <RESOLVE   HERE - , ;

: [COMPILE]  ' COMPILE, ; IMMEDIATE
: COMPILE    ' COMPILE, ; IMMEDIATE

: ?MISSING  ABORT" is undefined" ;
: DEFINED   BL WORD FIND ;

\ Kernel ' returns 0 on a miss. SEE then decompiles address 0.
: '        ( -- cfa )
        DEFINED 0= IF COUNT TYPE SPACE ." is undefined" CR ABORT THEN ;

: ?EXIT  POSTPONE IF POSTPONE EXIT POSTPONE THEN ; IMMEDIATE

: CASE  0 ; IMMEDIATE
: OF
        ['] OVER COMPILE, ['] = COMPILE,
        ['] ?BRANCH COMPILE, HERE 0 ,
        ['] DROP COMPILE, ; IMMEDIATE
: ENDOF
        ['] BRANCH COMPILE, HERE 0 ,
        SWAP HERE OVER - SWAP ! ; IMMEDIATE
: ENDCASE
        ['] DROP COMPILE,
        BEGIN ?DUP WHILE HERE OVER - SWAP ! REPEAT ; IMMEDIATE

: ALIAS  ( xt -<name>- )
        HEADER (DOCOL) , COMPILE, ['] UNNEST COMPILE, ;

: BODY>      4 - ;
: LINK>      4 + @ ;
: N>CFAPTR   9 + ;
: APP-HERE   HERE ;
: APP-ALLOT  ALLOT ;
: VEC-ALLOT  ALLOT ;
\ &ORIGIN and &SYS-SEPARATION are kernel address constants.
\ Original SYS-ORIGIN is the physical origin plus the head split.
\ Here the origin cell is 0, so this is the head area.
: SYS-ORIGIN ( -- a1 )
        &ORIGIN @ &SYS-SEPARATION @ + ;
: DODEFER    (DODEFER) ;
: DOCOL      (DOCOL) ;
: DOVAR      (DOVAR) ;
: DOCON      (DOCON) ;
: >IS        >BODY ;

: ,"  34 PARSE DUP C, HERE SWAP DUP ALLOT MOVE 0 C, ALIGN ;
: ?LEAVE  POSTPONE IF POSTPONE LEAVE POSTPONE THEN ; IMMEDIATE

: (SOURCE)  SOURCE-A ;
\ Win32Forth 2@ leaves the cell at a1 on top. ANS 2@ leaves a1+4 on top.
\ Class.f 2@ swap is written for the Win32Forth order, matching 2!.
: 2@        ( a1 -- d1 )  DUP CELL+ @ SWAP @ ;
: 2!        SWAP OVER ! CELL+ ! ;

: EVALUATE  ( addr len -- )
        SOURCE-A @ >R SOURCE-L @ >R >IN @ >R SOURCE-ID >R
        SOURCE-L ! SOURCE-A !  0 >IN !  -1 TO SOURCE-ID
        INTERPRET
        R> TO SOURCE-ID  R> >IN !  R> SOURCE-L !  R> SOURCE-A ! ;
: 2VARIABLE CREATE 0 , 0 , ;
: 2CONSTANT CREATE SWAP , , DOES> DUP @ SWAP CELL+ @ ;
: CELLS+    CELLS + ;
: CHARS     ;
: INCR      1 SWAP +! ;
: CINCR     DUP C@ 1+ SWAP C! ;
: W+!       DUP W@ ROT + SWAP W! ;
: LCOUNT    DUP CELL+ SWAP @ ;
: WCOUNT    DUP 2 + SWAP W@ ;
: UPC       DUP [CHAR] a [CHAR] { WITHIN IF 32 - THEN ;
: (D.)      DROP DUP ABS 0 <# #S ROT SIGN #> ;
: D=        ROT = >R = R> AND ;
: 4DROP     2DROP 2DROP ;
: do2value  (DODOES) ;
\ @(IP) is CODE in tkernel. It advances the caller's return address.
\ A colon R> would read @(IP)'s own return, not the inline operand.

: SIZESTATE  0 ;

: "TO-PATHEND"  ( a1 n1 -- a2 n2 )
        OVER 1+ C@ [CHAR] : = OVER 2 > AND
        IF 2 /STRING THEN
        BEGIN 2DUP [CHAR] \ SCAN ?DUP
        WHILE 2SWAP 2DROP 1 /STRING
        REPEAT DROP ;

: SYS-WARNING-OFF  FALSE TO SYS-WARNING? ;
: SYS-WARNING-ON   TRUE  TO SYS-WARNING? ;

CREATE FIND-BUFFER  260 ALLOT
CREATE LOADFILE     0 ,

\ Kernel NUMBER? is ( addr len -- n f ). Primutil new-number? and
\ 0xNUMBER? were written for Fkernel ( addr len -- dlo dhi f ).
\ Tick the kernel words before DOUBLE? becomes a VALUE.
\ _NUMBER stays bound to the single-cell NUMBER? compiled above.
' NUMBER? ALIAS (SINGLE-NUMBER?)
' DOUBLE? ALIAS (K-DOUBLE?)
' DOUBLE-HI ALIAS (K-DOUBLE-HI)

0 VALUE DOUBLE?
DEFER NUMBER
: _NUMBER  COUNT NUMBER? 0= ?MISSING 0 SWAP ;
' _NUMBER IS NUMBER

: NUMBER?  ( addr len -- dlo dhi true | addr len false )
        2DUP (SINGLE-NUMBER?)
        IF
                >R 2DROP R>
                (K-DOUBLE?) @
                IF (K-DOUBLE-HI) @
                ELSE DUP 0< IF -1 ELSE 0 THEN THEN
                TRUE
        ELSE
                DROP FALSE
        THEN ;

: >NUMBER  ( ud addr len -- ud addr len )
        BEGIN DUP WHILE
                OVER C@ DIGIT
                DUP 0< IF DROP EXIT THEN
                DUP BASE @ < 0= IF DROP EXIT THEN
                >R 2SWAP DROP BASE @ * R> + 0 2SWAP
                1 /STRING
        REPEAT ;

: SEARCH  ( a1 n1 a2 n2 -- a3 n3 f )
        2>R
        BEGIN DUP 2R@ NIP < 0= WHILE
                2DUP 2R@ COMPARE 0= IF 2R> 2DROP -1 EXIT THEN
                1 /STRING
        REPEAT 2R> 2DROP 0 ;

' UNNEST ALIAS _EXIT

: IN-APPLICATION  FALSE TO IN-SYSTEM? ;
: IN-SYSTEM       TRUE  TO IN-SYSTEM? ;
: >SYSTEM         IN-SYSTEM ;
: SYSTEM>         IN-APPLICATION ;
: >APPLICATION    IN-APPLICATION ;
: APPLICATION>    IN-APPLICATION ;

: VCFA>VOC   12 + ;
: VOC>VCFA   12 - ;
: VLINK>VOC   4 + ;
: VOC>VLINK   4 - ;

: >NAME  ( cfa -- nfa )
        DUP NFA-FROM-CFA ?DUP IF NIP EXIT THEN DROP [UNKNOWN] ;
: >VIEW  ( cfa -- vfa )  >NAME 1+ ;
: VIEW>  ( vfa -- cfa )  8 + @ ;

\ Kernel FORTH is DOVOC. Order.f patches FORTH's CFA to DODOES
\ (`' ROOT @ ' FORTH !`) without planting a DOES> body in VIEW.
\ Make FORTH a DOES> voc first so that patch keeps a valid VIEW.
: (VOC-DOES)  2 CELLS + CONTEXT ! ;
(DODOES) ' FORTH !
' (VOC-DOES) >BODY ' FORTH >NAME 1+ !

: .NAME  ( xt -- )
        DUP >NAME DUP [UNKNOWN] = IF DROP H. ELSE .ID DROP THEN ;

\ Fkernel CODE LARGEST. The compared value must stay on the stack:
\ > consumes it, so DUP it first. Maximum starts at 0, so a negative
\ cell never wins (same as the original signed JLE against EAX=0).
VARIABLE BEST-A
VARIABLE BEST-V
: LARGEST  ( a1 n1 -- a2 n2 )
        OVER BEST-A !
        0 BEST-V !
        0 DO
                DUP I CELLS + DUP @
                DUP BEST-V @ > IF BEST-V ! BEST-A ! ELSE 2DROP THEN
        LOOP
        DROP BEST-A @ BEST-V @ ;

VOCABULARY HIDDEN
VOCABULARY ROOT
SP-CLEAR

: VOC-ALSO ;

: ResetSrcInfo  DROP ;
80 CONSTANT COLS

\ SEE.F compiles these CFA tags; plant 0 until Class.fth / values exist.
0 CONSTANT DOVALUE
0 CONSTANT DOVALUE!
0 CONSTANT DOVALUE+!
0 CONSTANT DOLOCAL
0 CONSTANT DOLOCAL!
0 CONSTANT DOLOCAL+!
0 CONSTANT DO2VALUE!
0 CONSTANT DO2VALUE+!
0 CONSTANT DOCALL
: .M0NAME  DROP ;
: .M1NAME  DROP ;

\ SEE.F ['] tags: empty colons so the decompiler can compile.
: (IS) ;
: (Z") ;
: (C") ;
: _CASE ;
: _OF ;
: _ENDOF ;
: _ENDCASE ;
: _THEN ;
: _BEGIN ;
: _WHILE ;
: _UNTIL ;
: _REPEAT ;
: _AGAIN ;
: (;CODE) ;
\ SEE's "douser of" executes DOUSER to push the runtime it compares.
\ There is no target USER code field. -1 matches no code offset.
\ 0 would match the cell at image origin and .USER would execute it.
-1 CONSTANT DOUSER

\ Loader writes the console cursor here on every EMIT. Same cells as
\ Term.c getxy / getcolrow: x, y, cols, rows.
232 CONSTANT &CON-X
236 CONSTANT &CON-Y
240 CONSTANT &CON-COLS
244 CONSTANT &CON-ROWS

: _GETXY ( -- x y )
        &CON-X @ &CON-Y @ ;
: _GETCOLROW ( -- cols rows )
        &CON-COLS @ DUP 0= IF DROP 80 THEN
        &CON-ROWS @ DUP 0= IF DROP 24 THEN ;
: _GOTOXY    2DROP ;
\ Fkernel _COL: space out to column n, capped at the last column.
: _COL ( n -- )
        _GETCOLROW DROP 1- MIN
        _GETXY DROP -
        DUP 0> IF SPACES ELSE DROP THEN ;
: _CLS       CR ;
\ Newline without calling CR. Primutil points CR at CRTAB, which calls _CR.
: _CR        10 EMIT ;
: _START/STOP ;

DEFER START/STOP  ' _START/STOP IS START/STOP
DEFER GOTOXY      ' _GOTOXY     IS GOTOXY
DEFER GETXY       ' _GETXY      IS GETXY
DEFER GETCOLROW   ' _GETCOLROW  IS GETCOLROW
DEFER COL         ' _COL        IS COL
DEFER CLS         ' _CLS        IS CLS
DEFER PAGE        ' _CLS        IS PAGE
DEFER \N->CRLF    ' 2DROP       IS \N->CRLF
DEFER DO-;CHAIN   ' NOOP        IS DO-;CHAIN

: NUF?  ['] START/STOP CATCH ;

: CALLBACK:  ( n -<name>- )  DROP HEADER (DOCOL) , ] ;
: CALL  BL WORD DROP ; IMMEDIATE
CREATE WinConPtr  0 , 0 ,
0 CONSTANT &.WINCONSTANT

: KEY?  FALSE ;
: MS    DROP ;
: WAIT  KEY DROP ;
\ Fkernel #TAB: advance to the next multiple of n columns.
: #TAB ( n1 -- )
        DUP 0> 0= IF DROP EXIT THEN
        GETXY DROP OVER / 1+ * COL ;
\ Term.c qcr: CR when (x + n) >= cols. Kernel has < and 0=, not >=.
\ DEFER so Primutil's IS ?CR replaces this, instead of patching a colon body.
: _?CR ( n -- )
        GETXY DROP + GETCOLROW DROP < 0= IF 10 EMIT THEN ;
DEFER ?CR
' _?CR IS ?CR
: ?LINE DROP ;

CREATE DELAYS  0 W, 1 W, 18 W, 25 W, 40 W, 60 W, 90 W, 120 W, 200 W, 500 W,

: WORD-SPLIT  DUP 65535 AND SWAP 16 RSHIFT ;
\ Fkernel CODE WORD-JOIN: high in the top 16 bits, low in the bottom 16.
: WORD-JOIN  ( low high -- n )  16 LSHIFT SWAP 65535 AND OR ;
\ Fkernel CODE +OV?: true when signed n1+n2 overflows 32 bits.
: +OV?  ( n1 n2 -- f )
        2DUP XOR 0< IF 2DROP FALSE EXIT THEN
        2DUP + >R DROP 0< R@ 0< XOR R> DROP ;
\ Fkernel CODE LSCAN scans cells, not bytes. A hit leaves adr' on the cell
\ and len' counting that cell. A miss leaves len' 0.
: LSCAN  ( adr len long -- adr' len' )
        >R
        BEGIN DUP WHILE
                OVER @ R@ = IF R> DROP EXIT THEN
                SWAP CELL+ SWAP 1-
        REPEAT
        R> DROP ;
CREATE .SMAX  8 ,
VARIABLE LOADLINE
DEFER SAVE-SRC     ' NOOP IS SAVE-SRC
DEFER ?UNSAVE-SRC  ' NOOP IS ?UNSAVE-SRC

VARIABLE &HINST            0 &HINST !
VARIABLE &CMDLEN           0 , 0 ,
VARIABLE &HCON             0 &HCON !
VARIABLE &EXCEPT           0 &EXCEPT !
\ &APP-SIZE, &SYS-SIZE, and &SYS-SEPARATION are kernel address
\ constants (the cells themselves). Do not copy them into variables:
\ that hides the address and makes ! update a private cell.
CREATE &PROGNAM  MAX-PATH ALLOT  0 &PROGNAM C!

: APPINST   &HINST @ ;
: CMDLINE   0 0 ;
: _CONHNDL  0 ;

: ABS>REL ;
: REL>ABS ;
: _FREE  DROP ;

: XCALL  ( size func -- ptr )
        DUP 10 = IF DROP ALIGNED HEAP-PTR @ SWAP OVER + HEAP-PTR ! EXIT THEN
        DUP 47 = IF DROP NIP ALIGNED HEAP-PTR @ SWAP OVER + HEAP-PTR ! 0 EXIT THEN
        DROP 0 ;

\ cfa-func words stay DOVAR so `do2value! ,` plants PFA.
: CALL,  DROP ;
: DODOES  (DODOES) ;

: SYS-FLOAD  INCLUDE ;

TRUE CONSTANT EMIT?

' KEY    CONSTANT (KEY)
' EMIT   CONSTANT (EMIT)
' TYPE   CONSTANT (TYPE)
' CR     CONSTANT (CR)
' ACCEPT CONSTANT (ACCEPT)

: _KEY    (KEY) EXECUTE ;
: _EMIT   (EMIT) EXECUTE ;
: _TYPE   (TYPE) EXECUTE ;
: _CR     (CR) EXECUTE ;
: _ACCEPT (ACCEPT) EXECUTE ;

DEFER KEY    (KEY)  IS KEY
DEFER EMIT   (EMIT) IS EMIT
DEFER TYPE   (TYPE) IS TYPE
DEFER CR     (CR)   IS CR
DEFER ACCEPT (ACCEPT) IS ACCEPT

DEFER KEY?
: _KEY?  FALSE ;
' _KEY? IS KEY?

\ EKEY/EKEY? are the primitives. Primutil.f wraps KEY/KEY? with
\ _mkey/_mkey? that call EKEY/EKEY?. If EKEY is KEY, Primutil
\ forth-io makes KEY? → _mkey? → EKEY? → KEY? and SIGILLs.
: EKEY   (KEY) EXECUTE ;
: EKEY?  FALSE ;
: WINPAUSE ;
: MARKCONSOLE  2DROP 2DROP ;

SP-CLEAR
