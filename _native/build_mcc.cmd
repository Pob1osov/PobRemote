@echo off
rem Build moonlight-common-c as a Windows x64 static library with MSVC + Ninja.
rem See E:\POBR\_native\README-build.md for the full story.
setlocal

call "E:\POBR\VS2022\VC\Auxiliary\Build\vcvars64.bat" >nul
if errorlevel 1 (
  echo VCVARS_FAILED
  exit /b 1
)

set "CMAKE=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
set "NINJA=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe"
set "SRC=E:\POBR\_src\mcc\moonlight-common-c"
set "BLD=E:\POBR\_native\build\mcc"
set "OSSL=E:/POBR/_native/deps/openssl"

if exist "%BLD%" rmdir /s /q "%BLD%"

"%CMAKE%" -S "%SRC%" -B "%BLD%" -G Ninja ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DBUILD_SHARED_LIBS=OFF ^
  -DCMAKE_C_COMPILER=cl ^
  -DCMAKE_MAKE_PROGRAM="%NINJA%" ^
  -DOPENSSL_ROOT_DIR=%OSSL% ^
  -DOPENSSL_USE_STATIC_LIBS=TRUE
if errorlevel 1 (
  echo CONFIGURE_FAILED
  exit /b 2
)

"%CMAKE%" --build "%BLD%" --parallel
if errorlevel 1 (
  echo BUILD_FAILED
  exit /b 3
)

echo BUILD_OK
dir /b "%BLD%\*.lib"
exit /b 0
