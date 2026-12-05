# pobr_peer — PobR 对等服务（文件传输 / 终端 / UPnP）

PobR 双端之间除 Sunshine + Moonlight 串流之外的三项辅助能力：**文件传输**、**远程终端**、**UPnP 端口映射**。
被控端（Windows，PobRemote_C 进程内或子进程）启动一个本地 HTTP/WebSocket 服务，主控端（Android 或另一台 Windows）连接它。

- package 名：pobr_peer，版本 0.0.110
- **运行时零第三方依赖**：只用 dart:io / dart:convert / dart:typed_data，另含自写的 SHA-256（lib/src/digest.dart）
- dev 依赖：lints、test
- 默认端口 **47995**（TCP），端口被占用时依次 +1，最多尝试 40 个；实际端口由 start() 返回的 PeerServerInfo.port 暴露
- 访问鉴权：请求头 X-Pobr-Token（也接受 Authorization: Bearer 与 ?token=）
- 局域网发现：UDP **47996** 广播，前缀 POBR_PEER_V1 + 一行 JSON（enableBeacon: true 时才广播）

## 目录

- lib/pobr_peer.dart 统一导出
- lib/src/protocol.dart 端口、头名、访问码、路径与错误工具
- lib/src/errors.dart 错误码与异常
- lib/src/models.dart 数据模型（FileEntry / DirectoryListing / PeerIdentity / TransferProgress / UpnpPortMapping ...）
- lib/src/path_guard.dart 根目录越权校验（normalize、符号链接）
- lib/src/file_service.dart 被控端文件服务
- lib/src/file_client.dart 主控端文件客户端（进度 + 取消）
- lib/src/terminal_service.dart 被控端终端会话（子进程 + WS 帧）
- lib/src/terminal_client.dart 主控端终端客户端（含简易 ANSI 解析在 ansi.dart）
- lib/src/upnp.dart SSDP / IGD / SOAP / MiniXml
- lib/src/peer_server.dart HTTP + WS 服务、鉴权、端口搜索
- lib/src/peer_client.dart 主控端入口（组合 FileClient 与 TerminalClient）
- lib/src/beacon.dart UDP 广播与监听

## 快速开始

被控端（Windows）：

~~~dart
import 'package:pobr_peer/pobr_peer.dart';

final PeerServer server = PeerServer(
  root: PathGuard.userHomePath,   // 共享根目录，客户端只能看它下面
  shell: PeerShell.powerShell,
  enableBeacon: true,             // 局域网发现（可选）
);
final PeerServerInfo info = await server.start();
print('端口 ' + info.port.toString() + '，访问码 ' + info.token);
// UI 把 info.token 显示成 6 位访问码；stop() 释放端口与所有终端。
~~~

主控端：

~~~dart
final PeerClient client = PeerClient(
  host: '192.168.1.20',
  port: 47995,
  token: '123456',               // 被控端 UI 上显示的 6 位访问码
);
final PeerIdentity identity = await client.ping();
final DirectoryListing listing = await client.list('');
await client.upload(
  remoteDir: 'inbox',
  localPath: r'C:\tmp\big.bin',
  onProgress: (TransferProgress p) => print(p.fraction),
);
await client.openTerminal();
~~~

更完整的双端接线示例（含 UI 入口与启动/停止）见 E:\POBR\docs\peer-api.md。

## HTTP 协议

基地址：http://<host>:<port>。所有响应都带响应头 X-Pobr-Server: pobr-peer/0.0.110。

### 鉴权

- 被控端 start() 时生成 6 位访问码（首位 1-9），可用 accessCode 参数固定，或 regenerateAccessCode() 重新生成。
- 除 /api/ping、/api/info 与 OPTIONS 外，所有请求都必须带 token：
  - X-Pobr-Token: 123456
  - 或 Authorization: Bearer 123456
  - 或 ?token=123456（WebSocket 无法设置头时用）
- 失败统一返回 401：
  - 缺 token → code AUTH_REQUIRED
  - token 错 → code AUTH_INVALID
- 比较使用常量时间比较（constantTimeEquals），不是普通字符串相等。
- 可注入 PeerTokenValidator 接入更多凭证（例如复用 sunshine_state.json 中已配对客户端）；返回非 null 字符串即视为通过，服务端把该字符串作为 client 标记返回。

### 免鉴权接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | /api/ping | 存活探测，返回 {ok, app, version, name, os, port, authRequired, rootName, startedAt, shell, api} |
| GET | /api/info | 同 ping（信息接口） |
| POST | /api/auth | body {"code":"123456"} 或 {"token":"..."}；成功 {ok:true, token, client, app, version}；失败 401 |

/api/ping 返回示例：

~~~json
{"ok":true,"app":"pobr-peer","version":"0.0.110","name":"DESKTOP-1","os":"windows",
 "port":47995,"authRequired":true,"rootName":"Administrator","startedAt":"2026-11-28T23:40:00.000",
 "shell":"powershell","api":["/api/fs/home","/api/fs/list","/api/fs/download",
 "/api/fs/upload","/api/fs/thumb","/api/fs","/api/fs/mkdir","/api/fs/rename","/ws/terminal"]}
~~~

### 成功响应约定

成功响应均为 JSON 对象，带 ok: true，再平铺模型字段（不是嵌套 data）。例如 list：

~~~json
{"ok":true,"path":"docs","absolutePath":"C:\\Users\\Administrator\\docs","parent":"",
 "entries":[{"name":"a.txt","path":"docs/a.txt","isDirectory":false,"size":12,
 "modified":"2026-11-28T23:00:00.000","isSymlink":false}]}
~~~

路径一律是**相对共享根目录、以 / 分隔、不带前导斜杠**的字符串；根本身是空串 ""。绝对路径字段（absolutePath）仅作展示。

### 文件接口

| 方法 | 路径 | 参数 | 说明 |
| --- | --- | --- | --- |
| GET | /api/fs/home | — | 根信息 {root, rootName, separator, maxUploadBytes} |
| GET | /api/fs/list | path | 目录列表（目录优先，小写名排序） |
| GET | /api/fs/download | path | 二进制流，Content-Type 按扩展名，Content-Disposition: attachment; filename*=UTF-8''... |
| GET | /api/fs/thumb | path | 图片原字节（<= 8 MiB，扩展名必须是 png/jpg/jpeg/gif/webp/bmp）；本版不重采样 |
| POST | /api/fs/upload | path=目标目录, overwrite=1/0, filename=可选 | 支持两种请求体：multipart/form-data（取第一个带 filename 的部分）或裸流 + X-Filename 头（值需 Uri.encodeComponent）；成功 {ok, path, bytes, elapsedMs, overwritten} |
| DELETE | /api/fs | path, recursive=1/0 | 删除文件/空目录；非空目录需 recursive=1 |
| POST | /api/fs/mkdir | path=父目录, name=新目录名 | 成功 {ok:true, path:"docs"} |
| POST | /api/fs/rename | path=原路径, name=新名（可含相对路径） | 成功 {ok:true, path:"docs/b.txt"} |

上传时先写同目录临时文件 .pobr-upload-<hex>.part，成功后把旧目标改名为 .pobr-bak-<hex> 备份、临时文件转正、再删备份；任何一步失败都还原旧文件并清理临时文件。overwrite=0 且目标存在时返回 409 ALREADY_EXISTS。

### 错误响应

~~~json
{"error":{"code":"FORBIDDEN_PATH","message":"路径越权：../secret","status":403,"path":"../secret"}}
~~~

path 字段只在错误与路径相关时出现。常用状态码：

| HTTP | code | 含义 |
| --- | --- | --- |
| 400 | BAD_REQUEST / NOT_A_DIRECTORY | 参数缺失或类型不对 |
| 401 | AUTH_REQUIRED / AUTH_INVALID | 缺 token / token 错 |
| 403 | FORBIDDEN_PATH | normalize 后逃出共享根，或目标经由符号链接逃逸，或 Windows 拒绝访问（OS error 5） |
| 404 | NOT_FOUND / ROUTE_NOT_FOUND | 路径不存在 / 路由不存在 |
| 405 | METHOD_NOT_ALLOWED | 方法不对 |
| 409 | ALREADY_EXISTS / DIRECTORY_NOT_EMPTY / IS_A_DIRECTORY | 冲突 |
| 413 | PAYLOAD_TOO_LARGE | 超过 maxUploadBytes（默认 4 GiB）或 JSON body 超过 1 MiB |
| 415 | UNSUPPORTED | 例如对非图片请求缩略图 |
| 500 | INTERNAL | 服务端未预期错误 |
| 503 | UNAVAILABLE | 服务已停止或暂时不可用 |

### 路径安全

- 所有 path 先做字符串 normalize（折叠 . 与 ..，绝对路径不得越根），再做真实路径校验。
- 相对路径拼到根下；绝对路径必须已落在根内，否则 403。
- 读取时解析符号链接/junction，真实路径必须仍在真实根内；越界 403。
- 写入时要求父目录真实路径在根内，且目标本身不能是符号链接。
- 拒绝 NUL、Windows 备用数据流冒号（如 a.txt:secret）与空文件名。
- 文件名清洗（sanitizeFileName）：去掉 <>:"/\|?* 与控制字符，去掉结尾点与空格，拒绝 CON/PRN/AUX/NUL/COM1-9/LPT1-9。

## WebSocket 终端协议

地址：ws://<host>:<port>/ws/terminal?token=123456&shell=powershell&cols=120&rows=30

- shell 取值：powershell（默认）/ pwsh（PowerShell 7，若已安装）/ cmd
- token 也可以用 X-Pobr-Token 头（dart:io WebSocket.connect 支持 headers）
- 鉴权失败时 HTTP 层直接 401，握手不升级。
- 服务端为每个连接启动一个子进程：
  - Windows：powershell.exe -NoLogo -NoProfile / pwsh.exe -NoLogo -NoProfile / cmd.exe /Q
  - 其它平台：/bin/sh -i
- PowerShell/pwsh 启动后服务端先写入 chcp 65001（只改控制台代码页，**不改** [Console]::InputEncoding/OutputEncoding），然后发 ready。
- 最多 8 个并发会话（TerminalService.maxSessions）。

所有帧都是 UTF-8 JSON 文本帧，type 字段区分：

客户端 → 服务端：

| type | 字段 | 说明 |
| --- | --- | --- |
| input | data | 键盘输入原样写入子进程 stdin（不自动补换行；客户端可发 \r\n） |
| resize | cols, rows | 本版服务端只记录尺寸并回 ok，不真正改伪终端大小；协议字段保留 |
| ping | ts（可选） | 心跳，服务端回 pong |
| close | — | 请求关闭；服务端先关 stdin，再等待/强杀子进程 |

服务端 → 客户端：

| type | 字段 | 说明 |
| --- | --- | --- |
| ready | shell, pid, cols, rows, cwd | 会话就绪，pid 是子进程 PID |
| output | stream: "stdout"\|"stderr", data | 输出片段，UTF-8 解码（allowMalformed），ANSI 转义原样转发，不做渲染 |
| error | code, message | 例如 TERMINAL_TIMEOUT（75 s 无心跳/输入） |
| exit | code | 子进程退出码，随后服务端关连接 |
| pong | ts | 心跳回应 |

心跳与超时：客户端默认每 20 s 发 ping；服务端 75 s 没有任何输入/心跳就判定超时，发 error(TERMINAL_TIMEOUT) 并关闭。断线时客户端 PeerTerminalSession.closeReason 给出“终端连接已断开，请重新打开终端。”提示。

关闭清理：服务端 close 时先 stdin.close()，最多等 3 s，仍未退出则 kill(SIGKILL) 并 taskkill /T /F 兜底杀进程树；随后发 exit 帧、关 socket。stop() 会强制关闭所有会话。

### Windows 编码说明（诚实限制）

- PowerShell 5.1 在管道模式下回显与 cmdlet 输出按 UTF-8 处理正确（已实测：中文 echo、Get-ChildItem 均可解码）。
- **原生程序**（cmd /c echo 中文、部分旧工具）仍按 OEM/GBK 输出字节，服务端按 UTF-8 解码会乱码；这是 Windows 控制台编码的固有限制，不是传输层 bug。需要严格 UTF-8 时选 pwsh（PowerShell 7）。
- 客户端渲染：lib/src/ansi.dart 提供 AnsiParser（SGR 颜色/粗体/下划线/反显、256 色、truecolor，跨分片保留状态），只做等宽文本 + 颜色，不是完整终端模拟器。

## UPnP IGD（端口映射）

这一部分只在客户端侧使用（被控端也可以调用），不经过 HTTP 服务，直接与路由器说话：

1. SSDP M-SEARCH：239.255.255.250:1900，ST=urn:schemas-upnp-org:device:InternetGatewayDevice:1，MX=2，最多发两次；没响应再试 ST=upnp:rootdevice。用 RawDatagramSocket，SocketException 时返回空列表（不抛）。
2. 取响应 LOCATION → HttpClient GET 设备描述 XML → MiniXml 解析。
3. 找 deviceType 含 InternetGatewayDevice 的 device，再找 WANIPConnection:2 / WANIPConnection:1 / WANPPPConnection:1 的 service，取 controlURL。
4. SOAP POST：SOAPAction 为双引号包住的 "serviceType#Action"，Content-Type text/xml; charset="utf-8"；支持 GetExternalIPAddress / AddPortMapping / DeletePortMapping / GetGenericPortMappingEntry。

错误语义：

| code | 触发 |
| --- | --- |
| UPNP_NO_GATEWAY | SSDP 无响应或设备描述里没有 WAN 服务（discover 返回 null，requireGateway 抛此码） |
| UPNP_NO_SERVICE | 设备描述里没有 WANIPConnection/WANPPPConnection 或缺少 controlURL |
| UPNP_NO_PERMISSION | UPnP 错误码 606 / 602（路由器禁止该操作） |
| UPNP_CONFLICT | 718 / 733 / 725 / 724（端口冲突或映射被占用） |
| UPNP_MAPPING_NOT_FOUND | 713 / 714（映射不存在；listMappings 用它停止枚举） |
| UPNP_HTTP | 设备描述或 SOAP 的 HTTP 层失败 |
| UPNP_PARSE | XML 无法解析 |
| UPNP_SOAP | 其它 SOAP Fault（带 upnpErrorCode） |

本版**不做**：NAT-PMP/PCP、IPv6、持久化映射清单、自动重试。映射默认租期 0（永久），需要时传 leaseDuration。

## 局域网广播（可选）

enableBeacon: true 时，服务每 3 s 向 255.255.255.255:47996 广播一行 UTF-8 文本：

~~~
POBR_PEER_V1 {"name":"DESKTOP-1","port":47995,"version":"0.0.110","rootName":"Administrator","tokenRequired":true}
~~~

主控端可用 PeerBeaconListener(port: 47996).beacons 收到后自动填 host/port；发现只提供端口，仍需输入访问码。

## 限制与未做

- 缩略图只是取原图字节（限制 8 MiB 且必须是图片扩展名），没有缩放/转码。
- resize 帧被接受但不改变真实控制台尺寸（协议字段已留）。
- 文件上传不支持断点续传；下载不支持 Range。
- 终端不提供多窗口共享，一个 WS 连接一个子进程。
- 只支持 TCP HTTP；没有 TLS（局域网内使用，依赖访问码；跨公网请自行套隧道）。
- UPnP 只支持 IGD:1 的 WANIPConnection/WANPPPConnection，未适配 IGD:2 的纯 SOAP 差异。

## 本机验证记录（2026-11-28）

包目录下运行：

~~~powershell
$env:PUB_CACHE='E:\POBR\.pub-cache'
cd E:\POBR\packages\pobr_peer
E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe analyze
E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe test
~~~

- dart analyze：0 error / 0 warning（余下为 style info）。
- dart test：10 个文件、91 个测试全过（digest 6、protocol 14、path_guard 12、ansi 8、file_service 11、peer_server 14、terminal 7、upnp 14、beacon 5）。
- 真实运行记录：E:\POBR\_e2e\peer\e2e-report.md；脚本 E:\POBR\_e2e\peer\run_peer_e2e.dart。
