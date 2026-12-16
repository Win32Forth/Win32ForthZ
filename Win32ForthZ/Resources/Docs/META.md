# Win32ForthZ metacompiler

Public-domain slim port of Win32Forth `Meta.f` (Andrew McKewan, November 1995).
It runs on the Mac host kernel and writes a dual APP+SYS image
(`build/tkernel.img`). Target code is AArch64, assembled with
`Kernel/asmarm.fth`. Original `Fkernel.f` is x86 and is not loaded.

Cells are 32-bit. Target addresses are offsets from image origin `X25`.

## Load

From the project folder:

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
make test-meta
```

That loads `asmarm.fth`, `meta.fth`, and `tkernel.fth` via `meta-run.fth`,
then checks that `build/tkernel.img` is non-empty.

Manual:

```
build/w32z < Win32ForthZ/Kernel/meta-run.fth
```

A passing run prints `Metacompiler Loaded`, target HERE sizes,
`No words Unresolved`, and the byte counts written to `build/tkernel.img`.

## Files

| File | Role |
|---|---|
| `Kernel/meta.fth` | Metacompiler (vocs, dual buffers, HEADER, CODE, `:`, DUAL-SAVE) |
| `Kernel/tkernel.fth` | ARM64 target kernel: boot cells, runtime, CODE primitives, colon interpreter, `DUAL-SAVE` |
| `Kernel/meta-run.fth` | `INCLUDED` of assembler + meta + tkernel |
| `Kernel/asmarm.fth` | Infix AArch64 assembler (`SET-CODE-*` bound to `C,-T` / `HERE-T`) |
| `Kernel/tkernel_load.c` | Dual-map loader: file → RW mmap, heads at `SSEPARATION`, RX alias |
| `Kernel/tkernel_enter.s` | Enter image: x25=RW, x27=RX, IP=ENTRY, DSP/RSP from SP0/RP0 |
| `tools/w32z_img.entitlements` | `allow-jit` and `allow-unsigned-executable-memory` |

## Search orders

Four vocabularies, same names as original Meta.f: META, TARGET, TRANSITION,
FORWARD.

| Word | Search order |
|---|---|
| `IN-FORTH` | FORTH |
| `IN-META` | FORTH META (CURRENT=META) |
| `IN-TRANSITION` | TRANSITION TARGET FORWARD (`3 SET-ORDER`) |

`IN-TRANSITION` uses the wordlist constants rather than `ONLY FORWARD ALSO
TARGET ALSO TRANSITION`. After `ONLY FORWARD`, TARGET and TRANSITION live
in FORTH, so a VOCABULARY `DOES>` walk that only searched CONTEXT used to
miss and leave CONTEXT as FORWARD.

`]` (target colon compiler) switches to `IN-TRANSITION`. Host helpers such
as VALUE ORIGIN stay findable because `nfa_from_cfa` also walks CURRENT and
FORTH-WORDLIST.

## Dual image

`IMAGE` / `HIMAGE` are 64 KB buffers (`/IMAGE`), taken with `ALLOCATE`.
The host allots that from its dictionary; the loaded kernel bumps `HEAP-PTR`.
Either way the address is an offset `SAVE2` can write. Target DP is `DP-T`
(APP) and `DP-H` (heads, origin + `SSEPARATION`).

The file holds `AACTUAL` + `SACTUAL` only (about 22372 + 7760). Room in the
loaded image is the original Meta.f split: `SSEPARATION` 768 KB, `APPSIZE`
700 KB, `SYSSIZE` 400 KB. AutoLoad, the assembler, and `meta.fth` compile
into that gap. `HEAP-PTR` starts at `SSEPARATION + SYSSIZE`. The loader map
is 4 MB, with stacks at the top.

| Word | Effect |
|---|---|
| `THERE` | `taddr ORIGIN - IMAGE +` — address of a target APP cell |
| `ADDR-H` | address of a target header cell |
| `C,-T` `,-T` `S,-T` | store into APP |
| `C,-H` `,-H` `S,-H` | store into heads |
| `DUAL-SAVE` | `Haddr Hlen Daddr Dlen`, then the filename. `SAVE2` |
| `META-OUT` | `( a u -- )` copy a filename; `DUAL-SAVE` uses it instead of the source name |

`SAVE2` is `( haddr hlen daddr dlen addr u -- ior )`. It writes dictionary
bytes then header bytes through `w32z_host_save2`. The loaded image plants
that pointer at origin `0xA8`. The path is copied onto the CPU stack
(259 bytes, null in a 272-byte buffer). Image offset `SCRATCH` (0x800) is the
outer interpreter’s one-cell RETC buffer; a path copy there used to smash
that cell and NEXT into the filename.

## Circular build

`build/w32z` (`forth.s`) is only the bootstrap. `make test-meta` runs
`meta-run.fth` and writes `build/tkernel.img` (image A).

`Kernel/meta-self.fth` is for a booted image, after AutoLoad: assembler,
metacompiler, `META-OUT` of `build/tkernel-next.img`, then `tkernel.fth`.
Image A writes B, and B writes C. `make test-circle` checks that B and C
are the same file and that C prints `5` for `2 3 + .`. A matches B as well.

`build/` is gitignored, so a fresh tree still starts from `forth.s`.
The library is not baked into the image. The next COLD compiles it from source.

Target `>WORDLIST` is `>BODY 2 CELLS +` (the thread table). That matches
kernel `VOCABULARY` and Order.f. Host `>WORDLIST` stays `>BODY @`.

`S,-T` / `S,-H` use `BEGIN DUP WHILE` (this kernel’s `0 0 DO` does not run
zero times).

## Assembler bind

After the buffers exist:

```
' HERE-T SET-CODE-HERE
' C,-T   SET-CODE-C,
' ,-T    SET-CODE-D,
```

ASSEMBLER `NEXT` for the target is image-relative (`X25`), matching target
CFA cells. Host `asmarm.fth` `NEXT` uses `X27` (W^X code origin) and is left
alone.

## Defining words

Meta `HEADER` builds a separated head in HIMAGE (OFA, name, count, view, LFA,
cfa-ptr) and hashes into `FORTH-THREADS`. Target `HEADER` in `tkernel.fth`
does the same at runtime against `CURRENT @` and `SDP` (SYS).

`TARGET-CREATE` also `CREATE`s a host TARGET word whose `DOES>` plants the
target CFA (`MAKE-CODE`).

`CODE` / `LABEL` / `CREATE` / `VARIABLE` / `CONSTANT` / `:` are META words.
Host `CREATE`/`CONSTANT` are aliased as `HCREATE`/`HCONSTANT` before META
redefines those names (this kernel does not SMUDGE). `T-IN` is `FORTH
VARIABLE T-IN META` so it stays a host VARIABLE after META `VARIABLE`
exists.

META `:` is the last definition in `meta.fth`, so host `:` remains visible
for `.UNRESOLVED` and friends.

Transition words (`T: IF THEN ; ." S"` …) compile target control flow and
strings. Unresolved target names become FORWARD links.

## Host requirements

Already on the Mac kernel before `meta.fth` loads:

- `DOES>` (VALUE, VOCABULARY, TARGET `DOES>`)
- `INCLUDED` / `REFILL` / `(INCLUDED)`
- `SAVE2`
- `ALLOCATE` (host allots from HERE; the target bumps `HEAP-PTR`)
- `POSTPONE` / `SLITERAL`
- `VOCABULARY` / `WORDLIST` / `SET-ORDER`
- Compiling `."` / `S"`
- `ONLY` leaves `FORTH-WORDLIST` in the search order
- Infix assembler with `SET-CODE-*`

## Target kernel (`tkernel.fth`)

Boot cells at origin 0:

```
ORIG, MAGIC# (26350037), APPSIZE, AACTUAL, SYSSIZE, SACTUAL, SSEPARATION, ENTRY
```

`AACTUAL` / `SACTUAL` are filled in before `DUAL-SAVE`.

Runtime: `DOCOL` `DOVAR` `DOCON`.

CODE: `UNNEST` `EXIT` `LIT` `EXECUTE` `NOOP` `BRANCH` `?BRANCH` `(DO)` `(LOOP)`
`UNLOOP` `I` `LEAVE`, stack (`DROP` … `TUCK`, `>R` `R>` `R@`), memory
(`@` `!` `+!` `C@` `C!`), ALU and compares, `CELL+` `CELLS`, `(S")`.

Colon: `WORD` `FIND` `NUMBER?` `INTERPRET` `QUIT` `COLD`, plus `TYPE` `EMIT`
`ACCEPT` `.` `U.`, `HEADER` `:` `;` `CREATE` `VARIABLE` `CONSTANT` `[` `]`
`LITERAL` `SMUDGE` `HIDE` `REVEAL` `WORDS` `CATCH` `THROW` `ABORT` `DEFER`
`IS` `VALUE` `TO` `'` `[']` `CHAR` `[CHAR]` `RECURSE`, IMMEDIATE
`IF` `THEN` `ELSE` `BEGIN` `UNTIL` `AGAIN` `WHILE` `REPEAT` `DO` `LOOP`,
and `INCLUDED` `INCLUDE` `FLOAD` `REFILL` plus IMMEDIATE `\` `(`,
`DOES>` `VOCABULARY` `WORDLIST` `ALSO` `PREVIOUS` `ONLY` `DEFINITIONS`,
`POSTPONE` `SLITERAL` `PARSE` compiling `."` / `S"`, `ALLOCATE`.
`' (S") RESOLVES <(S")>` and `' (.") RESOLVES <(.")>`. `(.")` is
`R> COUNT 2DUP + 1+ ALIGNED >R TYPE`. Target `;` inlines `0 STATE !`
because TRANSITION `[` would exit the meta compiler. `:` SMUDGEs LAST
(Win32Forth unlink via `LAST-LINK`); `;` REVEALs. `LITERAL` is IMMEDIATE
`(LIT) COMPILE, ,`. `WORDS` prints `CONTEXT @`. `DEFER` uses `DODEFER`
(body xt, same path as EXECUTE). `VALUE` uses `DOCON`; `TO`/`IS` store
`>BODY`. QUIT CATCHes INTERPRET.

W^X: `DOES>` cannot plant a native `CALL DODOES` in APP. `DOES>` compiles
`(DOES)`, which stores the does-body IP in VIEW (nfa+1) and patches LAST’s
CFA to `DODOES`. `DODOES` pushes PFA and CFA then branches to `(DODOES-GO)`
(xt at origin 0xC0). `(DODOES-GO)` uses `NFA-FROM-CFA` and `IP!`. `T: DOES>`
plants `(DOES)` so meta-compiled `VOCABULARY` works. Kernel `FORTH` stays
`DOVOC`; runtime `VOCABULARY` uses `DOES> 2 CELLS + CONTEXT !` with threads
in the PFA (`#WORDLIST` / `LINK,`). Meta `POSTPONE` is MAKE-CODE, so target
`."` / `S"` inline `(SLIT,)` rather than `POSTPONE SLITERAL`.

`?BRANCH` / `BRANCH` offsets match Meta.f `?>MARK` (offset relative to the
offset cell). `(DO)` consumes the leave cell after its CFA; `(LOOP)` takes
a backward offset to the body.

Current image: APP ~15580 bytes, heads ~5760 bytes. `make test-img` loads
the dual RW+RX map and prints `5` for `2 3 + .`. `make test-inc` FLOADs
`inc-probe.fth` / `tinc-ok.fth` / nested `tinc-nest.fth`. `make test-does`
FLOADs `tdoes-test.fth` (`DOES>` / `VOCABULARY` / `POSTPONE`).

`@` / `!` / `C@` / `C!` use `ADD Xn, X25, Wt, UXTW` then a `[Xn]` load/store
(`STR` / `LDRB` have no UXTW form in `asmarm.fth` yet).

Target `#HASH` uses unsigned `U/` so the modulus matches host `udiv`.
`?UPPERCASE` stores through the character address (`OVER DUP C@` … `SWAP C!`).

System area (origin-relative, same as the host kernel so the loader can
plant I/O and stacks):

| Offset | Cell |
|---|---|
| 0x00 … 0x1C | ORIG, MAGIC#, APPSIZE, AACTUAL, SYSSIZE, SACTUAL, SSEPARATION, ENTRY |
| 0x80 / 0x88 / 0x90 / 0x98 | HOST_EMIT / HOST_KEY / HOST_KEYQ / HOST_RETC |
| 0xA0 / 0xB0 / 0xB8 | HOST_INCLUDED / HOST_REFILL / HOST_CLOSE |
| 0x100 / 0x104 | DP / SDP |
| 0x108 / 0x10C / 0x110 | >IN / STATE / BASE |
| 0x11C / 0x120 | CURRENT / CONTEXT (16 cells) |
| 0x184 / 0x188 | SP0 / RP0 |
| 0x200 / 0x320 | POCKET / TIB |
| 0x1000 | first CODE |

`FIND` is `( str -- str 0 | cfa flag )`. INTERPRET does `FIND ?DUP` then
`STATE @ =` (compile non-immediate, execute immediate or interpreting).
A miss keeps the counted string for `NUMBER?` and for `name ?`. COLD sets
`DECIMAL`, prints `Win32ForthZ tkernel`, and enters `QUIT`. `42 CONSTANT
ANSWER` at the end of tkernel is a load-time smoke (`ANSWER .` prints 42).
MATCH length-mismatch is `R> DROP 2DROP 0 EXIT` (nfa, len, and addr).
FIND’s voc-miss `IF` consumes the 0; do not `DROP` again (that ate CONTEXT
on empty threads such as `"2"`). The LFA walk then reaches later names
(`*` behind `HALIGN`, `2*` behind `TV`).

## Dual-map loader

`make test-img` builds `build/w32z_img` and runs:

```
printf '2 3 + .\nBYE\n' | build/w32z_img build/tkernel.img
```

The file is APP bytes then heads. The loader maps 1 MB RW (x25), copies APP
at origin 0 and heads at origin+`SSEPARATION`, then `mach_vm_remap`s the
same pages RX (x27). NEXT loads the CFA cell from x25 and `BR`s through x27.
It plants C `img_emit` / `img_key` / `img_keyq` / `w32z_img_retc` at the
HOST_* cells, plus `img_open_inc` / `img_refill` / `img_close_inc` at
`HOST_INCLUDED` / `HOST_REFILL` / `HOST_CLOSE`, and `SP0=MAP_SIZE-0x2000`,
`RP0=MAP_SIZE-0x1000`. `img_key` treats EOF as `exit(0)` so a piped `BYE`
or end-of-input does not loop `ok` forever. C file I/O nests up to 8
`FILE*`s and restores TIB/`SOURCE`/`>IN`; Forth `INCLUDED` interprets
each refilled line.

Interactive:

```
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
make test-meta
make build/w32z_img
./build/w32z_img ./build/tkernel.img
```

macOS may show a security dialog on the first codesigned `w32z_img` run.

## Next

A Mac editor host. `wined.F` is Win32 class/OOP and is not FLOADed.
Win32ForthWin starts after the Mac kernel meta-compiles.
