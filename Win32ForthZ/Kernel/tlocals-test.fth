\ TLOCALS-TEST.FTH — tkernel { } locals smoke
\ Public domain. Loaded by make test-locals.

VARIABLE TFAILS  0 TFAILS !

: TEXPECT  ( got exp -- )
  2DUP = IF 2DROP ELSE 1 TFAILS +!  ." texp " SWAP . . CR THEN ;

: T1 { a -- } a 1+ ;
5 T1 6 TEXPECT

: T2 { a b -- } a b + ;
3 4 T2 7 TEXPECT

: T3 { a \ b -- } 10 TO b a b + ;
5 T3 15 TEXPECT

: T4 { a -- } 9 TO a a ;
0 T4 9 TEXPECT

: T5 { \ buf -- } 8 LOCALALLOC: buf  65 buf C! buf C@ ;
T5 65 TEXPECT

: T6 { a -- } a 1+ ;
: T7 { a b \ c -- } a b + TO c c 1+ ;
10 20 T7 31 TEXPECT

: T8 { n \ s -- } 0 TO s n 0 DO I +TO s LOOP s ;
10 T8 45 TEXPECT

DEPTH 0 TEXPECT

1 VALUE VV
3 +TO VV
VV 4 TEXPECT

." tlocals-test fails " TFAILS @ . CR
