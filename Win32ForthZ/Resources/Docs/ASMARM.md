# Win32ForthZ infix AArch64 assembler

Public-domain cross assembler for the meta-compiler. Syntax follows
Win32Forth `486ASM.F` (Jim Schneider / Tom Zimmer): mnemonic first,
freestanding commas, `#` immediates, delayed assembly. Encodings follow
AArch64 and the EditForth `asmarm64.fth` tables. EditForth’s assembler is
postfix and was not written for a meta-compiler; this file is the
Win32Forth-style front end.

Cells are 32-bit (`CELL=4`). `W` and `X` registers both exist; immediates
fit in a 32-bit cell (`MOV W20 , # $12345678` is MOVZ+MOVK).

## Load

Not compiled into the kernel. From the project folder:

```
make test-asm
# or
cat Win32ForthZ/Kernel/asmarm.fth Win32ForthZ/Kernel/asmarm-test.fth | build/w32z
```

The Mac Swift console Tools → FLOAD can load `asmarm.fth`. Host `CODE`
plants bytes in the RW dictionary; Apple Silicon W^X means those bytes
are not executable. `meta.fth` binds `SET-CODE-C,` / `SET-CODE-HERE` to
`C,-T` / `HERE-T` so CODE bytes go into the target APP image.

A passing test run prints `ASMARM loaded ...` then `asmarm-test fails 0`.

## Syntax

```
CODE DROP
        LDR     W20 , [X22] , # 4
        NEXT
        END-CODE
```

| Form | Example |
|---|---|
| Register | `MOV W20 , W0`  `ADD W20 , W0 , W20` |
| Immediate | `ADD W20 , W20 , # 4`  `MOV W20 , # 1` |
| Unsigned offset | `LDR W20 , [X22]`  `LDR W20 , 4 [X22]` |
| Post-index | `LDR W20 , [X22] , # 4` |
| Pre-index writeback | `STR W20 , -4 [X22] !` |
| Extended register | `ADD X21 , X25 , W0 , UXTW`  `LDR W20 , [X25] W20 UXTW` |
| Local labels | `B.EQ @@1`  `@@1:`  (`@@1` … `@@9`) |
| Branch | `BR X1`  `BLR X0`  `B @@2`  `CBZ W0 , @@1` |

`LL-BIND` (`@@n:`) does `>R A; R>` so a pending mnemonic (for example `STR`’s `-4`) does not steal the label id, then patches matching refs with `BEGIN`/`WHILE`/`1+`. That walk has to stay off Forth `I` / `DO`: after tkernel defines `CODE I`, `I` is the loop-index primitive. Unbound `LL-ABS` notes the tag (`DUP IF NIP EXIT THEN DROP DUP LL-NOTE`) so a forward `CBZ W20 , @@1` encodes a real displacement, not `CBZ` to itself.

`,` is an operand separator (a no-op). `#` pushes an immediate *marker*;
the number itself stays on the Forth data stack as an extra. `!` in the
ASSEMBLER vocabulary is writeback, not Forth store. Unsigned scaled
offsets are a bare extra before the mem operand (`4 [X22]`), not `# 4`.

Delayed assembly: the mnemonic records the instruction; the next mnemonic
or `A;` finishes it (same rule as 486ASM). `(OP-S)` does `>R A; R>` so the
new mnemonic’s xt is not seen as an extra of the previous instruction.

## VM aliases

| Name | Register |
|---|---|
| TOS | W20 |
| IP | X19 |
| WA | X21 |
| DSP | X22 |
| RSP | X23 |
| ORIG | X25 |
| CBASE | X27 |

Macros `NEXT`, `NEXT,`, `DPUSH`, and `DPOP` match `Kernel/forth.s`.

## Cross-assembly (Meta.f)

Emit is deferred through `'CODE-C,` `'CODE-D,` `'CODE-HERE` `'CODE-C!`
`'CODE-D!` `'CODE-C@` `'CODE-D@`, matching 486ASM `CODE-C,` / `CODE-HERE`.

```
' C,-T  SET-CODE-C,
' HERE-T SET-CODE-HERE
```

`INIT-CODE-EMIT` binds them back to host `C,` `,` `HERE`.

`CODE` / `NCODE` / `END-CODE` / `C;` / `LABEL` / `MACRO:` / `ENDM` are the
Win32Forth names. Redefine `'CODE` / `'END-CODE` if the meta-compiler needs
target headers instead of host `CREATE`.

## Files

- `Win32ForthZ/Kernel/asmarm.fth` — assembler
- `Win32ForthZ/Kernel/asmarm-test.fth` — encoding checks vs `as` goldens
- EditForth `asmarm64.fth` — postfix encoding reference only
