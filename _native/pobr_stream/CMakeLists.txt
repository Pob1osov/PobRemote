cmake_minimum_required(VERSION 3.20)
project(pobr_stream C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()

set(POBR_MCC_DIR "E:/POBR/_src/mcc/moonlight-common-c" CACHE PATH "moonlight-common-c 源码目录")
set(POBR_FFMPEG_ROOT "E:/POBR/_native/ffmpeg" CACHE PATH "FFmpeg 共享版根目录")

# ---- moonlight-common-c：除 PlatformCrypto.c 外全部编译，加密改由 CNG 实现 ----
file(GLOB POBR_MCC_SOURCES CONFIGURE_DEPENDS "${POBR_MCC_DIR}/src/*.c")
list(REMOVE_ITEM POBR_MCC_SOURCES "${POBR_MCC_DIR}/src/PlatformCrypto.c")

add_library(pobr_mcc STATIC
  ${POBR_MCC_SOURCES}
  "${POBR_MCC_DIR}/nanors/rs.c"
  "${POBR_MCC_DIR}/nanors/deps/obl/oblas_common.c"
  "${POBR_MCC_DIR}/nanors/deps/obl/oblas_lite.c"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/pobr_platform_crypto_win.c"
)

target_include_directories(pobr_mcc PUBLIC "${POBR_MCC_DIR}/src")
target_include_directories(pobr_mcc PRIVATE
  "${POBR_MCC_DIR}/nanors"
  "${POBR_MCC_DIR}/nanors/deps"
  "${POBR_MCC_DIR}/nanors/deps/obl"
)
target_compile_definitions(pobr_mcc PUBLIC HAS_SOCKLEN_T PRIVATE NDEBUG)

add_subdirectory("${POBR_MCC_DIR}/enet" "${CMAKE_CURRENT_BINARY_DIR}/enet")
# 临时：ENet 断连打点（调试控制流被断开的问题）
target_compile_definitions(enet PRIVATE POBR_ENET_DEBUG)
target_link_libraries(pobr_mcc PUBLIC enet ws2_32 winmm bcrypt)

if(MSVC)
  target_compile_options(pobr_mcc PRIVATE /W3 /wd4100 /wd4232 /wd5105 /utf-8 /experimental:c11atomics)
endif()

# ---- FFmpeg 共享版（libavcodec / libavutil / libswscale）----
add_library(pobr_ffmpeg INTERFACE)
target_include_directories(pobr_ffmpeg INTERFACE "${POBR_FFMPEG_ROOT}/include")
target_link_libraries(pobr_ffmpeg INTERFACE
  "${POBR_FFMPEG_ROOT}/lib/avcodec.lib"
  "${POBR_FFMPEG_ROOT}/lib/avutil.lib"
  "${POBR_FFMPEG_ROOT}/lib/swscale.lib"
)

add_library(pobr_decode STATIC src/pobr_decode.c)
target_include_directories(pobr_decode PUBLIC src include)
target_link_libraries(pobr_decode PUBLIC pobr_ffmpeg)

# ---- 对外 DLL ----
add_library(pobr_stream SHARED src/pobr_stream.c)
target_include_directories(pobr_stream PUBLIC include src)
target_compile_definitions(pobr_stream PRIVATE POBR_STREAM_EXPORTS)
target_link_libraries(pobr_stream PRIVATE pobr_mcc pobr_decode pobr_ffmpeg)
if(MSVC)
  target_compile_options(pobr_stream PRIVATE /utf-8)
endif()

add_executable(pobr_probe test/pobr_probe.c)
target_link_libraries(pobr_probe PRIVATE pobr_stream pobr_ffmpeg)

add_executable(pobr_decode_check test/pobr_decode_check.c)
target_link_libraries(pobr_decode_check PRIVATE pobr_stream pobr_decode pobr_ffmpeg)

# 把 FFmpeg 运行时 DLL 拷到可执行文件旁边
file(GLOB POBR_FFMPEG_DLLS "${POBR_FFMPEG_ROOT}/bin/*.dll")
foreach(dll ${POBR_FFMPEG_DLLS})
  add_custom_command(TARGET pobr_stream POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${dll}" "$<TARGET_FILE_DIR:pobr_stream>")
  add_custom_command(TARGET pobr_probe POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${dll}" "$<TARGET_FILE_DIR:pobr_probe>")
  add_custom_command(TARGET pobr_decode_check POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${dll}" "$<TARGET_FILE_DIR:pobr_decode_check>")
endforeach()
