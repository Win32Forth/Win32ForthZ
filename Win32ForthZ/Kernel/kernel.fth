\ Win32ForthZ high-level kernel
\ Public domain. Lineage: Win32Forth 4.2 (McKewan / Zimmer).
\ Interpreted at boot after CODE words are installed.

32 CONSTANT BL
0 CONSTANT FALSE
-1 CONSTANT TRUE
4 CONSTANT CELL

: SPACE  BL EMIT ;

: DECIMAL  10 BASE ! ;
: HEX      16 BASE ! ;

: ABS  DUP 0< IF NEGATE THEN ;

: SQUARE  DUP * ;
