# moonlight-common-c for Android arm64-v8a (static library)

This directory builds **moonlight-common-c (mcc)** as a self-contained
\`arm64-v8a\` static library for Android, with **no OpenSSL dependency**: the
\`Plt*\` platform crypto API that mcc needs is implemented locally in plain C
(AES-128, CBC, GCM, PKCS#7, replay window, random numbers).

It also builds two runnable arm64-v8a PIE executables that prove the library
links and behaves:

* \`pobr_mcc_selftest\`   - links \`libpobr_mcc.a\`, calls mcc API + \`Plt*\` crypto
* \`pobr_crypto_selftest\` - AES/GCM/CBC known-answer vectors (FIPS-197, NIST)

---

## 1. Artifacts

| File | Size | SHA-256 |
|---|---|---|
| \`build/android/lib/libpobr_mcc.a\` | 1,797,406 B | \`6C110BA1506D25F900848E66659A7C401B7D4BE92C0A1278DF1207A12E5F7E84\` |
| \`build/android/bin/pobr_mcc_selftest\` | 652,560 B | \`F2EAFA15D67FBA79E175887E3FCABC6CF4E915687E24B9CD8D518C041AA5A22D\` |
| \`build/android/bin/pobr_crypto_selftest\` | 112,992 B | \`F622487D88C33D8C7F1A70935392D078D60927F7E5154CE7C1CEE21A30AC436B\` |

The archive contains **35 objects**: 21 mcc sources, 8 enet sources, 3 nanors
sources and 3 PobR crypto sources.

\`\`\`
AudioStream ByteBuffer Connection ConnectionTester ControlStream FakeCallbacks
InputStream LinkedBlockingQueue Misc Platform PlatformSockets RecorderCallbacks
RtpAudioQueue RtpVideoQueue RtspConnection RtspParser SdpGenerator SimpleStun
VideoDepacketizer VideoFormats VideoStream          (mcc, 21)
callbacks compress host list packet peer protocol unix   (enet, 8)
rs oblas_common oblas_lite                          (nanors, 3)
pobr_aes pobr_crypto_core pobr_platform_crypto_android   (PobR crypto, 3)
\`\`\`

ELF header of the self-test executables (verified with \`llvm-readelf -h\`):

\`\`\`
Class:   ELF64
Type:    DYN (PIE)
Machine: AArch64
NEEDED:  libm.so, libdl.so, libc.so
\`\`\`

---

## 2. Toolchain and sources

| Component | Version / path |
|---|---|
| NDK | \`E:\POBR\_downloads\ndk\android-ndk-r27c\` (r27c) |
| CMake | \`E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe\` 3.31.6 |
| Ninja | \`E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe\` 1.12.1 |
| mcc | \`E:\POBR\_src\mcc\moonlight-common-c\` @ \`b618ef2\` (Fix C23 const correctness warnings) |
| enet (submodule) | \`98dbb89\` |
| nanors (submodule) | \`a9b1636\` |
| Target | \`arm64-v8a\`, \`ANDROID_PLATFORM=android-26\` |
| Crypto | vendored in this directory, no external dependency |

---

## 3. Build (repeatable)

The whole build is driven by \`build_android.cmd\`:

\`\`\`bat
E:\POBR\_native\psa_android\build_android.cmd
\`\`\`

It deletes \`build\android\`, configures with the NDK toolchain and builds with
Ninja. Exit codes: 0 ok, 1 NDK missing, 2 configure failed, 3 build failed.
A full clean build takes about **3 seconds**.

The equivalent raw commands (from \`E:\POBR\_native\psa_android\`):

\`\`\`bat
set PATH=E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja;%PATH%
E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe ^
  -G Ninja -S . -B build\android ^
  -DCMAKE_MAKE_PROGRAM=E:/POBR/VS2022/Common7/IDE/CommonExtensions/Microsoft/CMake/Ninja/ninja.exe ^
  -DCMAKE_TOOLCHAIN_FILE=E:/POBR/_downloads/ndk/android-ndk-r27c/build/cmake/android.toolchain.cmake ^
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26 -DCMAKE_BUILD_TYPE=Release
E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe --build build\android --parallel
\`\`\`

CMake options:

* \`-DPOBR_MCC_SRC=<path>\` - mcc checkout (default \`E:/POBR/_src/mcc/moonlight-common-c\`)

Relevant compile flags applied to the library (see \`CMakeLists.txt\`):

\`\`\`
-std=c11 -O2 -fPIC -Wall -Wno-unused-parameter -Wno-unused-function
-Wno-sign-compare -Wno-missing-field-initializers -DHAS_SOCKLEN_T
\`\`\`

There is **no \`-fvisibility=hidden\`** and no \`-Werror\`, so mcc's symbols stay
exported normally when the archive is linked into the Kotlin/Java JNI \`.so\`.

---

## 4. How to consume \`libpobr_mcc.a\`

\`\`\`cmake
add_library(pobr_mcc STATIC IMPORTED)
set_target_properties(pobr_mcc PROPERTIES
    IMPORTED_LOCATION "E:/POBR/_native/psa_android/build/android/lib/libpobr_mcc.a")

target_include_directories(app PRIVATE
    "E:/POBR/_src/mcc/moonlight-common-c/src"          # <Limelight.h>, <PlatformCrypto.h>
    "E:/POBR/_src/mcc/moonlight-common-c/enet/include")# <enet/enet.h> (only if you call enet yourself)

target_compile_definitions(app PRIVATE HAS_SOCKLEN_T)
target_link_libraries(app pobr_mcc log)
\`\`\`

* **Include root is \`<mcc>/src\`** - consumers write \`#include <Limelight.h>\`,
  \`#include <PlatformCrypto.h>\`. This matches upstream mcc's own
  \`target_include_directories(... PUBLIC src)\`.
* Only \`src\` and \`enet/include\` need to be on the consumer's include path.
  \`nanors*\` headers are private to the library.
* The library itself has **no undefined symbols outside bionic**: the only
  external imports of the executables are \`calloc/free/memcpy/memset/printf/
  strcmp/strncmp/time/clock_gettime/gettimeofday/nanosleep/close/read/open\`,
  \`__errno\`, \`__memcpy_chk\`, \`__read_chk\`, \`__open_2\`, \`__stack_chk_fail\`,
  \`__cxa_atexit\`, \`__libc_init\`, \`__register_atfork\`, \`getauxval\`,
  \`__system_property_get\`. Link \`-llog\` only if your own code uses Android
  logging; mcc's \`Limelog\` is a *callback* (\`ListenerCallbacks.logMessage\`)
  and needs nothing.
* \`PltCreateCryptoContext\` / \`PltEncryptMessage\` etc. are part of the archive,
  so mcc's stream code is complete; no libcrypto/\`EVP\` symbols are referenced.

Minimal translation unit (already implemented as \`test/mcc_selftest.c\`):

\`\`\`c
#include <Limelight.h>
#include <PlatformCrypto.h>

void f(void) {
    STREAM_CONFIGURATION cfg;
    LiInitializeStreamConfiguration(&cfg);   /* memset(0) */
    cfg.width = 1920; cfg.height = 1080; cfg.fps = 60;
    (void)LiGetMillis();
    (void)LiGetStageName(0);                 /* "none" */
}
\`\`\`

---

## 5. What was excluded from mcc and why

| Excluded | Reason |
|---|---|
| \`src/PlatformCrypto.c\` | OpenSSL-based; replaced by \`src/pobr_platform_crypto_android.c\` |
| \`enet/win32.c\` | Windows platform layer; \`enet/unix.c\` is the POSIX one used on Android |
| \`nanors/rs16*.c\`, \`nanors/t/*\` | alternative 16-bit RS variants / tests, unused by mcc |

Everything else compiles unmodified from mcc HEAD \`b618ef2\`.

---

## 6. The local crypto implementation

\`src/pobr_aes.c\` - FIPS-197 AES-128/192/256 block cipher (encrypt + decrypt,
reverse key schedule with inner InvMixColumns).

\`src/pobr_crypto_core.c\` - no mcc headers, reusable on any platform:

* \`pobr_aes128_cbc_encrypt/decrypt(key, iv, in, inlen, out, outcap, &outlen)\`
* \`pobr_aes128_gcm_encrypt/decrypt(key, iv, ivlen, aad, aadlen, in, inlen, out, tag, taglen)\`
* \`pobr_pkcs7_pad/unpad\`
* \`pobr_constant_time_equal\`
* \`pobr_random_bytes\` - \`/dev/urandom\` on Android (POSIX branch), \`rand_s\` on
  Windows, xorshift64 only as an unreachable last resort

\`src/pobr_platform_crypto_android.c\` - the mcc \`PlatformCrypto.h\` contract:

* \`PltCreateCryptoContext(replayWindowCount)\` / \`PltDestroyCryptoContext\`
* \`PltEncryptMessage\` / \`PltDecryptMessage\` (\`ALGORITHM_AES_CBC\` = 1,
  \`ALGORITHM_AES_GCM\` = 2)
* \`PltGenerateRandomData\`
* replay-window helpers copied verbatim from upstream \`PlatformCrypto.c:267-359\`
  (only the \`LC_ASSERT\` lines dropped, declarations moved to block start)
* GCM: authenticates **before** decrypting; on tag mismatch the output buffer is
  zeroed and \`false\` is returned. Output length always equals input length.
* CBC: honours \`CIPHER_FLAG_RESET_IV\` / \`CIPHER_FLAG_PAD_TO_BLOCK_SIZE\` /
  \`CIPHER_FLAG_FINISH\`; when \`RESET_IV\` is absent the previous ciphertext block
  is chained in as the next IV (this is what mcc's legacy \`InputStream.c\`
  encrypt path relies on - without it, Gen7 input packets decrypt wrong).
* \`NO_REPLAY_CHECK\` is honoured; replay window index is bounds-checked against
  \`replayWindowCount\` exactly like upstream.

### Gotchas an integrator must know

1. **In-place PKCS#7 padding**: with \`CIPHER_FLAG_PAD_TO_BLOCK_SIZE\` the input
   buffer is padded *in place*, so it must have
   \`ROUND_TO_PKCS7_PADDED_LEN(len)\` bytes. mcc's \`InputStream.c\` already does
   this with a separate \`paddedData[]\`; a caller passing a tight buffer will
   corrupt 1..16 bytes past the end.
2. **CBC state is per-context**: one context cannot be used for both encryption
   and decryption, and the key cannot change mid-stream (same as upstream).
3. **Key size**: mcc only uses AES-128 (\`keyLength == 16\`); 15 or 32 byte keys
   are rejected. CBC requires \`ivLength == 16\`; GCM accepts any \`ivLength >= 1\`
   (12 for Gen7, 16 for the legacy path).
4. \`PltCreateCryptoContext(0)\` means "no replay window" - passing a non-zero
   \`replayWindowIndex\` then fails closed (returns "replayed"), matching mcc.
5. No \`-DNDEBUG\` is required: \`Platform.h\` forces \`NDEBUG\` on non-debug builds
   and \`LC_ASSERT\` compiles to \`assert()\` only under \`LC_DEBUG\`.

---

## 7. Verification performed

1. **Host (Windows x64, MSVC 14.44)** - same C files, native execution:
   * \`build_selftest_host.cmd\` -> \`checks run = 51, failures = 0\`,
     \`RESULT: PASS - Plt* crypto API matches mcc semantics (AES-128 CBC/GCM,
     replay window, chaining)\`
   * crypto KAT binary -> \`checks run = 106, failures = 0\` covering FIPS-197
     AES-128/192/256, NIST GCM cases 1-4 (12-byte and 8-byte IV, AAD), a
     16-byte-IV GCM case, SP 800-38A F.2.1 AES-128-CBC, PKCS#7 edge cases,
     tag tampering, ciphertext tampering and random round-trips.
2. **arm64-v8a** - cross compiled with NDK r27c clang, zero warnings from this
   directory's sources; \`llvm-readelf\` confirms \`ELF64 / AArch64 / PIE\`;
   \`llvm-nm\` shows \`LiInitializeStreamConfiguration\`, \`LiStartConnection\`,
   \`LiStopConnection\`, \`LiGetStageName\`, \`LiGetMillis\`,
   \`LiGetMicroseconds\`, \`LiSendMouseMoveEvent\`, \`PltEncryptMessage\`,
   \`PltDecryptMessage\`, \`PltCreateCryptoContext\`, \`PltDestroyCryptoContext\`,
   \`PltGenerateRandomData\`, \`enet_initialize\`, \`enet_host_create\`,
   \`reed_solomon_new\` defined in the archive; the executables link with only
   the bionic symbols listed in section 4.
3. **Not executed on a device**: no adb device/emulator was attached at build
   time (\`adb devices\` empty), so the arm64 binaries were verified by
   compile + link + ELF/symbol inspection only.

To run the self-tests on a real device:

\`\`\`bat
adb push E:\POBR\_native\psa_android\build\android\bin\pobr_mcc_selftest /data/local/tmp/
adb shell chmod 755 /data/local/tmp/pobr_mcc_selftest
adb shell /data/local/tmp/pobr_mcc_selftest
\`\`\`

Expected output ends with
\`RESULT: PASS - libpobr_mcc.a linked, mcc API callable, Plt crypto works\`
(exit code 0).

---

## 8. Files

\`\`\`
psa_android/
  CMakeLists.txt                     build definition (static lib + 2 tests)
  build_android.cmd                  one-shot clean configure + build
  build_selftest_host.cmd            host MSVC build/run of the crypto selftests
  src/pobr_aes.{h,c}                 AES-128/192/256 block cipher
  src/pobr_crypto_core.{h,c}         CBC, GCM/GHASH, PKCS#7, RNG, constant time
  src/pobr_platform_crypto_android.c mcc PlatformCrypto contract + replay window
  test/mcc_selftest.c                links libpobr_mcc.a, calls mcc + Plt API
  test/selftest_core.c               AES/GCM/CBC known-answer vectors
  test/selftest_platform.c           Plt* contract tests (replay window etc.)
  build/android/lib/libpobr_mcc.a    deliverable
  build/android/bin/*                self-test executables
\`\`\`
