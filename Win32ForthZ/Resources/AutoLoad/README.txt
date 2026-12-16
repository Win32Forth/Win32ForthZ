Win32ForthZ AutoLoad
====================

Files in this folder are copied into the app bundle as Resources/AutoLoad.

autoload.fth is interpreted at Forth startup (CLI COLD, and the Swift
console after the working directory is the project folder). It INCLUDEs
the Library:

    INCLUDE Win32ForthZ/Resources/Library/extend-mac.fth

Add further startup files by editing autoload.fth.

Public domain.
