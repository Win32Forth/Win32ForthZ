\ META-RUN-X64.FTH — metacompile build/tkernel-x64.img.
\ Run from the Win32ForthZ git root, after COLD, on the ARM64 image.
\ Does not switch to ONLY FORTH before tkernel.fth: CODE must stay
\ the META word. Host ":" is hidden once meta.fth finishes.
\
\ Interpret-mode IF does not skip the following source. KEEP-DUAL is
\ compiled with the host colon, before meta.fth redefines CONSTANT,
\ so the branch and the constant are real host words. DEFINED leaves
\ (xt flag). Host SEARCH-WORDLIST cannot see DUAL-SAVE.

S" Win32ForthZ/Kernel/asmx64.fth" INCLUDED
' : CONSTANT HOST-COLON
: KEEP-DUAL
    0= IF ." no DUAL-SAVE" CR BYE THEN
    ['] CONSTANT EXECUTE ;
S" Win32ForthZ/Kernel/meta.fth" INCLUDED
S" build/tkernel-x64.img" META-OUT
DEFINED DUAL-SAVE KEEP-DUAL OLD-DUAL-SAVE
." host DUAL-SAVE saved" CR
IN-META
HOST-COLON EXECUTE DUAL-SAVE
  X64-BAD @ IF
    ." x64 assembler errors: " X64-BAD @ . CR
    ." image not written" CR
    2DROP 2DROP BL WORD DROP
    EXIT
  THEN
  OLD-DUAL-SAVE EXECUTE ;

S" Win32ForthZ/Kernel/tkernel.fth" INCLUDED
." x64-bad " X64-BAD @ . CR
BYE
