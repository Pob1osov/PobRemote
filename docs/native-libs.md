# 依赖的原生库（不入库，需自行准备）

`PobRemote_M/android/app/src/main/jniLibs/` 不进版本库，克隆后需要补齐下面两个库才能构建 Android 端。

| 文件 | 来源 | 说明 |
| --- | --- | --- |
| `arm64-v8a/libpobr_stream.so` | 本仓库源码构建 | 用 `E:\POBR\_native\pobr_stream\build_android.ps1`（NDK 28.2.13676358 + CMake 3.22.1）产出，产物在 `_native/pobr_stream/build-android/arm64-v8a/`，复制到 `jniLibs/arm64-v8a/` |
| `x86_64/libpobr_stream.so` | 本仓库源码构建 | 同上，ABI 换成 `x86_64`（MuMu 模拟器用） |
| `arm64-v8a/libcrossdesk_android.so` | CrossDesk 发行包 | 从 `E:\POBR\_ref\crossdesk_release\crossdesk-android.apk` 解出，或取自上游 `kunkundi/crossdesk` 的发行 APK。提供 MiniRTC 局域网/IPv6 直连能力，`NativeSession.java` 通过静态 JNI 符号 `Java_cn_crossdesk_mobile_NativeSession_*` 调用，**类名与包名不能改** |

Windows 端的 `pobr_stream.dll` 由 `_native/pobr_stream/build_win.cmd` 构建，产物在 `_native/pobr_stream/build-win/`，构建时会被复制进 `PobRemote_C/build/windows/x64/runner/{Debug,Release}/`。
