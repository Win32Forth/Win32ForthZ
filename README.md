# Win32ForthZ

Public-domain 32-bit ITC Forth for Apple Silicon, rebuilt from Tom Zimmer’s Win32Forth 4.2 (April 2 2002).

**Current:** 0.7.0 (build 6) — Mac kernel, 64Forth-style console, infix AArch64 assembler, slim metacompiler, and a loadable tkernel. The running kernel writes the next kernel image (`make test-circle`). Startup AUTOLOAD INCLUDEs the portable Library (`SEE`, `Debug.f`, `KEYBOARD.F`, original `WORDS.F`, `Class.fth`, `ENVIRON.F`, locals). `WORDS` uses the original 20-column stops and wraps to the console width. `FLOAT.F` stays out (x86 FPU). `APPSAVE` writes that dictionary into a double-clickable `.app`. `make test-img` prints `5`. On the Windows ARM64 host, the same startup also loads `files-win.fth` (`CHDIR`, `CD`, `DIR`, `EDIT`, and the ANSI file words). The Mac loader leaves origin `$190` at 0, so that file is not included there. See [`Win32ForthZ/Resources/Docs/STATUS.md`](Win32ForthZ/Resources/Docs/STATUS.md). In Xcode that file is **Win32ForthZ → Resources → Docs → STATUS.md**, and this README is the first item in the project navigator. `FLOAD` with no extension tries `.f` and then `.F`.

Cells are 32-bit. Forth addresses are offsets from the image origin, matching classic Win32Forth EDI-relative addressing. The host process is 64-bit ARM64; Apple Silicon has no 32-bit processes.

The Windows port is **Win32ForthWin**. Its ARM64 and x64 consoles run this kernel. As of 0.7.0 both have `CHDIR`, `DIR`, `EDIT`, and the ANSI file words. The x64 image is `build/tkernel-x64.img` and does not replace `tkernel.img`.

## Lineage

Original Win32Forth by Andrew McKewan, Tom Zimmer, Robert Smith, and Jim Schneider. Local reference tree: `Archive/win32for_Apr_2_2002/` (Fkernel.f, Meta.f, WinEd).

ANS Forth only as far as original Win32Forth already was.

## Build

Requires full Xcode (not Command Line Tools only):

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
make
make test
make test-asm
make test-host
make test-meta
make test-img
make test-inc
make test-does
make test-locals
make test-lib
make test-eval
make test-circle
```

CLI: `build/w32z` reads Forth from stdin, one line at a time. `STATE` persists across lines. After each line it prints `ok` and, if the stack is non-empty, `<depth>`.

macOS app (64Forth-style console):

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
xcodebuild -project Win32ForthZ.xcodeproj -scheme Win32ForthZ -configuration Debug -derivedDataPath DerivedData build
open DerivedData/Build/Products/Debug/Win32ForthZ.app
```

The console protects engine output, commits the full input line on Return, recalls history with Up/Down, and prints `ok(n)>` after each line. It runs the meta-compiled `tkernel.img` (same Forth as `build/w32z_img`). Tools menu: CLS, FLOAD, CHDIR. Type `BYE` to quit. Tools → FLOAD is Forth `INCLUDE`. Startup interprets `Win32ForthZ/Resources/AutoLoad/autoload.fth`, which INCLUDEs the Library:

```
INCLUDE Win32ForthZ/Resources/Library/extend-mac.fth
```

CLI `build/w32z` is the slim host kernel used to meta-compile. `build/w32z_img` COLD also runs AUTOLOAD (CWD must be the project folder).

## Save a program

Load your source, name the startup word `AUTOLOAD`, then save. The console runs whatever word is named `AUTOLOAD` when the saved app opens.

```
INCLUDE myprog.fth
: AUTOLOAD  GO ;
APPSAVE W32FZ.app
```

`GO` is any word in that file with stack effect `( -- )`. `W32FZ.app` is written in the console's current directory. On this machine that directory is the project folder, and the startup banner prints it. A name with no `.app` suffix gets one. The name is one word, so the path cannot contain a space.

The saved dictionary is whatever is compiled at that moment: kernel, library, and `myprog.fth`. The saved app does not INCLUDE `extend-mac.fth` again. When `GO` returns, the `ok` prompt appears. `GO` has to return. A `BEGIN` … `AGAIN` loop never reaches the prompt.

That `AUTOLOAD` stays in the console where you typed it. Quit Win32ForthZ and run it again when you want the development AutoLoad back. The kernel image on disk stays kernel-only.

`APPSAVE` copies the running Win32ForthZ app, so the result is Apple Silicon and macOS 14 or later. Saved from the Xcode app, it carries that app's signature. The GitHub release of Win32ForthZ itself is still `Win32ForthZ-0.5.1.dmg`: open it and drag `Win32ForthZ.app` onto the Applications folder. This 0.7.0 checkpoint has no new disk image. The Windows installers are on Win32ForthWin.

## Kernel notes

Bootstrap CODE lives in `.text`. The dictionary image is RW (Apple Silicon W^X). Each CFA cell holds a 32-bit offset from the code origin. Separated heads, 157-thread hashed FORTH vocabulary.

Host FIND walks the `CONTEXT` search order. Numbers accept a `$` hex prefix. `SOURCE` and `PARSE` are CODE words. `kernel.fth` adds `'`, `[']`, `[CHAR]`, compiling `."` / `S"`, `DOES>`, `INCLUDED`, `VOCABULARY`, and wordlists (`WORDLIST` `ALSO` `PREVIOUS` `ONLY` `DEFINITIONS` `FORTH`).

## Assembler

Infix AArch64 assembler in the style of Win32Forth `486ASM.F` (mnemonic first, commas, `#`, delayed `A;`). Encodings follow EditForth `asmarm64.fth`; the syntax does not. Not compiled into the kernel; load it on the host:

```
cat Win32ForthZ/Kernel/asmarm.fth | build/w32z
```

Host `CODE` plants bytes in the RW dictionary; those bytes are not executable. `meta.fth` binds emit with `SET-CODE-C,` / `SET-CODE-HERE` to `C,-T` / `HERE-T`. Syntax and tests: [`Win32ForthZ/Resources/Docs/ASMARM.md`](Win32ForthZ/Resources/Docs/ASMARM.md).

## Metacompiler

Slim port of original `Meta.f` in `Kernel/meta.fth`. Target kernel is `Kernel/tkernel.fth` (ARM64 CODE + colon interpreter). `make test-meta` writes `build/tkernel.img` from `forth.s`. That image can write the next one: `make test-circle` checks the second and third images are identical (they also match the bootstrap image). `make test-img` dual-maps it RW+RX and runs `2 3 + .`. Details: [`Win32ForthZ/Resources/Docs/META.md`](Win32ForthZ/Resources/Docs/META.md).

Load the image:

```
make test-meta
make build/w32z_img
./build/w32z_img ./build/tkernel.img
```

COLD prints `Win32ForthZ tkernel` and loads the library (`extend-mac loaded`). `2 3 + .` prints `5`. `HERE .` prints HERE. `ANSWER .` prints `42`. The loaded image defines words (`:` `;` `VALUE` `DEFER` `CATCH` `DOES>` `VOCABULARY` `POSTPONE`), compiles `IF`/`THEN`/`DO`/`LOOP`, and `INCLUDE`/`FLOAD`s source (`make test-inc`, `make test-does`). `BYE` exits 0. Startup also loads `WORDS.F`, `Class.fth` (`Rectangle`), and `ENVIRON.F` (`ENVIRONMENT?`). `FLOAT.F` stays out (x86 FPU). See [`Win32ForthZ/Resources/Docs/CLASS.md`](Win32ForthZ/Resources/Docs/CLASS.md).

## Next

The Mac kernel rebuilds itself (`make test-circle`). Next: Mac `CHDIR` / `CD` and `DIR` with the original stack effects, then the portable part of `Utils.f`, then an ARM64 disassembler. WinEd stays out until that host exists. **Win32ForthWin** stays a separate project.
