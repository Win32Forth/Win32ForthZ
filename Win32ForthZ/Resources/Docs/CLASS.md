# Win32Forth classes: generic OOP vs window host

Public-domain McKewan OOP (`Class.f`, 1994) plus what happens if
`Generic-Window`’s handle is an NSView instead of an HWND.

Sources in-tree:

| File | Role |
|---|---|
| `Resources/Library/primhash.fth` | selector hash (`unhash` `add-hash` `voc-pfa-size`) |
| `Resources/Library/Class.fth` | `:Class` `<Super` `:M` `;M` `Object` `String` `Rectangle` |
| `Archive/…/GENERIC.F` | `Generic-Window` (`hWnd` + USER32/GDI `Call`) |
| `Archive/…/Window.f` | `Window` `<SUPER Generic-Window` |
| `Archive/…/wined.F` | editor subclasses |

tkernel now has `DOES>`, runtime `VOCABULARY` (threads in the PFA),
`POSTPONE`, `ALLOCATE`, and the search-order words. `Class.fth` still does
not FLOAD: it needs `((findm))`, `primhash.fth` (`method-hash` `voc-pfa-size`
`add-hash`), ivar CODE, unnestm / m0cfa, locals, and FIND=msgFind. That
work is kernel, not GUI.

## Two layers

The class **language** is Forth. A class is a vocabulary with extra fields
(method dictionary, ivar dictionary, data size, indexed width, superclass).
Selectors end in `:`. `:M WM_PAINT` also accepts a Windows constant as the
selector id, which is how the wndproc looks up methods by message number.

The class **library** WinEd uses is a Win32 wrapper. `GENERIC.F` says
`Generic-Window` has one ivar, `hWnd`, and encapsulates every Win32 API
call that takes a window handle. Subclasses:

- `Window` — DC, paint, size, keys, mouse
- `Control` — subclassed USER32 controls
- `Dialog` — dialog templates

`Object`, `String`, and `Rectangle` have no HWND.

## CELL=4 and NSView

Apple Silicon NSView pointers are 64-bit. tkernel cells are 32-bit. A Forth
`int hWnd` cannot hold an `NSView *`.

The workable Mac handle is a **32-bit table index**. Forth stores `hView`
(1..N). Swift owns `views[hView] → NSView`. `GetHandle:` / `PutHandle:` keep
the same stack effects. `0` remains “no view”, same as `hWnd = 0`.

`rel>abs` is a Win32 `Call` artifact (image-relative Forth address → host
pointer). The Mac host takes origin-relative buffers and adds `x25` in C/Swift.
Method bodies must not `Call` USER32.

## If Generic-Window’s handle is that NSView id

Keep `:Class`, inheritance, ivars, and the **method names** that are really
object protocol. Replace the **bodies** that `Call` Win32. Host events call
into Forth; Forth does not run a wndproc.

### Lives as Forth (high compatibility)

Once `Class.fth` loads, WinEd-style source can keep:

- `:Class EditWindowClass <Super Child-Window`
- `ClassInit:` `Start:` `Close:` `On_Init:` `On_Done:` `On_Paint:` `On_Size:`
  `On_SetFocus:` `On_KillFocus:`
- `GetHandle:` `PutHandle:` `GetSize:` `SetSize:` `Width:` `Height:`
  `StartSize:` `StartPos:` `MinSize:` `Move:`
- `Child-Window`’s `Parent` as a **Forth object address** (already not an HWND)
- `String` / `Rectangle` (layout rects; flip Y at the host if AppKit is y-up)
- Buffer, colorizer, key-binding, search, and file logic that never `Call`

`Window.f` already keeps `Width` `Height` `OriginX` `OriginY` `have-focus?`
and click CFAs as Forth ivars. Those stay.

### Lives if the host maps events to the same selectors (medium)

`:M` can use a numeric selector. Control/window dispatch does
`msg obj>class MFA ((findm))`. If Swift translates:

| AppKit | Forth selector |
|---|---|
| `draw(_:)` | `On_Paint:` (or `WM_PAINT` if the constant is defined) |
| resize | `On_Size:` / `WM_SIZE` |
| `mouseDown` / `mouseUp` / `mouseMoved` | `WM_LBUTTONDOWN` / `UP` / `WM_MOUSEMOVE` |
| `keyDown` | `WM_KEYDOWN` / `WM_CHAR` |
| first responder | `On_SetFocus:` / `On_KillFocus:` |
| window close | `WM_CLOSE` |

then existing `:M WM_CHAR` methods still *find*. Their **bodies** must be
rewritten wherever they `Call` GDI, scroll APIs, or `GetDC`.

That is protocol compatibility, not binary compatibility.

### Dies without a Win32 emulation (little or no compatibility)

These assume USER32/GDI32/COMDLG32 and a 32-bit HWND:

| Area | Why |
|---|---|
| Almost all of `GENERIC.F` | `DestroyWindow` `InvalidateRect` `ShowWindow` `MoveWindow` `GetDC` `BeginPaint` `GetWindowLong` `SetMenu` `MessageBox` `GetDlgItem` `SendDlgItemMessage` … |
| `WindowStyle:` / `ExWindowStyle:` | `WS_*` / `WS_EX_*` bits |
| `WinDC` `Font` `ColorObject` | `HDC`, `LOGFONT`, GDI brush/pen |
| `On_Paint:` in WinEd | `GetDC`, `BitBlt`, `SelectObject`, offscreen bitmap |
| `CONTROL.F` | x86 wndproc thunk, `CallWindowProc`, control ids |
| `Dialog.f` / `.DLG` templates | `DialogBoxIndirect` |
| `Menu.f` | `HMENU` |
| `CALLBACK.F` | x86 stdcall thunks |
| File dialogs in `DC.F` | `GetOpenFileName` |
| `REGISTRY.F` / `WININET.DLL` | Windows only |
| `SetCapture` `GetSystemMetrics` `DragQueryFile` | USER32 |

A Mac `Generic-Window` can reimplement a **small** subset with the same
names: `DestroyWindow:` → remove the NSView, `Paint:` → `setNeedsDisplay`,
`Show:` → `isHidden`, `Move:` → `setFrame`, `SetText:` → title,
`SetFocus:` → `makeFirstResponder`, `GetClientRect:` → bounds (Y flip).
That is a new class with old selectors, not `GENERIC.F` FLOADed.

`GDIFlush:` `GetWindowLong:` `+Style:` `CheckRadioButton:`
`SendDlgItemMessage:` have no honest NSView meaning.

## What WinEd would look like

WinEd is ~9900 lines of subclasses (`EditWindowClass <super child-window`,
`WVToolBar <Super ToolBar`, dialogs, statusbar). Split roughly:

1. **OOP + editor model** (files, lines, color keys, search, key maps) —
   keep as Forth once `Class.fth` runs.
2. **Window protocol** (`Start:` `On_Paint:` `On_Size:` `WM_CHAR` …) —
   keep names; host implements create/draw/key; rewrite paint/scroll bodies.
3. **Win32 widgets** (toolbar, listbox, common dialogs, menus, GDI text) —
   replace with Mac views (NSText-like drawing in the host, NSSavePanel,
   NSMenu). Do not FLOAD `BUTTON.F` / `CONTROLS.F` / `Menu.f`.

So: **the OOP compiler is portable; Generic-Window as written is not;
a Generic-Window with a 32-bit NSView id can preserve the Forth class
tree and lifecycle methods; it cannot preserve Call/GDI/control/dialog
code.** Win32ForthWin still FLOADs the original `GENERIC.F` and `wined.F`.

## Mac Generic-Window shape

```
:Class Generic-Window  <Super Object
int hView          \ 32-bit host table id, 0 = none
:M ClassInit:   ClassInit: super  0 to hView  ;M
:M GetHandle:   hView  ;M
:M PutHandle:   to hView  ;M
:M DestroyWindow:  ( host releases views[hView] )  0 to hView  ;M
:M Close:       DestroyWindow: self  ;M
:M Paint:       ( host setNeedsDisplay )  ;M
;Class
```

`Start:` in `Window` calls the host to allocate an NSView, then
`PutHandle:`. Draw/key/resize callbacks from Swift do
`On_Paint: editWindow` (or `WM_PAINT WM: editWindow`).

## Next kernel gaps before Class.fth

`((findm))`, `method-hash` / `voc-pfa-size` (primhash.fth), ivar
fetch/store CODE, `unnestm`, locals / `LocalAlloc`, FIND = `msgFind`.
`DOES>`, `VOCABULARY`, `POSTPONE`, and `ALLOCATE` are in tkernel.
