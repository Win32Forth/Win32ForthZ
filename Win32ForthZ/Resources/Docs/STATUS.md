# Win32ForthZ development status

**Current:** **0.1.0** (build **1**) — Mac kernel, 64Forth-style console, infix AArch64 assembler  
**Last updated:** 2026-12-14

Public-domain 32-bit ITC Forth for Apple Silicon, rebuilt from Tom Zimmer’s Win32Forth 4.2 (April 2 2002). Cells are 32-bit inside a 64-bit ARM64 host. The Windows port is a separate project, **Win32ForthWin**, and does not start until this Mac kernel and its meta-compiler exist.

**GitHub:** https://github.com/Win32Forth/Win32ForthZ  
**Console header stamp** (`App/ConsoleView.swift` `banner`):

```text
=== Win32ForthZ 0.1.0 === Dec 14, 2026 10:42 AM ===
```

---

## v0.1.0 — Mac ARM64 kernel and Swift console

**Version strings:** marketing **0.1.0**, build **1**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** no DMG. Debug app via Xcode / `xcodebuild`. CLI via `make`.

### Done

- **April 2002 archive** in-tree: `Archive/win32for_Apr_2_2002/` (Fkernel.f, Meta.f, WinEd/WinView). Lineage is Zimmer 4.2, not Win32Forth v6+.
- **32-bit ITC kernel** (`Win32ForthZ/Kernel/forth.s`, `kernel_host.c`, `kernel.fth`). Forth addresses are offsets from the image origin (x25). Apple Silicon W^X: dictionary mmap is RW only; bootstrap CODE lives in `.text`; CFA cells hold 32-bit offsets from code origin x27.
- **CLI** `build/w32z`: stdin interpreter. Checked: `2 3 + .` → 5; `5 SQUARE .` → 25; `-5 ABS .` → 5; `HEX FF .` → FF; `DO`/`LOOP`; `VARIABLE`; `BEGIN`/`UNTIL`.
- **macOS Swift console** (64Forth interaction model, TZForth-sized): protected engine-output prefix, Return commits the full input line, Up/Down history, `ok(n)>` after eval. Tools: CLS, FLOAD, CHDIR. Typed `BYE` quits; typed `CLS` clears. Host FLOAD interprets a file line-by-line (STATE persists).
- **Xcode project** `Win32ForthZ.xcodeproj`, scheme Win32ForthZ. Custom assemble rule cds into `Kernel/` so `.incbin "kernel.fth"` resolves. Sandbox off; no JIT entitlement. `ENABLE_USER_SCRIPT_SANDBOXING=NO`. `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`.
- Console smoke (Debug app, 2026-12-14): `2 3 + . 5 SQUARE .` printed `5 25` then `ok(0)>`. Working directory seeds to the project folder.

### Host kernel additions (after the 0.1.0 console checkpoint)

Needed so the assembler (and later Meta.f) can load on the host:

- **FIND** walks `CONTEXT` (search order), not only `CONTEXT @`. Empty counted names miss without an extra pop (`find_miss0`).
- **`$` hex prefix** in `number_counted` (`$FF` is 255 regardless of `BASE`).
- **SOURCE** and **PARSE** CODE words (`forth.s`). `."` is `34 PARSE TYPE ; IMMEDIATE` (prints at interpret / compile time; no compiled string yet).
- **`'` `[']` `[CHAR]` `LITERAL` `COMPILE`** in `kernel.fth`. `[']` / `[CHAR]` plant `(LIT)` plus a cell; they do not call `LITERAL` (that word is IMMEDIATE and would run while compiling those definitions).
- **Wordlists:** `WORDLIST` `GET-ORDER` `SET-ORDER` `ALSO` `PREVIOUS` `ONLY` `DEFINITIONS` `FORTH`. `ASSEMBLER` is a `WORDLIST`.
- **`ALIGN` / `ALIGNED`**.

### Infix AArch64 assembler

- `Kernel/asmarm.fth` — Win32Forth `486ASM.F` syntax (mnemonic first, freestanding commas, `#`, delayed `A;`, `CODE` / `END-CODE`). Encodings from EditForth `asmarm64.fth` tables, not its postfix syntax.
- Deferred emit: `SET-CODE-C,` / `SET-CODE-HERE` (and C!/@, D,). Meta.f will bind these to `C,-T` / `HERE-T`.
- `(OP-S)` does `>R A; R>` so the next mnemonic’s xt is not taken as an operand (fixes `B.EQ @@1` flushed by `NOP`, which SIGBUS’d via `EXECUTE` of a label tag).
- Unsigned offsets use `TAKE-X` (the leftover value). `EXTRA` returns a leftover *count*.
- Local labels `@@1` … `@@9`. `LL-NOTE` stores the untagged id so `@@1:` patches matching refs.
- Encoding tests `Kernel/asmarm-test.fth` vs `as` goldens: `make test-asm` → `asmarm-test fails 0`.
- Host `CODE` plants RW dictionary bytes; Apple Silicon W^X means those bytes are not executable.
- Doc: `Resources/Docs/ASMARM.md`.

### Not yet

- Meta-compiler port from original `Meta.f` (next). Do not start **Win32ForthWin** until that exists.
- Compiled `."` / `S"`, `DOES>`, `INCLUDED`, `CATCH`. Host `."` is interpret-only.
- Win32Forth editor (WinEd/WinView).
- File words in the kernel (`INCLUDE` / Forth `FLOAD`); Tools FLOAD is host-side for now.
- Interactive `KEY` (stub returns −1).
- AutoLoad at startup.
- Win32ForthWin (Windows ARM64 32-bit Forth), then x86 via the EditForthWin ARM→x86 translator.

### Build

Requires full Xcode (Xcode-beta on this machine):

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
make
make test
make test-asm
xcodebuild -project Win32ForthZ.xcodeproj -scheme Win32ForthZ -configuration Debug -derivedDataPath DerivedData build
open DerivedData/Build/Products/Debug/Win32ForthZ.app
```

ANS Forth only as far as original Win32Forth already was. Next checkpoint: port `Meta.f` so the kernel can be meta-compiled.
