@echo off
setlocal
set PSA=E:\POBR\_native\psa_android
set NDK=E:\POBR\_downloads\ndk\android-ndk-r27c
set CMAKE=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe
set NINJA=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja
set PATH=%NINJA%;%PATH%
if not exist "%NDK%\build\cmake\android.toolchain.cmake" ( echo NDK_TOOLCHAIN_MISSING & exit /b 1 )
cd /d "%PSA%" || exit /b 1
if exist build\android rmdir /s /q build\android
call "%CMAKE%" -G Ninja -S "%PSA%" -B "%PSA%\build\android" -DCMAKE_MAKE_PROGRAM=E:/POBR/VS2022/Common7/IDE/CommonExtensions/Microsoft/CMake/Ninja/ninja.exe -DCMAKE_TOOLCHAIN_FILE=%NDK%/build/cmake/android.toolchain.cmake -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26 -DCMAKE_BUILD_TYPE=Release
if errorlevel 1 ( echo CONFIGURE_FAILED & exit /b 2 )
call "%CMAKE%" --build "%PSA%\build\android" --parallel
if errorlevel 1 ( echo BUILD_FAILED & exit /b 3 )
echo BUILD_OK
exit /b 0
