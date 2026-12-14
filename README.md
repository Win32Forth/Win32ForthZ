# Win32ForthZ

Public-domain 32-bit ITC Forth for Apple Silicon, rebuilt from Tom Zimmer’s Win32Forth 4.2 (April 2 2002).

**Current:** 0.1.0 (build 1) — Mac kernel, 64Forth-style console, infix AArch64 assembler, slim metacompiler, and a loadable tkernel that defines words (`make test-img` prints `5`). See [`Win32ForthZ/Resources/Docs/STATUS.md`](Win32ForthZ/Resources/Docs/STATUS.md).

Cells are 32-bit. Forth addresses are offsets from the image origin, matching classic Win32Forth EDI-relative addressing. The host process is 64-bit ARM64; Apple Silicon has no 32-bit processes.

The Windows port is a separate project: **Win32ForthWin** (ARM64 first, then x86 via the EditForthWin ARM→x86 translator). That work starts after this Mac kernel and its meta-compiler exist.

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
```

CLI: `build/w32z` reads Forth from stdin, one line at a time. `STATE` persists across lines. After each line it prints `ok` and, if the stack is non-empty, `<depth>`.

macOS app (64Forth-style console):

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
xcodebuild -project Win32ForthZ.xcodeproj -scheme Win32ForthZ -configuration Debug -derivedDataPath DerivedData build
open DerivedData/Build/Products/Debug/Win32ForthZ.app
```

The console protects engine output, commits the full input line on Return, recalls history with Up/Down, and prints `ok(n)>` after each line. Tools menu: CLS, FLOAD, CHDIR. Type `BYE` to quit. Tools → FLOAD interprets a file line-by-line the same way the CLI does.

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

Slim port of original `Meta.f` in `Kernel/meta.fth`. Target kernel is `Kernel/tkernel.fth` (ARM64 CODE + colon interpreter). `make test-meta` writes `build/tkernel.img`. `make test-img` dual-maps it RW+RX and runs `2 3 + .`. Details: [`Win32ForthZ/Resources/Docs/META.md`](Win32ForthZ/Resources/Docs/META.md).

Load the image:

```
make test-meta
make build/w32z_img
./build/w32z_img ./build/tkernel.img
```

COLD prints `Win32ForthZ tkernel`. `2 3 + .` prints `5`. `HERE .` prints HERE. `ANSWER .` prints `42`. The loaded image defines words with `HEADER` `:` `;` `CREATE` `VARIABLE` `CONSTANT`, plus `LITERAL` `SMUDGE` `REVEAL` `WORDS`. `BYE` exits 0.

## Next

Next: WinEd/WinView. Do not start **Win32ForthWin** until the Mac kernel meta-compiles.
