#include "resforth.h"
#define MAX_SBUF 300

extern char sbuf[];
extern HWND hwnd;
extern int winsize;
extern int *imageL;

#define ENTRY int __stdcall

ENTRY Bye (int);
void message (char *s);
void unload (void);
void ForthCleanup (void);
void DLLunrun (void);
int DLLrun (void);
HKEY RegGetKey (void); 

#define ORIG        0     
#define MAGICN      ORIG+1
#define DSIZE       MAGICN+1
#define DACTUAL     DSIZE+1
#define HSIZE       DACTUAL+1
#define HACTUAL     HSIZE+1
#define HSEPARATE   HACTUAL+1
#define CENTRY      HSEPARATE+1
#define TABLE       CENTRY+1
#define HINST       TABLE+1
#define CMDLEN      HINST+1
#define CMDADR      CMDLEN+1
#define HCON        CMDADR+1
#define EXCEPT      HCON+1
#define EXREC       EXCEPT+1
#define EXRSTK      EXREC+1
#define CLFORTH     EXRSTK+4
#define DLLINIT     CLFORTH+1
#define DLLNTRY     DLLINIT+1
#define MSGNTRY     DLLNTRY+1
#define WINMSGNTRY  MSGNTRY+1
#define HEADLENGTH  WINMSGNTRY+1
