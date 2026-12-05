@echo off
setlocal
call "E:\POBR\VS2022\VC\Auxiliary\Build\vcvars64.bat" >nul
if errorlevel 1 ( echo VCVARS_FAILED & exit /b 1 )
cd /d E:\POBR\_native\psa_android
if not exist build\host mkdir build\host
cl /nologo /std:c11 /W4 /D_CRT_RAND_S /I src /I "E:\POBR\_src\mcc\moonlight-common-c\src" /Fo:build\host\ /Fe:build\host\selftest_platform.exe src\pobr_aes.c src\pobr_crypto_core.c src\pobr_platform_crypto_android.c test\selftest_platform.c
if errorlevel 1 ( echo COMPILE_FAILED & exit /b 2 )
echo BUILD_OK
build\host\selftest_platform.exe
echo RUN_EXIT=%ERRORLEVEL%
