\ META.FTH — slim metacompiler for Win32ForthZ
\ Public domain. Lineage: Win32Forth Meta.f (Andrew McKewan, November 1995).
\
\ Host DOES>/INCLUDED/POSTPONE/VOCABULARY and the infix assembler must already
\ be present. Does not FLOAD original Fkernel.f (x86). Target NEXT uses X25
\ (image-relative code addresses), not the host x27 W^X code origin.

ONLY FORTH ALSO DEFINITIONS

VOCABULARY META
VOCABULARY TARGET
VOCABULARY TRANSITION
VOCABULARY FORWARD

' META        >WORDLIST CONSTANT META-WORDLIST
' TARGET      >WORDLIST CONSTANT TARGET-WORDLIST
' FORWARD     >WORDLIST CONSTANT FORWARD-WORDLIST
' TRANSITION  >WORDLIST CONSTANT TRANSITION-WORDLIST

: IN-FORTH        ONLY FORTH ALSO DEFINITIONS ;
: IN-META         ONLY FORTH ALSO META ALSO DEFINITIONS ;
: IN-TRANSITION
        FORWARD-WORDLIST TARGET-WORDLIST TRANSITION-WORDLIST 3 SET-ORDER ;

IN-META

\ Host CREATE/CONSTANT stay visible; this kernel does not SMUDGE, so a
\ META word named CREATE cannot compile the host CREATE by name.
: HCREATE    CREATE ;
: HCONSTANT  CONSTANT ;

157 CONSTANT #THREADS

\ Loaded-image room (original Meta.f sizes). The kernel body itself stays
\ under /IMAGE; the gap between AACTUAL and SSEPARATION is where AutoLoad,
\ the assembler, and this file compile when that image rebuilds itself.
0 VALUE ORIGIN
1024 768 * VALUE SSEPARATION
1024 700 * VALUE APPSIZE
1024 400 * VALUE SYSSIZE

65536 CONSTANT /IMAGE
/IMAGE ALLOCATE DROP VALUE IMAGE    IMAGE  /IMAGE ERASE
/IMAGE ALLOCATE DROP VALUE HIMAGE   HIMAGE /IMAGE ERASE

\ DUAL-SAVE always parses the filename in the source line. A nonzero
\ META-OUT-U selects a different file so a running image is not overwritten.
\ The name is copied: S" leaves a pointer into TIB, and the next line refills it.
CREATE META-OUT-NAME  260 ALLOT
VARIABLE META-OUT-A
VARIABLE META-OUT-U
: META-OUT  ( a u -- )
        DUP 259 > IF DROP 259 THEN
        DUP META-OUT-U !
        META-OUT-NAME SWAP MOVE
        META-OUT-NAME META-OUT-A ! ;

VARIABLE DP-T   ORIGIN               DP-T !
VARIABLE DP-H   ORIGIN SSEPARATION + DP-H !

: ORG   ( taddr -- )  DUP TO ORIGIN  DP-T !
        ORIGIN SSEPARATION + DP-H ! ;

: THERE   ( taddr -- addr )     ORIGIN -  IMAGE +  ;
: C@-T    ( taddr -- char )     THERE C@ ;
: W@-T    ( taddr -- word )     THERE W@ ;
: @-T     ( taddr -- n )        THERE @  ;
: C!-T    ( char taddr -- )     THERE C! ;
: W!-T    ( word taddr -- )     THERE W! ;
: !-T     ( n taddr -- )        THERE !  ;
: HERE-T  ( -- taddr )          DP-T @   ;
: ALLOT-T ( n -- )              DP-T +!  ;
: C,-T    ( char -- )           HERE-T C!-T   1 DP-T +!  ;
: W,-T    ( w -- )              DUP C,-T  8 RSHIFT C,-T  ;
: ,-T     ( n -- )              HERE-T  !-T   4 DP-T +!  ;
: S,-T    ( addr len -- )
        BEGIN DUP WHILE  OVER C@ C,-T  1 /STRING  REPEAT 2DROP ;

: ALIGN   HERE-T ALIGNED HERE-T - ALLOT-T ;

: ADDR-H  ( taddr -- addr )     ORIGIN SSEPARATION + -  HIMAGE +  ;
: C@-H    ( taddr -- char )     ADDR-H C@ ;
: W@-H    ( taddr -- word )     ADDR-H W@ ;
: @-H     ( taddr -- n )        ADDR-H @  ;
: C!-H    ( char taddr -- )     ADDR-H C! ;
: W!-H    ( word taddr -- )     ADDR-H W! ;
: !-H     ( n taddr -- )        ADDR-H !  ;
: HERE-H  ( -- taddr )          DP-H @   ;
: ALLOT-H ( n -- )              DP-H +!  ;
: C,-H    ( char -- )           HERE-H C!-H   1 DP-H +!  ;
: W,-H    ( w -- )              DUP C,-H  8 RSHIFT C,-H  ;
: ,-H     ( n -- )              HERE-H  !-H   4 DP-H +!  ;
: S,-H    ( addr len -- )
        BEGIN DUP WHILE  OVER C@ C,-H  1 /STRING  REPEAT 2DROP ;

: HALIGN   HERE-H ALIGNED HERE-H - ALLOT-H ;

: DUAL-SAVE  ( Haddr Hlen Daddr Dlen -<filename>- )
        BL WORD COUNT
        META-OUT-U @ IF 2DROP META-OUT-A @ META-OUT-U @ THEN
        SAVE2
        IF ." Cannot write image" CR THEN ;

' HERE-T SET-CODE-HERE
' C,-T   SET-CODE-C,
' ,-T    SET-CODE-D,
' C!-T   SET-CODE-C!
' !-T    SET-CODE-D!
' C@-T   SET-CODE-C@
' @-T    SET-CODE-D@

ASSEMBLER DEFINITIONS
\ IP and CFA cells live in the RW image (X25). Native CODE is executed
\ from the RX view (X27) of the same offsets (Apple Silicon W^X).
: NEXT
  A;
  LDR  W0 , [X19] , # 4
  ADD  X21 , X25 , W0 , UXTW
  LDR  W0 , [X21]
  ADD  X1 , X27 , W0 , UXTW
  BR   X1
  A; ;
META DEFINITIONS

: ?CONDITION  ( f -- )
        TRUE - IF ." conditionals not paired" CR THEN ;

: ?>MARK      ( -- f addr )   TRUE   HERE-T   0 ,-T   ;
: ?>RESOLVE   ( f addr -- )   HERE-T OVER - SWAP !-T   ?CONDITION ;
: ?<MARK      ( -- f addr )   TRUE   HERE-T   ;
: ?<RESOLVE   ( f addr -- )   HERE-T - ,-T   ?CONDITION   ;

VARIABLE FORWARD-LINK   0 FORWARD-LINK !

: MAKE-CODE     ( pfa -- )  @ ,-T   ;

: LINK-BACKWARDS ( pfa -- )
        HERE-T OVER @ ,-T   SWAP !   ;

: RESOLVED?     ( pfa -- f )  CELL+ @   ;

: DO-FORWARD
        DOES>   DUP RESOLVED?
                IF  MAKE-CODE  ELSE  LINK-BACKWARDS  THEN ;

: (FORWARD)    ( taddr -- )
        GET-CURRENT >R
        FORWARD-WORDLIST SET-CURRENT
        CREATE
          , ( taddr )
          0 , ( resolved flag )
          HERE FORWARD-LINK @ , FORWARD-LINK !
        DO-FORWARD
        R> SET-CURRENT ;

: FORWARD:  ( -- )      0 (FORWARD) ;

: UNDEFINED   ( -- )    HERE-T  (FORWARD)  0 ,-T  ;

CREATE FORTH-THREADS  #THREADS CELLS ALLOT
       FORTH-THREADS  #THREADS CELLS ERASE

: THREAD        ( addr len -- 'thread )
                #THREADS #HASH FORTH-THREADS +  ;

VARIABLE HEADS  HEADS ON
: |   HEADS OFF ;

VARIABLE LAST-H
VARIABLE OFA-H
VARIABLE OFAING   TRUE OFAING !

: VIEW,  0 ,-H ;

: ALIGN-HEADER  ( len -- )
        1+ HERE-H +  DUP ALIGNED  SWAP - ALLOT-H ;

: HEADER   ( -- )
        HALIGN
        ALIGN
        BL WORD ?UPPERCASE COUNT
        HEADS @
        IF      HERE-H OFA-H !          \ OFA
                -1 ,-H
                DUP ALIGN-HEADER
                2DUP S,-H               \ name
                HERE-H LAST-H !         \ nfa
                DUP C,-H                \ count
                VIEW,
                THREAD  DUP @  HERE-H ROT !  ,-H   \ lfa
                HERE-T ,-H              \ cfa pointer
        ELSE
                2DROP HEADS ON
        THEN  ;

VARIABLE TARGET-LINK    0 TARGET-LINK !

: DO-TARGET  DOES> MAKE-CODE ;

: TARGET-CREATE   ( -- )
        >IN @ HEADER >IN !
        TARGET DEFINITIONS
        CREATE
          HERE-T ,
          HERE TARGET-LINK @ , TARGET-LINK !
        DO-TARGET
        META DEFINITIONS ;

: RECREATE   ( -- )  >IN @   TARGET-CREATE   >IN !   ;

: INIT-ASSEMBLER  ( -- )
        INIT-ASM  ASSEMBLER DEFINITIONS ;

: CODE  ( -- )
        TARGET-CREATE
        HERE-T CELL+ ,-T
        HERE-T OFA-H @ !-H
        INIT-ASSEMBLER ;

: NCODE  CODE ;

: LABEL   ( -- )
        ALIGN
        0 OFA-H !
        INIT-ASSEMBLER
        HERE-T HCONSTANT ;

ASSEMBLER DEFINITIONS
: END-CODE   A;  IN-META ;
: C;   END-CODE  ;
META DEFINITIONS

: FIND&EXECUTE  ( addr len wordlist -- )
        >R 2DUP R> SEARCH-WORDLIST
        0= IF TYPE SPACE [CHAR] ? EMIT CR EXIT THEN
        -ROT 2DROP EXECUTE ;

: DEFERRED  ( wordlist -- )
        BL WORD COUNT POSTPONE SLITERAL
        POSTPONE LITERAL
        POSTPONE FIND&EXECUTE ;

: [TARGET]  ( -- )  TARGET-WORDLIST    DEFERRED ; IMMEDIATE
: [LABEL]   ( -- )  ASSEMBLER-WORDLIST DEFERRED ; IMMEDIATE

: DEFINED-IN  ( wordlist -- xt )
        BL WORD COUNT ROT SEARCH-WORDLIST
        0= IF ." missing" CR 0 THEN ;

: 'T   ( -- xt )   TARGET-WORDLIST  DEFINED-IN ;
: 'F   ( -- xt )   FORWARD-WORDLIST DEFINED-IN ;

: [FORWARD]   ( -- )    'F COMPILE, ;   IMMEDIATE

: T:   TRANSITION DEFINITIONS  META  :  ;
: T;   POSTPONE ;  META DEFINITIONS ; IMMEDIATE

: [TRANSITION]  TRANSITION-WORDLIST DEFINED-IN COMPILE, ; IMMEDIATE

T: (   POSTPONE (   T;
T: \   POSTPONE \   T;

: STRING,-T     [CHAR] " PARSE  DUP C,-T  S,-T  0 C,-T  ALIGN  ;

FORWARD: <(.")>
T: ."   [FORWARD]  <(.")>   STRING,-T   T;

FORWARD: <(S")>
T: S"    [FORWARD] <(S")>   STRING,-T   T;

VARIABLE VOC-LINK-T
FORWARD: <VOCABULARY>

: VOCABULARY   ( -- )
        TARGET-CREATE
        [LABEL] DOVOC ,-T
        #THREADS ,-T
        HERE-T  VOC-LINK-T @ ,-T   VOC-LINK-T !
        #THREADS 0 DO  0 ,-T  LOOP ;

: IMMEDIATE   ( -- )
        LAST-H @  DUP C@-H 128 OR  SWAP C!-H ;

VARIABLE STATE-T

T: [COMPILE]   'T EXECUTE    T;

: >BODY-T  4 + ;

T: IF      [TARGET] ?BRANCH  ?>MARK   T;
T: THEN    ?>RESOLVE    T;
T: ELSE    [TARGET]  BRANCH  ?>MARK   2SWAP ?>RESOLVE   T;

T: BEGIN   ?<MARK   T;
T: AGAIN   [TARGET]  BRANCH  ?<RESOLVE   T;
T: UNTIL   [TARGET] ?BRANCH  ?<RESOLVE   T;
T: WHILE   [TARGET] ?BRANCH  ?>MARK  2SWAP  T;
T: REPEAT  [TARGET]  BRANCH  ?<RESOLVE  ?>RESOLVE   T;

T: DO      [TARGET] (DO)     ?>MARK   T;
T: LOOP    [TARGET] (LOOP)   2DUP CELL+   ?<RESOLVE   ?>RESOLVE   T;

T: LITERAL   ( n -- )   [TARGET] LIT  ,-T   T;
T: [CHAR]    ( -- )     CHAR        [TRANSITION] LITERAL   T;
T: [']       ( -- )     'T >BODY @  [TRANSITION] LITERAL   T;

: USER  ( n -- )
        RECREATE   [LABEL] DOUSER ,-T
        DUP ,-T   HCONSTANT ;

: CREATE  ( -- )
        RECREATE  [LABEL] DOVAR ,-T
        HERE-T HCONSTANT  ;

: VARIABLE  ( -- )
        CREATE   0 ,-T   ;

: CONSTANT   ( n -- )
        RECREATE   [LABEL] DOCON ,-T
        DUP ,-T   HCONSTANT   ;

FORTH VARIABLE T-IN META
: TOKEN  ( -- addr )
        BEGIN   >IN @ T-IN !
                BL WORD  DUP C@ 0=
        WHILE   DROP REFILL  0= IF ." eof in definition" CR  STATE-T OFF  POCKET EXIT THEN
        REPEAT  ?UPPERCASE ;

: ]   ( -- )
        STATE-T ON   IN-TRANSITION
        BEGIN   TOKEN FIND
                IF      EXECUTE
                \ Library NUMBER? returns a double. Literals are one cell.
                ELSE    COUNT (SINGLE-NUMBER?)
                        IF      [TRANSITION] LITERAL
                        ELSE    2DROP
                                T-IN @ >IN !
                                BL WORD COUNT TYPE SPACE ." ?" CR
                                T-IN @ >IN !
                                UNDEFINED
                        THEN
                THEN
                STATE-T @ 0=
        UNTIL   ;

T: [   IN-META   STATE-T OFF   T;
T: ;   [TARGET] UNNEST   [TRANSITION] [   T;
T: EXIT  [TARGET] UNNEST   T;
T: DOES>  [TARGET] (DOES)  T;

: LOCAL  ( n -- )
        TARGET-CREATE
        [LABEL] LOCAL@  ,-T
        1+ -4 * ,-T
        [LABEL] LOCAL!  ,-T
        [LABEL] LOCAL+! ,-T  ;

: '            'T >BODY @   ;
: ,           ,-T ;
: W,         W,-T ;
: C,         C,-T ;
: HERE     HERE-T ;
: ALLOT   ALLOT-T  ;
: ,"    STRING,-T ;
: >BODY   >BODY-T ;

0 VALUE #UNRESOLVED

: .UNRESOLVED   ( -- )
        0 TO #UNRESOLVED
        FORWARD-LINK
        BEGIN   @ DUP
        WHILE   DUP 2 CELLS - RESOLVED? 0=
                IF      1 +TO #UNRESOLVED
                THEN
        REPEAT  DROP
        #UNRESOLVED
        IF      ." unresolved: " #UNRESOLVED . CR
        ELSE    ." No words Unresolved" CR
        THEN    ;

: FIND-UNRESOLVED   ( -- cfa f )
        'F    DUP  >BODY RESOLVED?     ;

: RESOLVE   ( taddr cfa -- )
        >BODY   2DUP TRUE OVER CELL+ !   @
        BEGIN   DUP
        WHILE   2DUP @-T   -ROT SWAP !-T
        REPEAT  2DROP  !   ;

: RESOLVES   ( taddr -- )
        FIND-UNRESOLVED
        IF      2DROP
        ELSE    RESOLVE
        THEN   ;

\ Must be last: after this, host ":" is hidden in META.
: :   TARGET-CREATE  [LABEL] DOCOL ,-T   ]  ;

CR ." Metacompiler Loaded" CR
