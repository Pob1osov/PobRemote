# pobr_stream Windows 原生串流：真实 Sunshine 会话构建说明

状态：**通过**。本机构建出的 `pobr_stream.dll` 可以对真实 Sunshine 建立会话、持续接收 HEVC 视频并解码出真实画面，会话稳定不掉线。

## 1. 结论先说

| 项目 | 值 |
| --- | --- |
| 最终 DLL | `E:\POBR\_native\pobr_stream\build-win\pobr_stream.dll` |
| DLL 大小 / SHA256 | 189440 B / `4771E9AED3D46A335A888470AB486B9B8A563B7EB3A1DA1F0D912C9DF980A63D` |
| 探针程序 | `E:\POBR\_native\pobr_stream\build-win\pobr_probe.exe` |
| mcc pin | `b618ef257573b49d779ed8bf47ff1f46deca7154`（master，2026-11-27） |
| enet pin | `98dbb897ac4a7208038e0782cddedf89dcf0723a` |
| nanors pin | `a9b1636f9c98dbfdd0daeaf6982ccd24d1c30f29` |
| mcc 源码目录（本构建用） | `E:\POBR\_src\mcc-pins\b618ef2`（git worktree，不动主树） |
| 加密后端 | `E:\POBR\_native\pobr_stream\src\pobr_platform_crypto_win.c`（Windows CNG，无 OpenSSL） |
| 编码协商 | HEVC（`fmt=0x100`），1280x720@60，实际约 57 fps |
| 实测 | 第 1 次 701 帧 / 12.2 s / 0 drop；第 2 次 401 帧 / 7.1 s / 0 drop |

**没有**改用 Moonlight 的 pin（f900dd4 / c245fe59），**没有**引入 OpenSSL/libcrypto，也不需要——根因不在 mcc 版本，也不在加密层。

## 2. 根因：断线的不是 mcc，是探针自己

之前每次连接：服务端 `CLIENT CONNECTED` 后 **251 ms** 出现 `CLIENT DISCONNECTED ... reason=control_disconnect`，服务端已经把控制包全部正确解密（IDX_REQUEST_IDR_FRAME / IDX_START_B / IDX_PERIODIC_PING）。

真正原因在 `E:\POBR\_native\pobr_stream\test\pobr_probe.c` 的取帧循环：

```c
int idle = 0;
while (!g_done && g_frames < g_maxFrames) {
    int got = pobr_stream_next_frame(handle, &frame);
    if (got == 1) { ...; idle = 0; }
    else { idle++; if (idle > 30) { printf("no frames for 30s, giving up\n"); break; } }
}
```

`pobr_stream_next_frame` 在没有帧时**立即**返回 0，循环里没有任何 `Sleep`，所以 `idle > 30` 在**微秒级**就满足。也就是说 `LiStartConnection` 一返回，探针几乎立刻跳出循环、调用 `pobr_stream_stop` → `LiStopConnection()`，ENet 控制连接被拆掉。服务端看到的 251 ms 就是 `PLAY` → `CLIENT CONNECTED` 到 `LiStartConnection` 完成之间的时间。

旁证：旧的 `E:\POBR\_e2e\live.log` 和 `E:\POBR\_e2e\probe.log` 的写入时间落在**同一秒**，说明探针根本没有跑够 30 秒；日志里的 "no frames for 30s, giving up" 是误报。

### 修复内容（只改 `test/pobr_probe.c`，DLL 逻辑未变）

- 空轮询加 `Sleep(2)`，不再忙等；
- 用 `GetTickCount64()` 做**墙钟**空闲超时（默认 20 s，第 5 个参数可改）；
- 新增第 4 个参数 `writeframes`：只把前 N 帧写 PPM，其余只解码，避免几 GB 落盘；
- 每秒打印一行进度 `[t=Ns] frames=... decoded=... dropped=... connected=1`；
- 结束时打印 `elapsed=` 与 `frames_written=`。

新用法：

```
pobr_probe.exe <session.txt> [outdir] [maxframes] [writeframes] [idletimeoutsec]
```

## 3. 复现步骤

前置：Sunshine 测试实例在跑（PIN_STDIN 模式，PIN 5338，`E:\POBR\_native\sunshine_test`），端口 47984/47989/47990/48010 可连。

1）配对 + 启动 app（写 `E:\POBR\_e2e\session.txt`，含 rikey/rikeyiv）：

```
set PUB_CACHE=E:\POBR\.pub-cache
cd /d E:\POBR\packages\pobr_core
E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe run tool/live_e2e.dart 127.0.0.1 5338 881448767 1280 720 60
```

appId 必须是 **881448767**（Desktop），其它 id 会报 App not found。

2）起会话并解码（700 帧约 12 秒，只落盘 3 帧）：

```
E:\POBR\_native\pobr_stream\build-win\pobr_probe.exe E:\POBR\_e2e\session.txt E:\POBR\_e2e\frames 700 3 20
```

一键脚本：`E:\POBR\_e2e\run_chain3.cmd`（live_e2e + probe，日志 `live3.log` / `probe3.log` / `chain3.status`）。

3）看帧：

```
E:\POBR\_native\ffmpeg\bin\ffmpeg.exe -y -i E:\POBR\_e2e\frames\frame_002.ppm E:\POBR\_e2e\frames\frame_002.png
```

## 4. 本次实测输出（证据）

探针（`E:\POBR\_e2e\probe2.log`）：

```
[log 1] Received first video packet after 500 ms
wrote E:\POBR\_e2e\frames/frame_000.ppm (1280x720)
wrote E:\POBR\_e2e\frames/frame_001.ppm (1280x720)
wrote E:\POBR\_e2e\frames/frame_002.ppm (1280x720)
[t=1s] frames=27 decoded=28 dropped=0 connected=1
...
[t=12s] frames=686 decoded=688 dropped=0 connected=1
stats: decoded=701 dropped=0 queued=0 avg=2.24ms fmt=256 1280x720 connected=1 elapsed=12.20s frames_written=3
```

`fmt=256` = `0x100` = HEVC。第二次运行（`probe3.log`）：`stats: decoded=401 dropped=0 ... elapsed=7.09s`。

服务端 `E:\POBR\_native\sunshine_test\config\sunshine.log`：

```
[2026-11-28 21:10:59.523]: Info: CLIENT CONNECTED
[2026-11-28 21:10:59.544]: Debug: Start capturing Video
[2026-11-28 21:11:00.023]: Info: Creating encoder [hevc_nvenc], ... Color range: MPEG
[2026-11-28 21:11:00.027]: Debug: Sent resolution change: 1280x720
... 持续 "Sent Frame seq [...]" 到 seq 705 ...
[2026-11-28 21:11:11.841]: Info: CLIENT DISCONNECTED
[2026-11-28 21:11:11.841]: Info: Stopping streaming session 2 [..., reason=control_disconnect]
```

即：**连接存活 12.3 秒，一直到客户端主动停止才断开**；服务端在此期间持续编码并发送了 705 个视频帧。第二次会话 21:11:45.876 → 21:11:53.065（7.2 s），同样是客户端主动停。

## 5. 构建命令（可重复）

构建脚本：`E:\POBR\_native\pobr_stream\build_win.cmd`，核心是：

```
call E:\POBR\VS2022\VC\Auxiliary\Build\vcvars64.bat
E:\POBR\VS2022\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe ^
  -S E:\POBR\_native\pobr_stream ^
  -B E:\POBR\_native\pobr_stream\build-win ^
  -G Ninja ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DCMAKE_MAKE_PROGRAM=E:/POBR/VS2022/Common7/IDE/CommonExtensions/Microsoft/CMake/Ninja/ninja.exe ^
  -DPOBR_MCC_DIR=E:/POBR/_src/mcc-pins/b618ef2 ^
  -DPOBR_FFMPEG_ROOT=E:/POBR/_native/ffmpeg
cmake --build E:\POBR\_native\pobr_stream\build-win -j 8
```

全量构建约 60–90 秒（45 个目标），产物：`pobr_stream.dll`、`pobr_probe.exe`、`pobr_decode_check.exe`，之后 CMake 会自动把 `E:\POBR\_native\ffmpeg\bin\*.dll` 拷到输出目录旁边。

### mcc 源码目录怎么来的（独立目录、不碰主树）

主树 `E:\POBR\_src\mcc\moonlight-common-c` 目前被切到 `f900dd4`（并带 enet 打点改动），**本构建不使用它**。新构建用独立 worktree：

```
git -C E:\POBR\_src\mcc\moonlight-common-c worktree add E:\POBR\_src\mcc-pins\b618ef2 b618ef257573b49d779ed8bf47ff1f46deca7154
git clone --no-hardlinks E:\POBR\_src\mcc\moonlight-common-c\enet   E:\POBR\_src\mcc-pins\b618ef2\enet
git -C E:\POBR\_src\mcc-pins\b618ef2\enet checkout -f 98dbb897ac4a7208038e0782cddedf89dcf0723a
git clone --no-hardlinks E:\POBR\_src\mcc\moonlight-common-c\nanors E:\POBR\_src\mcc-pins\b618ef2\nanors
git -C E:\POBR\_src\mcc-pins\b618ef2\nanors checkout -f a9b1636f9c98dbfdd0daeaf6982ccd24d1c30f29
```

（github 不可达，所以子模块从本地仓库克隆，再用本地已有的对象 checkout 到 pin；不需要联网。）

## 6. 关键工程细节（后来者必读）

- **加密**：mcc 的 `src/PlatformCrypto.c` 被 CMake 排除，改用 `src/pobr_platform_crypto_win.c`（BCrypt：AES-GCM/CBC、replay window），链接 `bcrypt.lib`。全程不需要 OpenSSL。
- **视频数据格式**：mcc 的 `decodeUnit->bufferList` 每个节点**已经带 Annex-B 起始码**（`VideoDepacketizer.c:196 getAnnexBStartSequence`，`VideoDepacketizer.c:699` 用 `getBufferFlags` 判 SPS/PPS），所以把各个 entry 直接 `memcpy` 拼成一个连续缓冲再喂 FFmpeg 是正确做法，**不要再补 00 00 00 01**。
- **低延迟**：`pobr_decode.c` 用 `AV_CODEC_FLAG_LOW_DELAY`，实测解码 `avg=1.95~2.24 ms/帧`。
- **回调**：`LiStartConnection` 的第 5 个参数传 `NULL` 音频回调、`cfg.audioEnabled=0` 时，mcc 仍会协商音频并收到音频包（日志 `Received first audio packet after 300 ms`），只是不解码，属正常。
- **包长**：`streamConfig.packetSize = 1024`，回调 `capabilities = 0`。
- **服务端日志刷屏**：`sunshine.log` verbose 模式下每帧/每包都写，含大量 EDID 行；读取时务必按行号 offset 分段 + 过滤 `EDID|socket recoverable`。
- **结束时的两条日志不是错误**：`ENet wait interrupted` 与 `Control stream connection failed: 10004`（10004 = WSAEINTR）是 `LiStopConnection` 主动打断 ENet 等待产生的，正常。
- **DLL 依赖**：`pobr_stream.dll` 需要 FFmpeg 的 `avcodec-63.dll / avutil-61.dll / swscale-10.dll`（以及同目录其它 av*/sw* DLL）在搜索路径里；CMake 已把它们拷到 exe/dll 同目录。上层 Dart 加载时要保证这些 DLL 与 `pobr_stream.dll` 同目录或已在 PATH。
- **不要覆盖旧的 `build\`**：`E:\POBR\_native\pobr_stream\build\pobr_probe.exe` 仍是**旧的有 bug 的探针**（空转循环），只是 DLL 与 build-win 行为等价；跑真实会话请用 `build-win\pobr_probe.exe`。

## 7. 如果将来真要换 mcc pin

根因已排除 mcc 版本，但流程可以复用：

```
git -C E:\POBR\_src\mcc\moonlight-common-c worktree add E:\POBR\_src\mcc-pins\<sha8> <sha>
# 上面三行 clone/checkout 换成该 pin 的 enet/nanors 提交
cmake -S E:\POBR\_native\pobr_stream -B E:\POBR\_native\pobr_stream\build-<sha8> -G Ninja ^
  -DCMAKE_BUILD_TYPE=Release -DPOBR_MCC_DIR=E:/POBR/_src/mcc-pins/<sha8> -DPOBR_FFMPEG_ROOT=E:/POBR/_native/ffmpeg
```

注意：旧版 `PlatformCrypto.h`（f900dd4 / c245fe59 之前的 API 是 PSA/mbedTLS 风格）与现在的 CNG shim 不兼容，报 `CIPHER_FLAG_NO_REPLAY_CHECK undeclared` / `replayWindowCount is not a member of _PLT_CRYPTO_CONTEXT`；换 pin 时必须同时适配 shim，否则就退回 OpenSSL。
