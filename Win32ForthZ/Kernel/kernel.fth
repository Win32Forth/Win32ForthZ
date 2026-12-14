\ Win32ForthZ high-level kernel
\ Public domain. Lineage: Win32Forth 4.2 (McKewan / Zimmer).
\ Interpreted at boot after CODE words are installed.
\
\ Host additions for the assembler / Meta.f: ALIGN, tick, ['] [CHAR],
\ interpret-only ."  (PARSE TYPE), WORDLIST and search-order words.
\ FIND walks CONTEXT; numbers accept a $ hex prefix (see forth.s).

32 CONSTANT BL
0 CONSTANT FALSE
-1 CONSTANT TRUE
4 CONSTANT CELL

: SPACE  BL EMIT ;

: DECIMAL  10 BASE ! ;
: HEX      16 BASE ! ;

: ABS  DUP 0< IF NEGATE THEN ;

: SQUARE  DUP * ;

: 0<>  0= 0= ;
: U>  SWAP U< ;
: ALIGNED  3 + -4 AND ;
: ALIGN  HERE ALIGNED HERE - ALLOT ;

: '  BL WORD FIND 0= IF DROP 0 THEN ;
' LIT CONSTANT (LIT)
: LITERAL  STATE @ IF (LIT) COMPILE, , THEN ; IMMEDIATE
: [']  ' (LIT) COMPILE, , ; IMMEDIATE
: CHAR  BL WORD COUNT DROP C@ ;
: [CHAR]  CHAR (LIT) COMPILE, , ; IMMEDIATE
: COMPILE  BL WORD FIND DROP COMPILE, ; IMMEDIATE

: ."  34 PARSE TYPE ; IMMEDIATE

: WORDLIST  ( -- wid )
  SYS-HERE  157 CELLS SYS-ALLOT  DUP 157 CELLS 0 FILL ;

: GET-ORDER  ( -- widn ... wid1 n )
  0  16 0 DO
    CONTEXT 15 I - CELLS + @ ?DUP IF SWAP 1+ THEN
  LOOP ;

: SET-ORDER  ( widn ... wid1 n -- )
  CONTEXT DUP 16 CELLS 0 FILL DROP
  DUP 0= IF DROP EXIT THEN
  0 DO CONTEXT I CELLS + ! LOOP ;

: ALSO  GET-ORDER OVER SWAP 1+ SET-ORDER ;
: PREVIOUS  GET-ORDER DUP IF NIP 1- THEN SET-ORDER ;
: ONLY  0 SET-ORDER ;
: DEFINITIONS  CONTEXT @ CURRENT ! ;
: FORTH  FORTH-WORDLIST CONTEXT ! ;
