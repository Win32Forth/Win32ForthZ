\ \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
\ \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
\               MORE HTML tags for color, bold, srike-out etc.
\ March 23rd, 2002 - 19:29 JAP
\ \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\

\ The following 2 definitions are NOT Standard:
HTML: "<BL>"           BLUE    SetTextColor: dc ;
HTML: "<BK>"           BLACK   SetTextColor: dc ;

HTML:  "<R>"         LTRED     SetTextColor: dc ;  \ RDA March 16th, 2002 - 12:07
HTML: "</R>"         BLACK     SetTextColor: dc ;  \ RDA Found it
HTML:  "<BLUE>"      BLUE      SetTextColor: dc ;  \ JP+ March 16th, 2002 - 12:23
HTML: "</BLUE>"      BLACK     SetTextColor: dc ;  \ JP+ Added more colors
HTML:  "<MAGENTA>"   MAGENTA   SetTextColor: dc ;  \ JP-  Fuchsa?

HTML:  "<COMMENT:>"  LTBLUE    SetTextColor: dc ;
HTML:  "<COMMENT;>"  BLACK     SetTextColor: dc ;

HTML: "</MAGENTA>"   BLACK     SetTextColor: dc ;

HTML:  "<LTMAGENTA>" LTMAGENTA SetTextColor: dc ;
HTML: "</LTMAGENTA>" BLACK     SetTextColor: dc ;

HTML:  "<LTBLUE>"    LTBLUE    SetTextColor: dc ;
HTML: "</LTBLUE>"    BLACK     SetTextColor: dc ;

HTML:  "<CYAN>"      CYAN      SetTextColor: dc ;
HTML: "</CYAN>"      BLACK     SetTextColor: dc ;

HTML: "<BLACK>"      BLACK     SetTextColor: dc ;
HTML: "</END>"       BLACK     SetTextColor: dc ;
HTML: "</c>"         BLACK     SetTextColor: dc ;
