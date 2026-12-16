\ APPSAVE-TEST.FTH — snapshot the running dictionary into build/Hello.app.
\ COLD has already loaded AutoLoad. The saved image must not load it again.

: APP-HI  ." hello-from-app" CR ;
APPSAVE build/Hello.app
APP-TURNKEY @ . DEPTH .
BYE
