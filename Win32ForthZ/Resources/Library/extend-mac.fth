\ EXTEND-MAC.FTH — FLOAD portable Win32Forth 4.2 Library files on tkernel
\ Public domain. Load order follows Archive/.../EXTEND.F without Win32 GUI,
\ x86 assembler, CALLBACK, or GENERIC.F. Originals are not trimmed.

INCLUDE Win32ForthZ/Resources/Library/Compat.fth
INCLUDE Win32ForthZ/Resources/Library/Version.f
INCLUDE Win32ForthZ/Resources/Library/Primutil.f  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/START-STOP.F
INCLUDE Win32ForthZ/Resources/Library/Nforget.f  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/POINTER.F
INCLUDE Win32ForthZ/Resources/Library/DBGSRC1.F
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
\ Debug.f ticks Fkernel names. tkernel uses UNNEST / UNNESTP.
' UNNEST CONSTANT 'EXIT
synonym EXITP UNNESTP
synonym _EXIT UNNEST
synonym EXITM UNNESTM
: &LOCAL  0 ;
INCLUDE Win32ForthZ/Resources/Library/Debug.f  SP-CLEAR
INCLUDE Win32ForthZ/Resources/Library/BUILD.F
INCLUDE Win32ForthZ/Resources/Library/Later.f
INCLUDE Win32ForthZ/Resources/Library/KEYBOARD.F

\ Original WORDS.F. Optional name, CONSTANTS, with-address, on-allwords.
INCLUDE Win32ForthZ/Resources/Library/WORDS.F

\ Class.fth is the portable class language. Class-mac.fth is the Mac
\ bodies (METHOD-HASH, DOES>, TO, ivar runtimes are in the kernel).
\ FLOAT.F stays out: code >fregs is x86 FPU (fwait, frstor, fstcw),
\ and the file starts with ANEW and fcall postpone call.
INCLUDE Win32ForthZ/Resources/Library/Class-mac.fth
INCLUDE Win32ForthZ/Resources/Library/Class.fth

INCLUDE Win32ForthZ/Resources/Library/ENVIRON.F
RESET-STACKS

\ The Windows loader plants a code stub at origin $190. On the Mac
\ that cell stays 0, so this include does not run there.
$190 @ 0<> [IF]
INCLUDE Win32ForthZ/Resources/Library/files-win.fth
[THEN]

CR .( extend-mac loaded) CR
