# CMakeLists.txt - Android arm64-v8a static build of moonlight-common-c for PobR.
#
# Produces libpobr_mcc.a containing mcc + enet + nanors + the local AES-128
# implementation (src/pobr_platform_crypto_android.c), with mcc's OpenSSL
# based src/PlatformCrypto.c excluded.
#
# Configure (from an empty build dir):
#   cmake -G Ninja -S . -B build/android \
#     -DCMAKE_TOOLCHAIN_FILE=E:/POBR/_downloads/ndk/android-ndk-r27c/build/cmake/android.toolchain.cmake \
#     -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26 \
#     -DCMAKE_BUILD_TYPE=Release
#   cmake --build build/android

cmake_minimum_required(VERSION 3.20)
project(pobr_mcc_android LANGUAGES C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

# Path to the moonlight-common-c checkout (mcc). Override with -DPOBR_MCC_SRC=...
set(POBR_MCC_SRC "E:/POBR/_src/mcc/moonlight-common-c" CACHE PATH "moonlight-common-c checkout")
set(POBR_PSA_DIR "E:/POBR/_native/psa_android" CACHE PATH "psa_android directory")

if(NOT EXISTS "E:/POBR/_src/mcc/moonlight-common-c/src/Limelight.h")
    message(FATAL_ERROR "POBR_MCC_SRC does not look like moonlight-common-c")
endif()

# mcc sources. src/PlatformCrypto.c is intentionally NOT listed: the PobR
# implementation in src/pobr_platform_crypto_android.c provides the Plt* API.
set(MCC_SOURCES
    src/AudioStream.c
    src/ByteBuffer.c
    src/Connection.c
    src/ConnectionTester.c
    src/ControlStream.c
    src/FakeCallbacks.c
    src/InputStream.c
    src/LinkedBlockingQueue.c
    src/Misc.c
    src/Platform.c
    src/PlatformSockets.c
    src/RecorderCallbacks.c
    src/RtpAudioQueue.c
    src/RtpVideoQueue.c
    src/RtspConnection.c
    src/RtspParser.c
    src/SdpGenerator.c
    src/SimpleStun.c
    src/VideoDepacketizer.c
    src/VideoFormats.c
    src/VideoStream.c
)

# enet: unix.c is the POSIX platform layer for Android; win32.c must not be
# compiled here (it would duplicate the enet platform symbols).
set(ENET_SOURCES
    enet/callbacks.c
    enet/compress.c
    enet/host.c
    enet/list.c
    enet/packet.c
    enet/peer.c
    enet/protocol.c
    enet/unix.c
)

# nanors: the base Reed-Solomon implementation only. The rs16*/oblas16* files
# are alternative (16-bit) variants that mcc does not use.
set(NANORS_SOURCES
    nanors/rs.c
    nanors/deps/obl/oblas_common.c
    nanors/deps/obl/oblas_lite.c
)

set(POBR_CRYPTO_SOURCES
    E:/POBR/_native/psa_android/src/pobr_aes.c
    E:/POBR/_native/psa_android/src/pobr_crypto_core.c
    E:/POBR/_native/psa_android/src/pobr_platform_crypto_android.c
)

set(POBR_MCC_ABS_SOURCES
    "E:/POBR/_src/mcc/moonlight-common-c/src/AudioStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/ByteBuffer.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/Connection.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/ConnectionTester.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/ControlStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/FakeCallbacks.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/InputStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/LinkedBlockingQueue.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/Misc.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/Platform.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/PlatformSockets.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RecorderCallbacks.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtpAudioQueue.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtpVideoQueue.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtspConnection.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtspParser.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/SdpGenerator.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/SimpleStun.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/VideoDepacketizer.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/VideoFormats.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/VideoStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/callbacks.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/compress.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/host.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/list.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/packet.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/peer.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/protocol.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/unix.c"
    "E:/POBR/_src/mcc/moonlight-common-c/nanors/rs.c"
    "E:/POBR/_src/mcc/moonlight-common-c/nanors/deps/obl/oblas_common.c"
    "E:/POBR/_src/mcc/moonlight-common-c/nanors/deps/obl/oblas_lite.c"
)
list(APPEND POBR_MCC_ABS_SOURCES
    "E:/POBR/_native/psa_android/src/pobr_aes.c"
    "E:/POBR/_native/psa_android/src/pobr_crypto_core.c"
    "E:/POBR/_native/psa_android/src/pobr_platform_crypto_android.c"
)

add_library(pobr_mcc STATIC 
    "E:/POBR/_src/mcc/moonlight-common-c/src/AudioStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/ByteBuffer.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/Connection.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/ConnectionTester.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/ControlStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/FakeCallbacks.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/InputStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/LinkedBlockingQueue.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/Misc.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/Platform.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/PlatformSockets.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RecorderCallbacks.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtpAudioQueue.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtpVideoQueue.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtspConnection.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/RtspParser.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/SdpGenerator.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/SimpleStun.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/VideoDepacketizer.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/VideoFormats.c"
    "E:/POBR/_src/mcc/moonlight-common-c/src/VideoStream.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/callbacks.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/compress.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/host.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/list.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/packet.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/peer.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/protocol.c"
    "E:/POBR/_src/mcc/moonlight-common-c/enet/unix.c"
    "E:/POBR/_src/mcc/moonlight-common-c/nanors/rs.c"
    "E:/POBR/_src/mcc/moonlight-common-c/nanors/deps/obl/oblas_common.c"
    "E:/POBR/_src/mcc/moonlight-common-c/nanors/deps/obl/oblas_lite.c"
    "E:/POBR/_native/psa_android/src/pobr_aes.c"
    "E:/POBR/_native/psa_android/src/pobr_crypto_core.c"
    "E:/POBR/_native/psa_android/src/pobr_platform_crypto_android.c"
)

set_target_properties(pobr_mcc PROPERTIES
    OUTPUT_NAME pobr_mcc
    ARCHIVE_OUTPUT_DIRECTORY "E:/POBR/_native/psa_android/build/android/lib"
)

# mcc exposes its public headers from <mcc>/src (its CMakeLists does
# target_include_directories(... PUBLIC src)), so consumers include
# <Limelight.h> and <PlatformCrypto.h> with -I<mcc>/src.
target_include_directories(pobr_mcc
    PUBLIC
        "E:/POBR/_src/mcc/moonlight-common-c/src"
        "E:/POBR/_src/mcc/moonlight-common-c/enet/include"
    PRIVATE
        "E:/POBR/_src/mcc/moonlight-common-c/nanors"
        "E:/POBR/_src/mcc/moonlight-common-c/nanors/deps"
        "E:/POBR/_src/mcc/moonlight-common-c/nanors/deps/obl"
        "E:/POBR/_native/psa_android/src"
)

# HAS_SOCKLEN_T tells enet that socklen_t exists (true for Android bionic).
target_compile_definitions(pobr_mcc PRIVATE HAS_SOCKLEN_T)

target_compile_options(pobr_mcc PRIVATE
    -O2
    -fPIC
    -Wall
    -Wno-unused-parameter
    -Wno-unused-function
    -Wno-sign-compare
    -Wno-missing-field-initializers
)

# Minimal link/behaviour test. Builds an arm64-v8a PIE executable that can be
# pushed to a device with adb and run directly from a shell.
add_executable(pobr_mcc_selftest "E:/POBR/_native/psa_android/test/mcc_selftest.c")
target_link_libraries(pobr_mcc_selftest PRIVATE pobr_mcc)
target_compile_options(pobr_mcc_selftest PRIVATE -O2 -Wall)
set_target_properties(pobr_mcc_selftest PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "E:/POBR/_native/psa_android/build/android/bin"
)

# The crypto known-answer tests are also built for arm64 so the vectors can be
# re-run on a device; they are verified natively on the build host as well.
add_executable(pobr_crypto_selftest
    "E:/POBR/_native/psa_android/src/pobr_aes.c"
    "E:/POBR/_native/psa_android/src/pobr_crypto_core.c"
    "E:/POBR/_native/psa_android/test/selftest_core.c"
)
target_include_directories(pobr_crypto_selftest PRIVATE "E:/POBR/_native/psa_android/src")
target_compile_options(pobr_crypto_selftest PRIVATE -O2 -Wall -Wno-unused-parameter)
set_target_properties(pobr_crypto_selftest PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "E:/POBR/_native/psa_android/build/android/bin"
)
