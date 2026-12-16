\ CLASS-MAC.FTH — Mac bodies Class.fth needs. Public domain.
\ Original names and stack effects. Do not edit Class.fth.
\ Method { } locals are not compatible with UNNESTM: tkernel { }
\ compiles INIT-LOCALS and leaves the method header counts at 0.
\ Object, String, and Rectangle do not use { } inside :M.

\ Fkernel METHOD-HASH: result starts as the count. Each byte is
\ ROL 7 then XOR into the low 8 bits. A non-negative result is inverted.
\ Length 0 yields -1.

\ The count stays on the data stack. DO keeps its frame on the
\ return stack, so the accumulator cannot live there.
: METHOD-HASH  ( addr len -- hash )
        DUP 0
        ?DO
                7ROL  OVER I + C@ XOR
        LOOP
        NIP
        DUP 0< 0= IF INVERT THEN ;

\ Fkernel ((FINDM)). Returns the m0cfa cell (link + 8) and true.
: ((FINDM))  ( SelID addr -- cfa true | false )
        BEGIN
                @ DUP
        WHILE
                2DUP CELL+ @ =
                IF NIP 2 CELLS + TRUE EXIT THEN
        REPEAT
        NIP ;

\ Winlib.f IsWinConstant needs FindWin32Constant. Do not FLOAD Winlib.f.
\ FALSE leaves the string. :M then takes the selector path.
: IsWinConstant  ( str -- str false )
        FALSE ;

\ Fkernel USER MSG. (FINDM) does tempmsg$ MSG ! then -2 THROW.
VARIABLE MSG

\ Fkernel .S. Debug.f %.S lives in the BUG vocabulary.
: .S  ( -- )
        ?STACK
        DEPTH .SMAX @ MIN DUP
        IF      ." ["
                DEPTH 1- 1 .R
                ." ] "
                BEGIN
                        DUP PICK 1 .R
                        BASE @ 16 =
                        IF ." h" THEN
                        SPACE
                        1- DUP 0=
                UNTIL
        ELSE    ."  empty "
        THEN
        DROP ;

\ Fkernel ^BASE. OP is origin+368.
: ^BASE  ( -- addr )
        OP @ ;

\ SEE compiled while DOVALUE was 0. Shadow after SEE so a VALUE
\ (kernel DOCON) passes ?isVect. Constants share that code field.
(DOCON) CONSTANT DOVALUE
(DODEFER) CONSTANT DODEFER
(DOCON) CONSTANT DOCON

\ :Class and |Class compile DOES>. The kernel DOES> always plants
\ (DODOES). Plant (DOCLASS) or (DO|CLASS) when the does> body starts
\ with (BUILD) or (|BUILD). Look the name up with >NAME: msgFind is
\ installed before the classes are created. Other DOES> words stay
\ (DODOES), so FORTH is not a class.

: (DOES-CODE)  ( xt -- code )
        DUP >NAME DUP [UNKNOWN] =
        IF 2DROP (DODOES) EXIT THEN
        NFA-COUNT
        2DUP S" (BUILD)" COMPARE 0=
        IF 2DROP DROP (DOCLASS) EXIT THEN
        S" (|BUILD)" COMPARE 0=
        IF DROP (DO|CLASS) EXIT THEN
        DROP (DODOES) ;

: (DOES-CLASS)
        R@ LAST @ 1+ !
        R@ @ (DOES-CODE) LAST @ NAME> !
        R> DROP ;

: DOES>  ['] (DOES-CLASS) COMPILE, ; IMMEDIATE

\ ' msgFind IS FIND. Kernel FIND reads FIND-XT and executes it.
: IS
        '
        DUP ['] FIND =
        IF DROP FIND-XT ! EXIT THEN
        >BODY
        STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN
        ; IMMEDIATE

\ Ivar layout: CFA, offset, store-runtime, plus-runtime.
\ The [ here 8 - to doClass ] trick runs while interpreting and
\ leaves a dictionary address. Ignore that address and store the
\ class runtime. Compiling TO does not take this path.

: IV-STORE?  ( xt -- xt flag )
        DUP @  DUP (IV@) =
        OVER (IVC@) = OR
        OVER (IVW@) = OR
        OVER (IVD@) = OR
        NIP ;

: TO
        '
        STATE @ 0=
        IF
                DUP ['] DOCLASS =
                IF DROP DROP (DOCLASS) ['] DOCLASS >BODY ! EXIT THEN
                DUP ['] DO|CLASS =
                IF DROP DROP (DO|CLASS) ['] DO|CLASS >BODY ! EXIT THEN
        THEN
        DUP @ (LOCAL@) =
        IF >BODY CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN EXIT THEN
        IV-STORE?
        IF >BODY CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN EXIT THEN
        >BODY
        STATE @ IF (LIT) COMPILE, , ['] ! COMPILE, ELSE ! THEN
        ; IMMEDIATE

: +TO
        '
        DUP @ (LOCAL@) =
        IF >BODY CELL+ CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN EXIT THEN
        IV-STORE?
        IF >BODY CELL+ CELL+
           STATE @ IF COMPILE, ELSE EXECUTE THEN EXIT THEN
        >BODY
        STATE @ IF (LIT) COMPILE, , ['] +! COMPILE, ELSE +! THEN
        ; IMMEDIATE

\ Fkernel LOCALS|. PARMS, INPARMS, and LOCFLG are variables here.
: REVERSEARGS  ( -- )
        INPARMS @ ?DUP
        IF
                2/ 0
                ?DO
                        PARMLIST I 1+ NAME-MAX-CHARS 1+ * +
                        PARMLIST NAME-MAX-CHARS 1+ MOVE
                        PARMLIST INPARMS @ I - NAME-MAX-CHARS 1+ * +
                        PARMLIST I 1+ NAME-MAX-CHARS 1+ * +
                        NAME-MAX-CHARS 1+ MOVE
                        PARMLIST
                        PARMLIST INPARMS @ I - NAME-MAX-CHARS 1+ * +
                        NAME-MAX-CHARS 1+ MOVE
                LOOP
        THEN ;

: LOCALS|  ( -- )
        ?COMP
        PARMS @ IF ." Locals may be defined only once per definition." CR ABORT THEN
        0 PARMS !
        0 INPARMS !
        1 LOCFLG !
        BEGIN
                BL WORD COUNT 2DUP UPPER
                OVER C@ [CHAR] | <>
        WHILE
                (LOCAL)
        REPEAT
        2DROP
        PARMS @ IF PARMS, THEN
        REVERSEARGS
        ; IMMEDIATE
