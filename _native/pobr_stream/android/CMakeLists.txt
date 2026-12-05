# PobR Android 原生串流库：mcc（POSIX/Android 分支）+ AMediaCodec 硬解，导出与 Windows 相同的 pobr_stream.h。
# 不使用 mcc 自带 CMakeLists（它强制要求 OpenSSL），改为直接列出源文件；
# mcc 的加密由 src/pobr_platform_crypto_posix.c（自写 AES-128 GCM/CBC）实现。
cmake_minimum_required(VERSION 3.22)
project(pobr_stream LANGUAGES C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

if (NOT DEFINED POBR_MCC_DIR)
    set(POBR_MCC_DIR "E:/POBR/_src/mcc-pins/b618ef2")
endif()

get_filename_component(POBR_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/.." ABSOLUTE)

if (NOT EXISTS "${POBR_MCC_DIR}/src/Limelight.h")
    message(FATAL_ERROR "POBR_MCC_DIR not found: ${POBR_MCC_DIR}")
endif()

# ---------------------------------------------------------------- enet（mcc 依赖）
add_subdirectory("${POBR_MCC_DIR}/enet" "${CMAKE_BINARY_DIR}/enet")

# ---------------------------------------------------------------- mcc
file(GLOB POBR_MCC_SOURCES "${POBR_MCC_DIR}/src/*.c")
list(FILTER POBR_MCC_SOURCES EXCLUDE REGEX "/PlatformCrypto\\.c$")
list(FILTER POBR_MCC_SOURCES EXCLUDE REGEX "/RecorderCallbacks\\.c$")
list(APPEND POBR_MCC_SOURCES
    "${POBR_MCC_DIR}/nanors/rs.c"
    "${POBR_MCC_DIR}/nanors/deps/obl/oblas_common.c"
    "${POBR_MCC_DIR}/nanors/deps/obl/oblas_lite.c"
    "${POBR_ROOT}/src/pobr_platform_crypto_posix.c"
    "${POBR_ROOT}/src/pobr_aes.c"
)

add_library(pobr_mcc STATIC ${POBR_MCC_SOURCES})
target_include_directories(pobr_mcc SYSTEM PUBLIC "${POBR_MCC_DIR}/src")
target_include_directories(pobr_mcc SYSTEM PRIVATE
    "${POBR_MCC_DIR}/nanors"
    "${POBR_MCC_DIR}/nanors/deps"
    "${POBR_MCC_DIR}/nanors/deps/obl"
)
target_compile_definitions(pobr_mcc PUBLIC HAS_SOCKLEN_T PRIVATE NDEBUG)
target_compile_options(pobr_mcc PRIVATE -Wall -Wextra -Wno-unused-parameter)
target_link_libraries(pobr_mcc PUBLIC enet log m)

# ---------------------------------------------------------------- 解码器 + 对外 API
add_library(pobr_stream SHARED
    "${POBR_ROOT}/src/pobr_stream_posix.c"
    "${POBR_ROOT}/src/pobr_decode_android.c"
)
target_compile_definitions(pobr_stream PRIVATE POBR_STREAM_EXPORTS)
target_include_directories(pobr_stream PUBLIC "${POBR_ROOT}/include")
target_include_directories(pobr_stream PRIVATE "${POBR_ROOT}/src")
target_link_libraries(pobr_stream PRIVATE pobr_mcc mediandk android log)

set_target_properties(pobr_stream PROPERTIES PREFIX "lib" OUTPUT_NAME "pobr_stream")
