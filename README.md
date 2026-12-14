# Win32ForthZ

Public-domain 32-bit ITC Forth for Apple Silicon, rebuilt from Tom Zimmer’s Win32Forth 4.2 (April 2 2002).

**Current:** 0.1.0 (build 1) — Mac kernel + 64Forth-style console. See [`Win32ForthZ/Resources/Docs/STATUS.md`](Win32ForthZ/Resources/Docs/STATUS.md).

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
```

CLI: `build/w32z` reads Forth from stdin.

macOS app (64Forth-style console):

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
xcodebuild -project Win32ForthZ.xcodeproj -scheme Win32ForthZ -configuration Debug -derivedDataPath DerivedData build
open DerivedData/Build/Products/Debug/Win32ForthZ.app
```

The console protects engine output, commits the full input line on Return, recalls history with Up/Down, and prints `ok(n)>` after each line. Tools menu: CLS, FLOAD, CHDIR. Type `BYE` to quit.

## Kernel notes

Bootstrap CODE lives in `.text`. The dictionary image is RW (Apple Silicon W^X). Each CFA cell holds a 32-bit offset from the code origin. Separated heads, 157-thread hashed FORTH vocabulary, meta-compilation to follow from original `Meta.f`.
