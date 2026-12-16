\ Scrolling can be stopped and restarted by use of almost any key.
\ The Escape key and the Enter key are used to interrupt the action.
\ The original version only used the ESC key to interrupt WORDS etc.
\ Modified by John Peters via the example in F83s

: _START-STOP   ( -- )
                KEY?
                IF KEY  10 DIGIT ( number keys select delay )
                        IF 2 * DELAYS + W@ TO SCREENDELAY
                        ELSE   13 = IF ABORT THEN  WAIT
                        THEN
                THEN ;

' _START-STOP IS START/STOP

\ It will be even better to let the enter key do a stop or restart and
\ require two tapps of the enter key to stop once and for all.
\ March 23rd, 2002 - 19:56  jap                    

