\ META-SELF.FTH — the running kernel writes the next kernel image.
\ COLD has already loaded AutoLoad. The output name is not build/tkernel.img,
\ so the image being executed is left intact. Does not FLOAD Fkernel.f.

S" Win32ForthZ/Kernel/asmarm.fth" INCLUDED
S" Win32ForthZ/Kernel/meta.fth" INCLUDED
S" build/tkernel-next.img" META-OUT
S" Win32ForthZ/Kernel/tkernel.fth" INCLUDED
BYE
