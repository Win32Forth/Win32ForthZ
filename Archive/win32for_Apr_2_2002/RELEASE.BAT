@echo off
rem release.bat
copy c:\win32for\builtby\builtby.f c:\win32for\builtby.f
rem build FKERNEL.IMG from FKERNEL.F
win32for.exe fload meta.f bye
copy fkernel.exe kernel.bin
fkernel.exe fload extend.f bye
win32for.exe fload wined.f bye
copy c:\win32for\builtby\builtby2.f c:\win32for\builtby.f
win32for.exe fload release.f files2iss bye






