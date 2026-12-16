Win32ForthZ Library
===================

extend-mac.fth INCLUDEs the portable Win32Forth 4.2 sources at startup.
Original names are kept. DBGSRC1.F, Debug.f, KEYBOARD.F, WORDS.F,
Class.fth, and ENVIRON.F load. LINEEDIT.F does not: the console is Swift.
FLOAT.F does not: code >fregs is x86 FPU (fwait, frstor, fstcw).
The original tree is Archive/win32for_Apr_2_2002/.
FLOAD with no extension tries .f and then .F.

Generic OOP (McKewan Class.f, no HWND):
  primhash.fth   selector hash (load first)
  Class-mac.fth  Mac bodies (METHOD-HASH, DOES>, TO, FIND-XT)
  Class.fth      :Class <Super :M Object String Rectangle

See Resources/Docs/CLASS.md. Rectangle TempRect builds.
Bit-field ivars still need a real DOES> (Compat CALL, is DROP).

Public domain.
