\ PRIMHASH.FTH — selector/name hash for Class.fth
\ Public domain. From Win32Forth PRIMHASH.F. No Win32 APIs.
\ Required before Class.fth: hashed vocabulary, unhash, add-hash, voc-pfa-size.

cr .( Loading Primitive Hash...)

\ -------------------- Object pointer --------------------

: OP@  OP @ ;   \ to allow UP to be kept in the EDX register
: OP!  OP ! ;

\ -------------------- Find Name for Hashed Value --------------------

17 #vocabulary hashed

    vocabulary classes
' classes here u< [if]    app-here ' classes >body -          \ voc-pfa-size 
                          5 cells app-reserve                 \ extra for a class
                          constant voc-pfa-size
                  [else]  sys-here ' classes >body -          \ voc-pfa-size
                          5 cells sys-reserve                 \ extra for a class
                          constant voc-pfa-size
                  [then]


' hashed vcfa>voc constant hash-wid

: unhash  ( hash-val -- addr len )
        hash-wid voc#threads ( #threads ) 0
        do      hash-wid i cells+
                begin   @ ?dup
                while   ( hash-val link-field )
                        2dup link> >body @ =
                        if      nip ( discard hash value )
                                l>name nfa-count ( addr len )
                                unloop exit
                        then
                repeat
        loop
        drop S" Unknown" ;

: ?unhash  ( hash-val -- f1 )
        hash-wid voc#threads ( #threads ) 0
        do      hash-wid i cells+
                begin   @ ?dup
                while   ( hash-val link-field )
                        2dup link> >body @ =
                        if      2drop true
                                unloop exit
                        then
                repeat
        loop    drop false ;

0 value obj-save

: .M0NAME       ( a1 -- )
                1 cells - @ unhash type space ;

: .M1NAME       ( a1 a2 -- a3 )
                2 cells - @ unhash type
                cell+   ( a1 becomes a3 )       \ skip next cell also
                dup @ ?dup
        if      obj-save
                if      obj-save cell - @           \ should use obj>CLASS, not yet there
                        voc-pfa-size cell+ +        \ should use IFA,       not yet there
                        begin   @ 2dup 3 cells+ @ u< 0=
                                start/stop
                        until   nip dup
                        if      cell+ @ unhash space type
                        else    drop ." ???"
                        then    space
                else    ." NULL "
                then
        else    ."  self "
        then    ;

: add-hash  ( addr len hash-val -- )
        >r 2dup hash-wid search-wordlist
        if
                r> 2drop 2drop  ( already found )
        else
                current @ >r
                hash-wid current !
                "header
                r> current !
                docon ,
                r> ,
        then ;


