@echo off
setlocal
call E:\POBR\VS2022\VC\Auxiliary\Build\vcvars64.bat >nul
if errorlevel 1 ( echo VCVARS_FAILED & exit /b 1 )
set PATH=C:\Program Files\Git\usr\bin;%PATH%
cd /d E:\POBR\_native\deps\openssl-src
if errorlevel 1 ( echo CD_FAILED & exit /b 1 )
echo === Configure ===
perl Configure VC-WIN64A no-shared no-asm no-tests no-docs --prefix=E:/POBR/_native/deps/openssl --openssldir=E:/POBR/_native/deps/openssl/ssl
if errorlevel 1 ( echo CONFIGURE_FAILED & exit /b 2 )
echo === nmake ===
nmake /nologo build_libs
if errorlevel 1 ( echo BUILD_FAILED & exit /b 3 )
echo === install_sw ===
nmake /nologo install_sw
if errorlevel 1 ( echo INSTALL_FAILED & exit /b 4 )
echo OPENSSL_BUILD_DONE
exit /b 0
