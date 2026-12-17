\ files-win.fth — directory, file, and editor words for the Windows host.
\ Public domain.
\
\ ANSFILE.F, REGISTRY.F, Utils.f, and wined.F are 32-bit Win32 Call.
\ Those files stay in the archive. This file is the same words on the
\ ARM64 Windows host. (HOST) jumps to the stub planted at origin $190.
\ The Mac loader leaves that cell 0, and extend-mac.fth skips this file.

HEADER (HOST)  $190 ,

CREATE dir-buf 260 ALLOT

: current-dir$  ( -- a1 )
                dir-buf 0 (HOST) DROP
                dir-buf ;

: $current-dir! ( a1 -- f1 )
                1 (HOST) ;

: chdir         ( -<optional_new_directory>- )
                /parse-word dup c@
                if      dup 1+ $current-dir! drop
                then    drop
                cr ." Current directory: " current-dir$ count type ;

synonym cd chdir

: dir           ( -<name>- )
                /parse-word dup c@ 0=
                IF   s" *.*" pocket place
                THEN dup count + 1- c@ [char] : =
                IF   s" \" pocket +place
                THEN dup count + 1- c@ dup [char] \ = swap [char] / = or
                IF   s" *.*" pocket +place
                THEN drop
                pocket count 2 (HOST) drop ;

: edit          ( -<filename>- )
                /parse-word dup c@ 0=
                IF   drop cr ." EDIT needs a filename" EXIT THEN
                1+ 3 (HOST) drop ;

\ Same access constants as ANSFILE.F. BIN is a no-op there too.
1 31 LSHIFT CONSTANT r/o
1 30 LSHIFT CONSTANT w/o
r/o w/o OR CONSTANT r/w
: bin ;

: open-file       ( c-addr u fam -- fileid ior )       4 (HOST) ;
: create-file     ( c-addr u fam -- fileid ior )       5 (HOST) ;
: close-file      ( fileid -- ior )                    6 (HOST) ;
: read-file       ( c-addr u fileid -- u ior )         7 (HOST) ;
: write-file      ( c-addr u fileid -- ior )           8 (HOST) ;
: delete-file     ( c-addr u -- ior )                  9 (HOST) ;
: rename-file     ( c-addr1 u1 c-addr2 u2 -- ior )    10 (HOST) ;
: file-position   ( fileid -- ud ior )                11 (HOST) ;
: reposition-file ( ud fileid -- ior )                12 (HOST) ;
: file-size       ( fileid -- ud ior )                13 (HOST) ;
: file-status     ( c-addr u -- x ior )               14 (HOST) ;
: flush-file      ( fileid -- ior )                   15 (HOST) ;
: resize-file     ( ud fileid -- ior )                16 (HOST) ;
: file-append     ( fileid -- ior )                   17 (HOST) ;
: read-line       ( c-addr u1 fileid -- u2 flag ior ) 18 (HOST) ;
: write-line      ( c-addr u fileid -- ior )          19 (HOST) ;

CR .( files-win loaded)
