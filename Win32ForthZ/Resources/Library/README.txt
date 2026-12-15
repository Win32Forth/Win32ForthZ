Win32ForthZ Library
===================

Forth sources that will be reachable via FROMLIB / FLOAD once file words
exist. The original Win32Forth 4.2 tree is in Archive/win32for_Apr_2_2002/.

Generic OOP (McKewan Class.f, no HWND):
  primhash.fth   selector hash (load first)
  Class.fth      :Class <Super :M Object String Rectangle

See Resources/Docs/CLASS.md. tkernel has DOES>/VOCABULARY/POSTPONE/ALLOCATE;
Class.fth still needs ((findm)), primhash, ivar CODE, locals, FIND hook.

Public domain.
