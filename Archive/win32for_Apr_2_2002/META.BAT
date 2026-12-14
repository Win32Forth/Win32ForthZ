@echo off
rem build FKERNEL.IMG from FKERNEL.F
win32for fload meta.f bye
copy fkernel.exe kernel.bin
