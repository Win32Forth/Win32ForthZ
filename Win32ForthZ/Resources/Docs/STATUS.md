# Win32ForthZ development status

**Current:** **0.7.0** (build **6**) — Mac kernel, console, infix assembler, slim metacompiler, loadable tkernel, startup Library, a circular kernel build, `APPSAVE`, original `WORDS`, classes, and `ENVIRONMENT?`. Windows startup loads `CHDIR`, `DIR`, `EDIT`, and the ANSI file words on ARM64 and on x64. The Mac dictionary skips that file. `make test-circle` checks that three successive images match.  
**Last updated:** 2026-12-17

This file is `Win32ForthZ/Resources/Docs/STATUS.md`. In the Xcode project navigator it is **Win32ForthZ → Resources → Docs → STATUS.md**. `README.md` is the first item in the project navigator.

Public-domain 32-bit ITC Forth for Apple Silicon, rebuilt from Tom Zimmer’s Win32Forth 4.2 (April 2 2002). Cells are 32-bit inside a 64-bit ARM64 host. The Windows port is a separate project, **Win32ForthWin**. The Mac kernel now rebuilds itself.

**GitHub:** https://github.com/Win32Forth/Win32ForthZ  
**Console header stamp** (`App/ConsoleView.swift` `banner`):

```text
=== Win32ForthZ 0.7.0 === Dec 17, 2026 07:27 AM ===
```

---

## v0.7.0 — x64 Windows console

**Version strings:** marketing **0.7.0**, build **6**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** no new Mac disk image. The published DMG is still `Win32ForthZ-0.5.1.dmg`. Windows installers for this version are on Win32ForthWin: `Win32ForthWin-0.7.0-arm64.exe` and `Win32ForthWin-0.7.0-x64.exe`.

The ARM64 kernel image is unchanged. `build/tkernel.img` stays 32976 bytes, dated 2026-12-16 13:37:24. The x64 image is `build/tkernel-x64.img`. `Kernel/asmx64.fth` emits it. `tkernel.fth` is not forked.

`w32fwin.exe` is the ARM64 host. `w32fwin-x64.exe` is an x64 program (PE machine `0x8664`) and runs under emulation on this ARM64 guest. Both print a host line before the kernel banner. `--eval` does not print that line.

```text
=== Win32ForthWin 0.7.0 === Dec 17, 2026 07:27 AM ===
=== Win32ForthWin 0.7.0 x64 === Dec 17, 2026 07:27 AM ===
```

The x64 banner was `dual`, `entry=62396`, `cfa=4096`, `SP0=4186112`, `RP0=4190208`, `eval=61452`. `--eval "2 3 + . CR"` printed `5` and exited 0. COLD printed `files-win loaded` and `extend-mac loaded`.

## v0.6.1 — Windows directory, files, and EDIT

**Version strings:** marketing **0.6.1**, build **5**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** none. No DMG and no GitHub release for this checkpoint. The published disk image is still `Win32ForthZ-0.5.1.dmg`.

The kernel image is unchanged. This version does not remeta. `build/tkernel.img` stays 32976 bytes. The Mac dictionary does not gain `DIR`, `CHDIR`, or `EDIT`.

### Windows host words

Win32ForthWin plants a 64-byte code stub at origin `$190` and a function pointer at `$1D8`. Those bytes sit in the header gap before `POCKET` (`$200`). `extend-mac.fth` includes `Resources/Library/files-win.fth` only when `$190 @` is nonzero. The Mac loader leaves that cell 0, so COLD on the Mac skips the file. The Windows loader plants the stub before COLD, including inside a program saved by `APPSAVE`.

`files-win.fth` uses the same names as the old Win32 `Call` words. `ANSFILE.F`, `REGISTRY.F`, `Utils.f`, and `wined.F` are not loaded.

- `CHDIR` and `CD` take an optional directory. They print `Current directory:`.
- `DIR` takes an optional name. An empty name is `*.*`. A directory name lists that directory. The length is passed with the address, because `PLACE` updates the count and does not write a new null.
- `EDIT name` opens a window in the Windows host. Save writes the file. Close asks when the text has changed. A missing file starts empty, and Save creates it. An empty name prints `EDIT needs a filename`. A directory is refused. `wined.F` stays in the archive.
- `OPEN-FILE`, `CREATE-FILE`, `CLOSE-FILE`, `READ-FILE`, `WRITE-FILE`, `READ-LINE`, `WRITE-LINE`, `FILE-POSITION`, `REPOSITION-FILE`, `FILE-SIZE`, `FILE-STATUS`, `FLUSH-FILE`, `RESIZE-FILE`, `DELETE-FILE`, `RENAME-FILE`, and `FILE-APPEND` use small integer file ids. `R/O`, `W/O`, `R/W`, and `BIN` match the old names. A handle is never a file id.

A program saved before these words existed does not contain them. COLD `w32fwin.exe` and `APPSAVE` again.

The Xcode Copy Library step copies `files-win.fth` into the Mac app bundle with the rest of the Library folder. Startup still does not include it there.

### Class search

`msgFind` in `Class.fth` keeps the caller's counted string on a miss. A miss used to leave `FIND-BUFFER+1`. `INTERPRET` does `COUNT` on that address, so the first character became the length. The search body is unchanged. This runs on the Mac and on Windows.

### Still out

Portable `Utils.f` words, `FLOAT.F`, an ARM64 disassembler, and the x64 Windows host are not in this version. `LINEEDIT.F` stays out.

## v0.6.0 — WORDS, classes, and ENVIRONMENT

**Version strings:** marketing **0.6.0**, build **4**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** none. No DMG and no GitHub release for this checkpoint. The published disk image is still `Win32ForthZ-0.5.1.dmg`.

Startup still INCLUDEs `extend-mac.fth`. That file now also loads untrimmed `WORDS.F`, `Class-mac.fth`, `Class.fth`, and `ENVIRON.F`. `FLOAT.F` stays out (`code >fregs` is x86 FPU: `fwait`, `frstor`, `fstcw`). The library still compiles at COLD. It is not stored in the kernel image. Command-B copies `tkernel.img` (24540 dictionary bytes, 8372 heads, entry 24472).

### WORDS

`WORDS.F` is unchanged. Each name is typed, padded with `#TAB` to the next multiple of 20 columns, then one space, then `?CR` of 20. The line breaks when the next field would pass the console width. Bare `WORDS` lists CONTEXT. The footer counts every vocabulary, and `(words)` skips classes. `WORDS AUTOLOAD` prints the one match. Depth is 0. `CONSTANTS` prints `WINCON.DLL missing`.

The loader writes the console cursor on every `EMIT`: `0xE8` x, `0xEC` y, `0xF0` cols, `0xF4` rows. A line feed sets x to 0. A pipe stays at 80 columns. The Swift console measures the text view on Return and calls `kernel_set_console_size`. `?CR` is a `DEFER`, so Primutil's `IS` replaces it instead of leaving a second `CR` in a colon body. `_?CR` is `(x + n) >= cols`, written with `<` and `0=` because the kernel has no `>=`.

`LARGEST` matches Fkernel. The running maximum starts at 0, and the cell value is duplicated before `>`.

### Classes

Target class runtimes are in `tkernel.fth`: `DOOBJ`, `DOCLASS`, `DO|CLASS`, the ivar fetch and store words, `M0CFA`, `M1CFA`, `UNNESTM`, and `@(IP)`. `M1CFA` adds the inline offset to `OP` and does not pop TOS. `@(IP)` reads the colon caller's next cell. Compat does not redefine `@(IP)`.

`Class-mac.fth` is the Mac bodies (`METHOD-HASH`, `((FINDM))`, `DOES>`, `TO`, `FIND-XT`). `Class.fth` is the portable class language. `Rectangle TempRect` builds at 0 0 0 0. `10 20 30 40 SetRect: TempRect` stores 10 20 30 40. Bit-field ivars still need a real `DOES>` because Compat `CALL,` is `DROP`. A method body that uses `{ }` does not match `UNNESTM`. Object, String, and Rectangle do not use `{ }`. `GENERIC.F` and the window classes stay out. Doc: [`CLASS.md`](CLASS.md).

`FIND` stays the kernel search while `FIND-XT` is 0. Class-mac stores `msgFind` in that cell. `/STRING` clamps a positive count that runs past the end. When `PARSE` does not find the delimiter, `>IN` stops at the end of `SOURCE`.

Compat `2@` is Win32Forth order: the low cell is on top. The library `NUMBER?` returns a double, matching Fkernel.

### ENVIRONMENT

`S" MAX-N" ENVIRONMENT?` returns true and 2147483647. `S" MAX-D" ENVIRONMENT?` returns the double `0x7FFFFFFF.FFFFFFFF`.

## v0.5.1 — Save a double-clickable application

**Version strings:** marketing **0.5.1**, build **3**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** GitHub release `v0.5.1`. The asset is `Win32ForthZ-0.5.1.dmg`. Open the disk image and drag `Win32ForthZ.app` onto the Applications folder. Apple Silicon, macOS 14 or later. The app in that image is signed `Developer ID Application: Thomas Zimmer (X5YCJL3LJ8)`. It is not notarized. On another Mac, if Gatekeeper refuses the first open, right-click `Win32ForthZ.app`, choose Open, then Open.

### Save a program

The development image on disk stays kernel-only. Startup still INCLUDEs the Library into the live dictionary. `APPSAVE` writes that live dictionary into a new `.app`. The new app does not read `autoload.fth` again.

The console starts by running the word named `AUTOLOAD`. In the development app that word loads the Library. In a saved app, `APP-TURNKEY` is set and the kernel `AUTOLOAD` returns at once, which leaves the `ok` prompt. Define `AUTOLOAD` as your program before you save, and the saved app runs that program:

```
INCLUDE myprog.fth
: AUTOLOAD  GO ;
APPSAVE W32FZ.app
```

`GO` has stack effect `( -- )`. When `GO` returns, the `ok` prompt appears. `GO` has to return. A `BEGIN` … `AGAIN` loop never reaches the prompt.

`APPSAVE` takes one word. A name that does not end in `.app` gets that suffix. A relative name is written in the console's current directory. The startup banner prints that directory. On this machine it is the project folder, `Documents/XCodeProjects/Win32ForthZ`, so the example above writes `W32FZ.app` there. The path cannot contain a space. The Finder name is the filename. The console stamp stays `Win32ForthZ 0.5.1`.

The dictionary in the file is whatever is compiled when you save: kernel, Library, and `myprog.fth`. Quit the development console and run Win32ForthZ again when you want the original `AUTOLOAD` back. `APPSAVE` restores `APP-TURNKEY` in the development image after the file is written. Heap blocks from `ALLOCATE` are not in the file. Colon words, variables, and values are.

`make test-appsave` checks this path. It is not part of `make test`.

- `(APPSAVE)` calls `w32z_host_appsave` through origin `0xE0`. The host copies the running `.app`, replaces `Contents/Resources/tkernel.img`, and signs the copy. Cells 12 and 20 in the snapshot are HERE and the head size. They are restored in the development image after the write.
- The kernel image is 23040 bytes of dictionary plus 7840 bytes of heads.
- A saved app can `APPSAVE` again. It copies the app that is running.

## v0.5.0 — Circular kernel build

**Version strings:** marketing **0.5.0**, build **2**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** none. No DMG and no GitHub release for this checkpoint.

The image you are running can write the next kernel image. `forth.s` (`build/w32z`) is only the bootstrap: `make test-meta` writes image A, `build/tkernel.img`. A booted image then writes B, and B writes C. A, B, and C are the same file (22372 bytes of dictionary + 7760 bytes of heads). The library is still compiled from source at COLD. It is not stored in the image.

- Target `CODE SAVE2` uses the host stack picture `( haddr hlen daddr dlen addr u -- ior )`. The loader plants `w32z_host_save2` at origin `0xA8` and writes dictionary bytes, then heads, from the RW map.
- Loaded-image room matches original Meta.f: `SSEPARATION` 768 KB, `APPSIZE` 700 KB, `SYSSIZE` 400 KB. `HEAP-PTR` starts at `SSEPARATION + SYSSIZE`. The loader map is 4 MB. `IMAGE` and `HIMAGE` stay 64 KB, taken with `ALLOCATE` (the host allots from HERE; the target bumps the heap).
- `META-OUT ( a u -- )` copies an output name. `DUAL-SAVE` still parses the filename in `tkernel.fth`, so a normal meta run writes `build/tkernel.img`. A self-host sets `META-OUT` first and writes `build/tkernel-next.img`.
- Target `>WORDLIST` is `>BODY 2 CELLS +`, the thread table shared by kernel `VOCABULARY` and Order.f. Host `>WORDLIST` stays `>BODY @`.
- `SYS-ORIGIN`, `&APP-SIZE`, `&SYS-SIZE`, and `&SYS-SEPARATION` read boot cells 24, 8, 16, and 24.
- `Kernel/meta-self.fth` loads the assembler and the metacompiler, sets `META-OUT`, and includes `tkernel.fth`. `make test-circle` runs that on A and again on B, then checks `2 3 + .` prints `5`.
- In the console, after `extend-mac loaded`, the same steps are `INCLUDE` of `asmarm.fth`, `INCLUDE` of `meta.fth`, `S" build/tkernel-next.img" META-OUT`, and `INCLUDE` of `tkernel.fth`. Copy that file onto `build/tkernel.img` and run the app again to repeat the circle. From Terminal, `make test-circle` does the whole loop.
- `make test-does` and `make test-locals` still report `fails 0`.

Detail: [`META.md`](META.md).

## v0.1.0 — Mac ARM64 kernel and Swift console

**Version strings:** marketing **0.1.0**, build **1**. Bundle `com.win32forth.Win32ForthZ`, team `X5YCJL3LJ8`.

**Release:** no DMG. Debug app via Xcode / `xcodebuild`. CLI via `make`.

### Done

- **April 2002 archive** in-tree: `Archive/win32for_Apr_2_2002/` (Fkernel.f, Meta.f, WinEd/WinView). Lineage is Zimmer 4.2, not Win32Forth v6+.
- **32-bit ITC kernel** (`Win32ForthZ/Kernel/forth.s`, `kernel_host.c`, `kernel.fth`). Forth addresses are offsets from the image origin (x25). Apple Silicon W^X: dictionary mmap is RW only; bootstrap CODE lives in `.text`; CFA cells hold 32-bit offsets from code origin x27.
- **CLI** `build/w32z`: stdin interpreter. Checked: `2 3 + .` → 5; `5 SQUARE .` → 25; `-5 ABS .` → 5; `HEX FF .` → FF; `DO`/`LOOP`; `VARIABLE`; `BEGIN`/`UNTIL`.
- **macOS Swift console** (64Forth interaction model, TZForth-sized): protected engine-output prefix, Return commits the full input line, Up/Down history, `ok(n)>` after eval. Tools: CLS, FLOAD, CHDIR. Typed `BYE` quits; typed `CLS` clears. The app loads bundled `tkernel.img` (MAP_JIT dual-map, `allow-jit`) and evaluates one line via `(EVAL-LINE)`; Tools → FLOAD is Forth `INCLUDE`. Working directory seeds to the project folder. Startup runs `AUTOLOAD` (`Resources/AutoLoad/autoload.fth` INCLUDEs `extend-mac.fth`). CLI `build/w32z` remains the host kernel used to meta-compile; `build/w32z_img` COLD also AUTOLOADs then enters QUIT.
- **Xcode project** `Win32ForthZ.xcodeproj`, scheme Win32ForthZ. App sources are `tkernel_load.c` + `tkernel_enter.s` (not `forth.s` / `kernel_host.c`). Copy `tkernel.img` from `build/` (rebuilds with `make test-meta` if `tkernel.fth` is newer). Sandbox off; JIT entitlements on. `ENABLE_USER_SCRIPT_SANDBOXING=NO`. `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`.
- Console smoke: `2 3 + .` on tkernel. Empty `DEPTH` is 0 (the TOS register is not an extra item). An extra `DROP` prints `stack underflow` and returns to `ok(0)>`.

### Host kernel additions (after the 0.1.0 console checkpoint)

Needed so the assembler (and later Meta.f) can load on the host:

- **FIND** walks `CONTEXT` (search order), not only `CONTEXT @`. Empty counted names miss without an extra pop (`find_miss0`).
- **`$` hex prefix** in `number_counted` (`$FF` is 255 regardless of `BASE`).
- **SOURCE** and **PARSE** CODE words (`forth.s`). Compiling `."` / `S"` use `SLITERAL`.
- **`'` `[']` `[CHAR]` `LITERAL` `COMPILE`** in `kernel.fth`. `[']` / `[CHAR]` plant `(LIT)` plus a cell; they do not call `LITERAL` (that word is IMMEDIATE and would run while compiling those definitions).
- **Wordlists:** `WORDLIST` `GET-ORDER` `SET-ORDER` `ALSO` `PREVIOUS` `ONLY` `DEFINITIONS` `FORTH`. `ASSEMBLER` is a `WORDLIST`.
- **`ALIGN` / `ALIGNED`**.

### Infix AArch64 assembler

- `Kernel/asmarm.fth` — Win32Forth `486ASM.F` syntax (mnemonic first, freestanding commas, `#`, delayed `A;`, `CODE` / `END-CODE`). Encodings from EditForth `asmarm64.fth` tables, not its postfix syntax.
- Deferred emit: `SET-CODE-C,` / `SET-CODE-HERE` (and C!/@, D,). `meta.fth` binds these to `C,-T` / `HERE-T`.
- `(OP-S)` does `>R A; R>` so the next mnemonic’s xt is not taken as an operand (fixes `B.EQ @@1` flushed by `NOP`, which SIGBUS’d via `EXECUTE` of a label tag).
- Unsigned offsets use `TAKE-X` (the leftover value). `EXTRA` returns a leftover *count*.
- Local labels `@@1` … `@@9`. `LL-NOTE` stores the untagged id so `@@1:` patches matching refs. `LL-BIND` is `>R A; R>` and walks refs with `BEGIN`/`WHILE` (no Forth `I` / `DO`, because tkernel defines `CODE I`). Unbound `LL-ABS` notes the tag (`DUP IF NIP EXIT THEN DROP DUP LL-NOTE`).
- Encoding tests `Kernel/asmarm-test.fth` vs `as` goldens: `make test-asm` → `asmarm-test fails 0`.
- Host `CODE` plants RW dictionary bytes; Apple Silicon W^X means those bytes are not executable.
- Doc: `Resources/Docs/ASMARM.md`.

### Slim metacompiler and loadable tkernel (this checkpoint)

Host kernel now has `DOES>`, compiling `."` / `S"`, `POSTPONE` / `SLITERAL`, `INCLUDED` / `REFILL` / `SAVE2`, `VOCABULARY`, `ONLY` (FORTH-WORDLIST remains searchable), `+TO`. `nfa_from_cfa` walks CONTEXT, CURRENT, and FORTH-WORDLIST so VALUE/VOCABULARY `DOES>` still runs when META words are not in CONTEXT. `make test-host` runs `Kernel/host-test.fth` (DOES>, VOCABULARY, POSTPONE, INCLUDED, VALUE/TO).

- `Kernel/meta.fth` — slim Meta.f: vocs META/TARGET/TRANSITION/FORWARD, IMAGE/HIMAGE, HEADER, CODE, `:`, DUAL-SAVE. Target NEXT uses `X25`. META `:` is last so host `:` stays visible for `.UNRESOLVED`.
- `Kernel/tkernel.fth` — ARM64 target kernel: runtime, CODE primitives, colon `WORD` `FIND` `NUMBER?` `INTERPRET` `QUIT` `COLD`, defining words `HEADER` `:` `;` `CREATE` `VARIABLE` `CONSTANT` `[` `]` `LITERAL` `SMUDGE` `HIDE` `REVEAL` `WORDS`, `EMIT`/`TYPE`/`ACCEPT`/`.`. `' (S") RESOLVES <(S")>` and `' (.") RESOLVES <(.")>`. `(.")` is `R> COUNT … TYPE` (it must not use `(S")`, which walks X19). Original `Fkernel.f` is x86 and is not loaded.
- `make test-meta` writes `build/tkernel.img` (22372 APP + 7760 heads). `.UNRESOLVED` prints `No words Unresolved`.
- Dual-map loader `build/w32z_img` (`tkernel_load.c` + `tkernel_enter.s`): RW dictionary (x25) plus RX alias (x27) via `mach_vm_remap`, codesigned with `tools/w32z_img.entitlements`. Heads are copied to origin+`SSEPARATION`. `make test-img` runs `printf '2 3 + .\nBYE\n' | build/w32z_img build/tkernel.img` and prints `5`, then exits 0 on `BYE` / EOF.
- Interactive: `./build/w32z_img ./build/tkernel.img`. COLD prints `Win32ForthZ tkernel`. `3 .` prints `3`; `HERE .` prints HERE; `here .` is uppercased; `ANSWER .` prints `42` (`42 CONSTANT ANSWER` at the end of tkernel).
- Target `#HASH` uses unsigned `U/` so it matches host `udiv` (needed for names whose hash has the high bit set, including `ANSWER`). `?UPPERCASE` stores through the character address. FIND miss is `str 0`; INTERPRET keeps the counted string for `NUMBER?` and for `name ?`.
- Target `HEADER` `:` `;` `CREATE` `VARIABLE` `CONSTANT` `[` `]` `LITERAL` `SMUDGE` `HIDE` `REVEAL` `WORDS` in the loaded image. Colon CFAs plant `DOCOL`; `;` inlines `0 STATE !` (TRANSITION `[` would exit the meta compiler). `:` SMUDGEs LAST (unlink via `LAST-LINK`); `;` REVEALs. `LITERAL` is IMMEDIATE `(LIT) COMPILE, ,`. `WORDS` walks `CONTEXT @` threads with wrap at 64. `make test-img` prints `5`. Checked: `: H [ 4 5 + ] LITERAL ; H .` → 9, `SMUDGE` hides LAST from FIND/WORDS, `REVEAL` restores, `: BAR 5 ; : BAR BAR 1+ ; BAR .` → 6, `: ZZZ ZZZ ;` → `ZZZ ?`.
- Target `CATCH` `THROW` `ABORT` (`SP@` `SP!` `RP@` `RP!` `HANDLER`). QUIT CATCHes INTERPRET. `DEFER`/`IS` via `DODEFER`; `VALUE`/`TO` share DOCON + `>BODY !`. `'` `[']` `CHAR` `[CHAR]` `RECURSE` `DEPTH`. Target IMMEDIATE `IF` `THEN` `ELSE` `BEGIN` `UNTIL` `AGAIN` `WHILE` `REPEAT` `DO` `LOOP` so loaded colon defs can branch. Checked: `' T CATCH` of `7 THROW` → 7; `9 TO N`; `' P IS D`; `: FACT … RECURSE ; 5 FACT .` → 120; `: SUM 0 5 0 DO I + LOOP ;` → 10.
- Target `INCLUDED` `INCLUDE` `FLOAD` `REFILL`. C in `tkernel_load.c` opens/refills/closes a nested `FILE*` stack and saves TIB/`SOURCE`/`>IN`; Forth runs `BEGIN REFILL WHILE INTERPRET REPEAT` (tkernel `INTERPRET` is a colon word). Path copy for `(OPEN-INC)` is on the CPU stack (`PATHBUF_N` 272), same as host `(INCLUDED)`. `\` and `(` are IMMEDIATE so included source can comment. `INCLUDED` CATCHes the loop so `THROW` still closes the file. Host cells: `HOST_INCLUDED` 0xA0, `HOST_REFILL` 0xB0, `HOST_CLOSE` 0xB8. `make test-inc` loads `inc-probe.fth` (prints 99), `tinc-ok.fth` (`INC-OK` → 7), nested `tinc-nest.fth` (leaves 8), and `no-such.fth ?`.
- Target `DOES>` (VIEW at nfa+1, `DODOES` trampoline to colon `(DODOES-GO)` via origin 0xC0, `NFA-FROM-CFA` walks CONTEXT/CURRENT/`FORTH-WORDLIST`). Runtime `VOCABULARY` plants `#THREADS`, voc-link (`LINK,`), and threads in the PFA then `DOES> 2 CELLS + CONTEXT !` (same layout as kernel `DOVOC` FORTH). `WORDLIST` `#WORDLIST` `GET-ORDER` `SET-ORDER` `ALSO` `PREVIOUS` `ONLY` `DEFINITIONS` `GET-CURRENT` `SET-CURRENT`. `PARSE` `PLACE` `+PLACE` `(SLIT)` `SLITERAL` `POSTPONE` compiling `."` / `S"` (`(SLIT,)` because meta `POSTPONE` is MAKE-CODE). Runtime `IMMEDIATE` `C,` `SOURCE` `CHAR+` `SEARCH-WORDLIST`. Bump `ALLOCATE`/`FREE` from `HEAP-PTR` (`SSEPARATION + SYSSIZE`). Image 22372 APP + 7760 heads. `make test-does` FLOADs `tdoes-test.fth` (`DOES>` CONST, `VOCABULARY FOO`, `POSTPONE +`, `VALUE`/`TO`, `S"`) → `tdoes-test fails 0`.
- FIND walks each hash-thread LFA. MATCH length-mismatch drops nfa, len, and addr (`R> DROP 2DROP`). FIND’s voc-miss `IF` already consumes the 0 (same as original `(FIND)`); an extra `DROP` ate CONTEXT on empty threads (`2`, `3`).
- `?CONDITION` consumes its flag (`TRUE - IF … THEN`); host `ABORT` does not.
- `SAVE2` / `(INCLUDED)` copy the path onto the CPU stack. Image `SCRATCH` (0x800) is the outer interpreter’s RETC cell. The loaded image’s `SAVE2` calls `w32z_host_save2` through origin `0xA8`.
- Circular build: `SSEPARATION` 768 KB, `APPSIZE` 700 KB, `SYSSIZE` 400 KB, `HEAP-PTR` at `SSEPARATION+SYSSIZE`, loader map 4 MB. `IMAGE`/`HIMAGE` stay 64 KB via `ALLOCATE`. `make test-circle` boots image A (`forth.s`), writes B, boots B, writes C. A, B, and C compare equal. `2 3 + .` is 5. `tdoes-test` and `tlocals-test` fail 0. Target `>WORDLIST` is `>BODY 2 CELLS +`. Host `>WORDLIST` is unchanged.
- Doc: `Resources/Docs/META.md`.

### Portable library, locals, and SEE (2026-12-15)

`Resources/Library/` holds untrimmed Win32Forth 4.2 sources that FLOAD on tkernel. `extend-mac.fth` is the load list (no Win32 GUI, no x86 assembler, no `GENERIC.F`). `Resources/AutoLoad/autoload.fth` is one line:

```
INCLUDE Win32ForthZ/Resources/Library/extend-mac.fth
```

COLD and the Swift console interpret that file. The working directory must be the project folder. `make test-lib` INCLUDEs `extend-mac.fth` and exits 0. The image on disk stays kernel-only; the library compiles into the mmap at startup.

- **Locals.** `{ }` / `PFIND` follow Fkernel. `make test-locals` (`Kernel/tlocals-test.fth`) fails 0. The stack leak of 512 was an extra `DUP` before `?UPPERCASE` in the ported `PFIND`, not original `PARMFIND`. Unknown words print `<name> is undefined` and do not leave 512. `?STACK` after `EXECUTE` prints `stack underflow` when `DEPTH` is negative.
- **Pictured numbers.** Compat `#` `#S` `#>` stay single-cell. `.R` and `U.R` use `(UDIGITS)`, so they consume the value. `.WORD`'s `1 H.R` no longer leaves the number under the picture (that leftover was the `see words` bad access: the next `@` used a string cell as an address).
- **SEE** (`Library/SEE.F`). `."` and `S"` compile `(SLIT)` plus a counted string; `."` also compiles the kernel `TYPE` CFA, because that `."` was defined before Compat `DEFER`s `TYPE`. `.SLIT` accepts both CFAs. A zero `&flit` is omitted with `[if]`, so a 0 token is not walked as a float. `DOOBJ` is 0; the object test is `DOOBJ AND`. `DOUSER` is `-1 CONSTANT`: there is no target USER runtime, and 0 would match the cell at image origin. `.USER` would then `EXECUTE` that CFA and jump to code offset 0 (signal 4). The debugger stops in `w32z_img_enter` (`tkernel_load.c` line 450), which is the call into the image, not the faulting Forth word.
- **Tick.** Kernel `'` returned 0 on a miss, so `SEE` decompiled address 0 and hit that USER arm. Compat `'` (loaded before `SEE.F`) is `DEFINED 0=`, and on a miss it prints the name, `is undefined`, and `ABORT`.
- **HIDDEN.** `.definition-class` is `INTERNAL`. From FORTH, `see .definition-class` prints `.DEFINITION-CLASS is undefined`. `hidden` then `see .definition-class` prints the colon body; `forth` restores the search order.
- Checked at depth 0: `see words` (shows `." Displayed "` and `." words"`), `see see`, `see (see)` (`DEFER (SEE) IS` then `: ((SEE)) …`), `see dup` (`DUP IS CODE`), `see base`, `see type`.
- **WORDS, ENVIRONMENT, and classes.** See v0.6.0.

### Not yet

- **Next library, same words as Win32Forth.** Keep the original names and stack effects. INCLUDE an original file when it is high-level Forth. Do not INCLUDE a file whose bodies are Win32 `Call`. Leave those originals untrimmed in the archive, and provide the same words on the Mac host.
  - `DIR`, `CHDIR`, and `CD` on Windows are `files-win.fth`. See v0.6.1. The Mac dictionary still does not define them. Tools → CHDIR in the Mac app is the Swift console, not a Forth word. `ANSFILE.F` and `REGISTRY.F` stay untrimmed.
  - Typed `FLOAD` is already `: FLOAD INCLUDE ;` in tkernel. Original `Fkernel.f` `FLOAD` is `BL WORD COUNT INCLUDED`, and `DEFEXT$` is `F`. The host opener tries the name as given, then `.f`, then `.F`, when the last path component has no dot. `FLOAD Win32ForthZ/Resources/Library/Version` opens `Version.f`. `"OPEN` / `n"open` in `Utils.f` add the Forth path search. That path search is not on the Mac yet.
  - `DBGSRC1.F`, `Debug.f`, and `KEYBOARD.F` are included from `extend-mac.fth` unchanged. `LINEEDIT.F` is not: the console is Swift, so the Forth line editor stays in the archive.
  - `Debug.f` `colon?` compares a code field with `['] HEX @`. `code?` is `DUP @ SWAP CELL+ =`, which is true only when machine code sits in the parameter field. ARM64 code fields hold an offset from the code origin, so `code?` does not see CODE words as code. The file still loads. Fkernel names the debugger ticks (`'EXIT`, `EXITP`, `_EXIT`, `EXITM`, `&LOCAL`, `+OV?`) are supplied in `extend-mac.fth` / `Compat.fth` under those same names.
  - `Utils.f` starts with `conHndl call HideCaret`. The portable words after that (`,$` `.$` `.loaded` `NEEDS` `WHERE` `LOCATE` `VIEW` `ANEW` `RANDOM` `MS`) never compile unless the Win32 calls compile. Do not edit `Utils.f`. Bring those words across under the same names.
  - Disassembler: `DIS486.F` decodes 80386 bytes. Do not load it into the ARM64 kernel. An ARM64 disassembler uses the same outer words (`vocabulary disassembler`, `show-name`, the string buffer) and decodes ARM64. SEE then shows CODE words in that syntax.
  - OOP: `Class.fth` (the portable `Class.f`) loads. `GENERIC.F` and the window classes stay out. Doc: `CLASS.md`.
- Win32Forth editor (WinEd/WinView). `GENERIC.F` / `wined.F` are Win32 HWND wrappers. A Mac `Generic-Window` can use a 32-bit NSView table id and keep Forth class/lifecycle methods; `Call`/GDI/controls/dialogs stay on Win32ForthWin. Doc: `Resources/Docs/CLASS.md`.
- `FLOAT.F` is in the tree and is not included (x86 FPU). SEE still shows `CASE`/`OF` as `IF`/`ELSE` (Compat `OF` compiles `OVER = ?BRANCH`, not `_OF`). Strip remaining `w32z_img` loader debug prints.
- Of the 54 files `EXTEND.F` loads, 22 run from `extend-mac.fth`: Version, Primutil, Nforget, Pointer, DBGSRC1, Dthread, Order, Module, Ctype, Interpif, Transit, Fcases, Assert, Primhash, SEE, Debug, Build, Later, Keyboard, Words, Class, Environ. `START-STOP.F` also loads; it is not in that list of 54. `Class-mac.fth` is the Mac bodies for `Class.fth`. `FLOAT.F` does not load. The rest are not loaded: `LINEEDIT.F` (Swift console), `ANSFILE.F`, `Utils.f`, `DBGSRC2.F` (needs the file words), registry and file mapping, the x86 assembler and disassembler, and the Win32 window classes. `Fkernel.f` and `wined.F` are not loaded. The archive also holds demos and help that `EXTEND.F` never loads. `BLOCK.F`, `Hyper.f`, and `dfc.F` have no Win32 `Call`, and they need `OPEN-FILE` / `READ-FILE` before they can FLOAD.
- Win32ForthWin ARM64 and x64 consoles run this image. `CHDIR`, `DIR`, `EDIT`, and the ANSI file words are host words (v0.6.1). The x64 host is v0.7.0.

### Build

Requires full Xcode (Xcode-beta on this machine):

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
xcodebuild -project Win32ForthZ.xcodeproj -scheme Win32ForthZ -configuration Debug -derivedDataPath DerivedData build
open DerivedData/Build/Products/Debug/Win32ForthZ.app
```

ANS Forth only as far as original Win32Forth already was. Next: the portable part of `Utils.f`, then an ARM64 disassembler. `CHDIR`, `CD`, and `DIR` already run on the Windows host (v0.6.1). `LINEEDIT.F` and `FLOAT.F` stay out. Win32 `Call` files and the x86 assembler stay in the archive. The x64 Windows host has run (v0.7.0).
