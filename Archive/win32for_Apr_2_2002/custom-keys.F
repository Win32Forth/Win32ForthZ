\ CUSTOM-KEYS.F
\ Custom keys for John Peters
\ E becomes not unique when reused in my application.
\ It is used to stand for ea. as in 100 e
\ We also use c as per hundred and m as per thousand.

forth also forth definitions
: V          z ;
: Load   Fload ;
: VV      View ;
: BB   ( word -- )   Browse ;      \ This one works from here!!
: ED   ( name )  Z ;     \ Split brain  use OO

\ : VP   ( -- )  [ editor ]  close-text ;  \ Says undefined yet hyper works!!


\ Alias .order order \ Not working here
\ Alias .vocs vocs   \ Not working here



Comment:  SPECIFICATIONS  How it should be.

V   ( ---- )  Activate the editor & move the cursor to the currently open file.
              Position the cursor at the location where it was last time.
              It is used only after opening a file or if a file is still open.

VV  ( word )  Short hand for View. View the source of a word in the editor

BB  ( word )  Browse the given word ready to hyper-link around.
              Do not exit browse mode and fall in to edit mode.

VP  ( ---- )  Short for View-Previous re-opens the previous file in a list
              Remembers where the cursor was the last time.
Comment;

(( STATE SMART AUTOMATION

BB VV ED all can be programmed to work either with a given word or a given file.

INSERT mode to be indicated in the dark blue line at the top of screen.

))

