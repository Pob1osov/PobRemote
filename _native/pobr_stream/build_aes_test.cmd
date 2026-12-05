@echo off
call "E:\POBR\VS2022\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 10
cd /d E:\POBR\_native\pobr_stream || exit /b 11
if not exist build-test mkdir build-test
cl /nologo /utf-8 /std:c11 /W3 /I src /Fe:build-test\pobr_aes_check.exe /Fo:build-test\ test\pobr_aes_check.c src\pobr_aes.c
if errorlevel 1 exit /b 12
build-test\pobr_aes_check.exe
exit /b %ERRORLEVEL%
