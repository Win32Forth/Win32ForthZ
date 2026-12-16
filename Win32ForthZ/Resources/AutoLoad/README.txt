Win32ForthZ AutoLoad
====================

Files in this folder are copied into the app bundle as Resources/AutoLoad.

autoload.fth is interpreted at Forth startup (CLI COLD, and the Swift
console after the working directory is the project folder). It INCLUDEs
the Library:

    INCLUDE Win32ForthZ/Resources/Library/extend-mac.fth

Add further startup files by editing autoload.fth.

A saved application does not read this file again. APPSAVE sets
APP-TURNKEY, and AUTOLOAD returns immediately when that flag is set.
To run your own program when the saved app opens, define AUTOLOAD as
that program before APPSAVE. The word must return before the ok prompt
appears:

    INCLUDE myprog.fth
    : AUTOLOAD  GO ;
    APPSAVE W32FZ.app

The name is one word. A relative name is written in the console's
current directory. See STATUS.md, "Save a program".

Public domain.
