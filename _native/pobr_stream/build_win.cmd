@echo off
setlocal
call E:\POBR\VS2022\VC\Auxiliary\Build\vcvars64.bat >nul
if errorlevel 1 (echo VCVARS_FAILED & exit /b 1)
set CMAKE=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe
set NINJA=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe
set SRC=E:\POBR\_native\pobr_stream
set BLD=%SRC%\build-win
"%CMAKE%" -S "%SRC%" -B "%BLD%" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_MAKE_PROGRAM="%NINJA%" -DPOBR_MCC_DIR=E:/POBR/_src/mcc-pins/b618ef2 -DPOBR_FFMPEG_ROOT=E:/POBR/_native/ffmpeg
if errorlevel 1 (echo CONFIGURE_FAILED & exit /b 2)
"%CMAKE%" --build "%BLD%" -j 8
if errorlevel 1 (echo BUILD_FAILED & exit /b 3)
echo BUILD_OK
dir /b "%BLD%\*.dll" "%BLD%\*.exe"
exit /b 0