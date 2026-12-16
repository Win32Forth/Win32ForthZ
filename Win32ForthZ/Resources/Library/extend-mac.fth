\ EXTEND-MAC.FTH — FLOAD portable Win32Forth 4.2 Library files on tkernel
\ Public domain. Load order follows Archive/.../EXTEND.F without Win32 GUI,
\ x86 assembler, CALLBACK, or GENERIC.F. Originals are not trimmed.

INCLUDE Win32ForthZ/Resources/Library/Compat.fth
INCLUDE Win32ForthZ/Resources/Library/Version.f
INCLUDE Win32ForthZ/Resources/Library/Primutil.f  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/START-STOP.F
INCLUDE Win32ForthZ/Resources/Library/Nforget.f  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/POINTER.F
INCLUDE Win32ForthZ/Resources/Library/DTHREAD.F  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/Order.f
INCLUDE Win32ForthZ/Resources/Library/MODULE.F
INCLUDE Win32ForthZ/Resources/Library/CTYPE.F
INCLUDE Win32ForthZ/Resources/Library/INTERPIF.F
INCLUDE Win32ForthZ/Resources/Library/TRANSIT.F
INCLUDE Win32ForthZ/Resources/Library/Fcases.f  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/ASSERT.F
INCLUDE Win32ForthZ/Resources/Library/PRIMHASH.F
INCLUDE Win32ForthZ/Resources/Library/SEE.F  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/BUILD.F
INCLUDE Win32ForthZ/Resources/Library/Later.f

\ WORDS.F stays in the tree untrimmed. Locals and DO compile cleanly
\ (tlocals-test), but loading WORDS.F still aborts inside : WORDS —
\ after the inner ELSE, FIND no longer sees the kernel word CONTEXT
\ ("CONTEXT is undefined"). The temporary WORDS below does not use locals.
\ INCLUDE Win32ForthZ/Resources/Library/WORDS.F
0 PARMS !
RESET-STACKS

CREATE W-POCKET MAXSTRING ALLOT
VARIABLE W-CNT

: W-MATCH?  ( nfa -- nfa f )
        W-POCKET C@ 0= IF TRUE EXIT THEN
        DUP NFA-COUNT DUP 32 U> IF 2DROP 0 EXIT THEN
        W-POCKET COUNT SEARCH NIP NIP ;

RESET-STACKS
: (WLIST)  ( voc -- )
        DUP VOC#THREADS
        DUP 1 512 WITHIN 0= IF 2DROP EXIT THEN
        0
        BEGIN 2DUP > WHILE
                2 PICK OVER CELLS +
                BEGIN @ DUP WHILE
                        (SYS-LFA?) 0= IF DROP 0
                        ELSE DUP L>NAME
                             DUP C@ 63 AND 1 32 WITHIN
                             IF W-MATCH?
                                IF .ID  1 W-CNT +!
                                ELSE DROP THEN
                             ELSE 2DROP 0 THEN
                        THEN
                REPEAT DROP
                1+
        REPEAT 2DROP DROP ;

RESET-STACKS
: WORDS  ( -<optional_name>- )
        0 W-CNT !
        0 WCOL !
        W-POCKET OFF
        BL WORD ?UPPERCASE C@
        IF POCKET COUNT W-POCKET PLACE THEN
        CONTEXT @ ['] (WLIST) CATCH IF DROP THEN
        CR ." Displayed " W-CNT @ U. ." words" CR ;

\ ENVIRON.F currently SIGSEGVs at INCLUDE return (ENVIRONMENT
\ voc + ANS 2CONSTANTs). Load it later; WORDS does not need it.
\ INCLUDE Win32ForthZ/Resources/Library/ENVIRON.F
RESET-STACKS

CR .( extend-mac loaded) CR
