# pobr_peer 对接文档（v2，对应实现 0.0.110）

> 包位置：E:\POBR\packages\pobr_peer
> package name：pobr_peer，version：0.0.110
> 运行时零第三方依赖：dart:io / dart:convert / dart:typed_data（SHA-256 自写在 lib/src/digest.dart）
> 统一入口：import 'package:pobr_peer/pobr_peer.dart';
> 协议细节（HTTP 路由、JSON、错误码、WS 帧）见 E:\POBR\packages\pobr_peer\README.md，本文只讲**双端代码怎么调**。

本文档面向两个接线方：

- **被控端**：Windows 的 PobRemote_C（PeerServer 进程内启动，或放在子进程/isolate 里）
- **主控端**：Android 的 PobRemote_M，或另一台 Windows 的 PobRemote_C

UI 层只调用这里的类，不直接拼 HTTP/WebSocket/SOAP。UI 的极简接线类放在 E:\POBR\packages\pobr_ui\lib\src\peer\，由 UI 子代理负责，本文给出它需要的信息。

---

## 0. 路径约定（最容易踩的坑）

- 所有 API 的 path 参数都是**相对共享根目录、以 / 分隔、不带前导斜杠**的字符串；**根目录是空串 ""**。
- 绝对路径（如 C:\Users\me\a.txt）只在**已经落在根目录内**时才接受，否则 403 FORBIDDEN_PATH。
- 以 / 开头的字符串会被当成绝对路径处理；在 Windows 上 /a 归一化成 \a（当前盘根），通常不在共享根内 → 403。所以**不要传前导斜杠**。
- 服务端返回的 FileEntry.path 可以直接回传给 list/download/delete/rename。
- 例：根 C:\Users\me 下，list("")、download("Pictures/a.jpg")、upload(remoteDir: "Uploads")、mkdir(parent: "Uploads", name: "2026-11")。

---

## 1. 被控端：PeerServer

### 1.1 构造参数（全部实际字段）

~~~dart
PeerServer({
  required String root,                 // 共享根目录，必须绝对路径；建议 PathGuard.userHomePath 或用户选定目录
  int port = PeerProtocol.defaultPort,  // 47995；占用时自动 +1，最多 40 个
  String? accessCode,                   // 不传则随机生成 6 位（首位 1-9）
  PeerShell shell = PeerShell.powerShell, // 默认终端：powerShell / pwsh / cmd
  String bindAddress = '0.0.0.0',       // 局域网可连；只想本机测试传 '127.0.0.1'
  int maxUploadBytes = PeerProtocol.defaultMaxUploadBytes, // 4 GiB
  bool enableBeacon = false,            // UDP 47996 广播（局域网发现）
  PeerTokenValidator? tokenValidator,   // 见 1.4
  Duration heartbeatInterval = PeerProtocol.defaultHeartbeatInterval, // 20s，喂给终端会话
  Duration terminalIdleTimeout = PeerProtocol.defaultTerminalIdleTimeout, // 75s
});
~~~

注意：**heartbeatInterval / terminalIdleTimeout / root 之外的构造参数在 start() 时被固化**，运行中不可改（root 例外，用 updateRoot）。

### 1.2 生命周期

~~~dart
import 'package:pobr_peer/pobr_peer.dart';

final PeerServer server = PeerServer(
  root: PathGuard.userHomePath,   // %USERPROFILE%
  shell: PeerShell.powerShell,
  enableBeacon: true,
);

try {
  final PeerServerInfo info = await server.start();
  // info.host = '0.0.0.0'，info.port = 实际端口（可能不是 47995）
  // info.token = 6 位访问码；info.root；info.startedAt；info.shell
  // info.portSearchAttempts = 端口搜索次数（0 表示首选端口可用）
  // info.baseUri = http://127.0.0.1:<port>/（0.0.0.0 自动换成回环）
  print('端口 ' + info.port.toString() + ' 访问码 ' + info.token);
} on PeerConnectionException catch (e) {
  // 端口 47995..48034 全部被占用，或根目录不可用（PathGuard.validate 失败）
  print(e.message);
}

// 用户点「换一个访问码」
final String fresh = await server.regenerateAccessCode();  // 同时通过 onAccessCodeChanged 广播
// UI 订阅：
final StreamSubscription<String> sub = server.onAccessCodeChanged.listen((String code) {
  setState(() => _code = code);
});

// 用户改共享目录（会重建 PathGuard，正在传输的请求不受影响）
await server.updateRoot(r'D:\Shared');

// 停止：关 HttpServer、断开/强杀所有终端子进程、停广播
await server.stop();
~~~

### 1.3 状态字段

~~~dart
server.isRunning;         // bool
server.info;              // PeerServerInfo?（停止后 null）
server.accessCode;        // String?（未启动时 null）
server.root;              // String，当前共享根
server.connectedClients;  // int，活跃 HTTP 请求 + 终端会话（近似值）
server.activeTerminals;   // int
server.files;             // FileService?（内部用，UI 不需要）
~~~

### 1.4 复用已配对客户端（Sunshine）

~~~dart
typedef PeerTokenValidator = Future<String?> Function(String token);
~~~

- 传入的 token 已经过 extractToken（X-Pobr-Token / Bearer / ?token=）。
- 返回**非 null 字符串**表示通过，该字符串会作为 client 标记出现在 POST /api/auth 响应里；
- 返回 null 时继续比对 6 位访问码；两者都不匹配 → 401。
- 本版**没有**自动读取 sunshine_state.json：接线方若要做，在这里查表即可（例如把已配对客户端的 public key 指纹当 token）。

~~~dart
Future<String?> validate(String token) async {
  final Map<String, String> paired = await _loadSunshinePairedClients();
  return paired.containsKey(token) ? 'sunshine:' + token : null;
}

final PeerServer server = PeerServer(root: root, tokenValidator: validate);
~~~

---

## 2. 主控端：PeerClient

### 2.1 连接

~~~dart
final PeerClient client = PeerClient(
  host: '192.168.1.20',
  port: 47995,          // 实际端口；可用 PeerBeaconListener 自动发现
  token: '123456',      // 6 位访问码（也接受 '123 456' 之类，服务端会 normalize）
  connectTimeout: const Duration(seconds: 8),  // 默认 8s
);

final PeerIdentity identity = await client.ping();
// 实现细节：ping() 实际调用 GET /api/fs/home 验证访问码，再本地组装 PeerIdentity
// identity.app='pobr-peer'，version='0.0.110'，name=host，os='unknown'，
// authRequired=true，rootName=共享根目录名，shell=null
~~~

异常：

| 异常 | 场景 |
| --- | --- |
| PeerConnectionException | 连不上/超时/端口不通 |
| PeerAuthException | 401，访问码错误或缺失（message 直接可展示） |
| PeerHttpException | 其它 4xx/5xx，带 code/status/message/path |

~~~dart
client.identity;   // PeerIdentity?（ping 成功后才有）
client.baseUri;    // Uri
client.files;      // FileClient
client.terminal;   // TerminalClient
client.isClosed;   // bool
client.close();    // 关闭底层 HttpClient（不关已打开的 WS 终端）
~~~

### 2.2 文件方法（PeerClient 与 FileClient 签名一致）

~~~dart
Future<FsInfo> fsHome();
Future<DirectoryListing> list([String path = '']);
Future<TransferResult> download({
  required String remotePath,
  required String localPath,
  void Function(TransferProgress)? onProgress,
  CancelToken? cancelToken,
  bool overwrite = false,        // 默认 false：本地已存在会抛 PeerConflictException
});
Future<Uint8List> readFile(String remotePath, {int? maxBytes, CancelToken? cancelToken});
Future<TransferResult> upload({
  required String remoteDir,
  required String localPath,
  String? remoteName,            // 不给就用本地文件名
  void Function(TransferProgress)? onProgress,
  CancelToken? cancelToken,
  bool overwrite = true,         // 上传默认覆盖
});
Future<String> mkdir({required String parent, required String name});
Future<String> rename(String path, String newName);   // newName 可含相对路径
Future<void> delete(String path, {bool recursive = false});
Future<Uint8List> thumb(String path);                 // 原图字节，<=8MiB，不做缩放
~~~

典型用法：

~~~dart
final DirectoryListing listing = await client.list('');       // 根
for (final FileEntry e in listing.entries) {
  print((e.isDirectory ? '[D] ' : '[F] ') + e.name + ' ' + e.size.toString());
}
// listing.parent 是上一级（根为 null）；listing.absolutePath 仅展示用

final FsInfo fs = await client.fsHome();
print(fs.root + ' ' + fs.rootName + ' ' + fs.maxUploadBytes.toString());

final CancelToken cancel = CancelToken();
final TransferResult r = await client.download(
  remotePath: 'Movies/demo.mp4',
  localPath: r'C:\Users\me\Downloads\demo.mp4',
  overwrite: true,
  cancelToken: cancel,
  onProgress: (TransferProgress p) {
    // p.path / p.transferred / p.total(可空) / p.fraction(0..1, total 为空时 0)
    // p.direction = TransferDirection.download
    _progress = p.fraction;
  },
);
// 取消：cancel.cancel() -> 抛 TransferCancelledException，并删除 .part 与半成品
// r.bytes / r.elapsed / r.localPath / r.overwritten

final TransferResult up = await client.upload(
  remoteDir: 'Uploads',
  localPath: r'C:\Users\me\Pictures\a.jpg',
  remoteName: 'a-2026.jpg',     // 可省
  onProgress: (TransferProgress p) => _progress = p.fraction,
);

final String dir = await client.mkdir(parent: 'Uploads', name: '2026-11'); // 返回 'Uploads/2026-11'
final String moved = await client.rename('Uploads/2026-11', '2026-12');    // 返回 'Uploads/2026-12'
await client.delete('Uploads/2026-12');                                    // 非空需 recursive: true

final Uint8List png = await client.thumb('Pictures/a.png');
~~~

进度节流建议：直接渲染 onProgress 即可，但 UI 一帧内多次 setState 会掉帧；可用包内 ProgressThrottle：

~~~dart
final ProgressThrottle throttle = ProgressThrottle(interval: const Duration(milliseconds: 120));
onProgress: (TransferProgress p) {
  if (throttle.shouldReport((p.fraction * 1000).round())) {
    setState(() => _percent = ProgressThrottle.percent(p.transferred, p.total));
  }
}
~~~

### 2.3 终端

~~~dart
final PeerTerminalSession term = await client.openTerminal(
  shell: PeerShell.powerShell,   // 省略则用服务端默认 shell
  cols: 120,
  rows: 30,
);

// 输出（UTF-8 解码后，ANSI 转义原样保留）：
term.output.listen((String chunk) => _appendToConsole(chunk));
// 分流的版本（三个都是 broadcast）：
term.stdout.listen(...); term.stderr.listen(...);
term.errors.listen((Object e) => _showError(e));   // 服务端 error 帧/协议异常

term.closed.then((int? code) => print('退出码 ' + code.toString()));
term.closeReason;    // 断线时 = '终端连接已断开，请重新打开终端。'

term.write('echo pobr-ok\r\n');   // 原样写 stdin，不补换行
term.writeLine('echo pobr-ok');   // 自动补 \r\n（推荐）
term.resize(160, 40);             // 发 resize 帧；本版服务端接受但忽略（协议字段保留）
term.ping();                      // 手动心跳（客户端已每 20s 自动 ping）
await term.close();               // 主动关闭：服务端结束子进程，closed 完成

term.info;     // PeerTerminalInfo?（ready 帧后可用：shell/pid/cwd/cols/rows）
term.isClosed; // bool
~~~

渲染（简易 ANSI，等宽文本，不是完整终端模拟器）：

~~~dart
final AnsiParser parser = AnsiParser();
term.output.listen((String chunk) {
  for (final AnsiSpan span in parser.feed(chunk)) {
    // span.text + span.style.foreground/background(ARGB int?)/bold/italic/underline/inverse
    _spans.add(span);
  }
  setState(() {});
});
// 另有 AnsiParser.strip(text) 去掉全部转义；ansiBasicColors / AnsiParser.palette 提供 16 色
~~~

断线处理：isClosed 变 true 且 closeReason != null 时，UI 显示提示 + 「重连」按钮；重连就是再 openTerminal 一次（新会话，旧 shell 状态不保留）。

### 2.4 局域网发现（可选）

~~~dart
final PeerBeaconListener listener = PeerBeaconListener();  // UDP 47996
await listener.start();
listener.beacons.listen((PeerBeacon b) {
  // b.name(主机名) / b.port / b.version / b.rootName / b.tokenRequired
  _found[b.name] = b.port;
});
await listener.stop();
~~~

广播只在被控端 enableBeacon: true 时发出；发现只给端口，访问码仍需用户输入。

---

## 3. UPnP 端口映射（被控端或主控端都可调用，直连路由器）

~~~dart
final UpnpClient upnp = UpnpClient(
  searchTimeout: const Duration(seconds: 2),   // SSDP 等待
  requestTimeout: const Duration(seconds: 5),  // HTTP/SOAP 超时
);

final UpnpGatewayInfo? gateway = await upnp.discover(
  timeout: const Duration(seconds: 3),
);
if (gateway == null) {
  // 真实结果：本机测试环境（Windows，未开 UPnP/无 IGD）返回 null，不抛异常
  _show('当前网络没有找到支持 UPnP 的路由器');
  return;
}
// gateway.descriptionUrl / controlUrl / serviceType / friendlyName / modelName
//         / manufacturer / localAddress / externalIp(可空，discover 时不一定填)

final String externalIp = await upnp.getExternalIp();   // 使用已发现的 gateway

// 建立映射：内网 47995 -> 外部 47995/TCP，租期 0 = 永久
final UpnpPortMapping mapping = await upnp.addPortMapping(
  internalPort: 47995,
  externalPort: 47995,        // 省略则同 internalPort
  protocol: 'TCP',            // 只支持 TCP/UDP 字符串，内部转大写
  description: 'PobR peer',
  leaseDuration: 0,           // 秒；0 永久
  internalClient: null,       // 省略则自动取本机与网关同网段 IPv4
);

// 列出（从 start 起逐条 GetGenericPortMappingEntry，最多 limit 条）
final List<UpnpPortMapping> all = await upnp.listMappings(
  start: 0, limit: 32, protocol: 'TCP',   // protocol 可空 = 不过滤
);

// 删除
await upnp.deletePortMapping(externalPort: 47995, protocol: 'TCP');

upnp.close();
~~~

错误（UpnpException，字段 code / message / upnpErrorCode / soapAction）：

| code | 触发与 UI 建议 |
| --- | --- |
| UPNP_NO_GATEWAY | 没找到 IGD（discover 返回 null 时不抛；requireGateway() 或 getExternalIp 在无网关时抛）。提示：路由器未开启 UPnP，改用手动端口转发 |
| UPNP_NO_SERVICE | 有 IGD 但没有 WANIPConnection/WANPPPConnection、或缺 controlURL |
| UPNP_NO_PERMISSION | UPnP 606/602：路由器禁止该操作；也用于无法确定本机局域网 IP 时 |
| UPNP_CONFLICT | UPnP 718/733/725/724：外部端口被占用/冲突，换外部端口或先删旧映射 |
| UPNP_MAPPING_NOT_FOUND | UPnP 713/714：映射不存在（listMappings 内部用它作为枚举结束信号） |
| UPNP_HTTP / UPNP_PARSE / UPNP_SOAP | 设备描述拉取失败 / XML 解析失败 / 其它 SOAP Fault |

注意：

- SSDP 用 RawDatagramSocket 绑 0.0.0.0:0 发 M-SEARCH（可选再试 upnp:rootdevice）；无响应时返回空列表，**不抛**。
- 映射会真实修改路由器配置；UI 上应先确认再执行，并把「删除映射」入口留给用户。
- 本版不做 NAT-PMP/PCP、IPv6、自动重试、持久化映射清单。

---

## 4. 错误码总表（客户端异常与 HTTP 状态）

服务端错误响应：{"error":{"code":"...","message":"...","status":404,"path":"可选"}}
客户端把 401 统一转成 PeerAuthException，其余转成 PeerHttpException(code, message, statusCode, path)。

| HTTP | code | 客户端处理建议 |
| --- | --- | --- |
| 400 | BAD_REQUEST / NOT_A_DIRECTORY | 参数错误，属接线 bug |
| 401 | AUTH_REQUIRED / AUTH_INVALID | 弹访问码输入框 |
| 403 | FORBIDDEN_PATH | 路径越权或系统拒绝访问，提示换目录 |
| 404 | NOT_FOUND / ROUTE_NOT_FOUND | 文件已被删/版本不匹配 |
| 405 | METHOD_NOT_ALLOWED | 接线 bug |
| 409 | ALREADY_EXISTS / DIRECTORY_NOT_EMPTY / IS_A_DIRECTORY | 覆盖确认 / 是否递归删除 |
| 413 | PAYLOAD_TOO_LARGE | 超过 4 GiB 或 JSON >1 MiB |
| 415 | UNSUPPORTED | 例如缩略图不是图片 |
| 500 | INTERNAL | 展示 message，记日志 |
| 503 | UNAVAILABLE | 服务已停止 |

客户端本地异常类型：PeerConnectionException、PeerAuthException、PeerHttpException、PeerProtocolException、TransferCancelledException、TerminalException（code：TERMINAL_START_FAILED / TERMINAL_CLOSED / TERMINAL_TIMEOUT）、UpnpException。

---

## 5. UI 接线约定（pobr_ui/lib/src/peer/ 的职责）

UI 子代理需要的最小状态机（建议）：

~~~dart
class PeerHostController {
  PeerServer? _server;

  bool get isRunning => _server?.isRunning ?? false;
  PeerServerInfo? get info => _server?.info;
  String? get accessCode => _server?.accessCode;
  int get terminals => _server?.activeTerminals ?? 0;

  Future<void> start({required String root, bool beacon = true}) async {
    final PeerServer s = PeerServer(root: root, enableBeacon: beacon);
    final PeerServerInfo info = await s.start();
    _server = s;
    info.port;     // 展示「端口 47995」；若 portSearchAttempts>0 说明被占用后顺延
    info.token;    // 展示成大字 6 位访问码
  }

  Future<void> stop() async => _server?.stop();
  Future<String> refreshCode() => _server!.regenerateAccessCode();
  Future<void> setRoot(String path) => _server!.updateRoot(path);
}
~~~

主控端进入文件/终端页前：先用 PeerClient.ping() 验证 host/port/token，失败展示 PeerAuthException.message；成功后再 list('') 或 openTerminal。

被控端 UI 必展示：访问码（6 位，可点击换码）、实际端口、共享根目录、当前终端数。可选：允许用户手填端口（PeerServer(port: 用户值)，仍会自动顺延）。

---

## 6. 已知限制与未验证项（诚实清单）

- 端口映射只在本机（无 IGD 环境）验证了「discover 返回 null 不抛」；**未在真实路由器上验证 AddPortMapping/DeletePortMapping/GetExternalIPAddress 成功路径**，假 IGD 单元测试覆盖了 SOAP 帧与错误码。
- Windows 编码：PowerShell 5.1 回显与 cmdlet 输出 UTF-8 正确；**原生程序（如 cmd /c echo 中文）仍输出 OEM/GBK 字节，会乱码**。需要严格 UTF-8 用 PeerShell.pwsh。
- 缩略图不做缩放，只回原图字节（<=8 MiB，图片扩展名）。
- resize 帧被接受但服务端不改变真实控制台尺寸。
- 无 TLS：局域网内用，访问码即凭证；跨公网需自备隧道。
- 上传不支持断点续传，下载不支持 Range。
- 终端最多 8 个并发会话；一个 WS 连接一个子进程，不支持多窗口共享同一 shell。
- 未验证：Android 端实机（Flutter 代码未在真机跑过）；WiFi 跨设备大文件吞吐；Windows 防火墙首次放行提示对 47995 的影响。

---

## 7. 变更记录

- v1（23:27）：草案，路径带前导斜杠、tokenValidator 返回 bool、UPnP 方法带 gateway 参数——均与实现不符，已废弃。
- v2（23:41）：按实现校正：相对路径无前导斜杠；tokenValidator 返回 String?；UPnP 用实例 gateway；补充 HTTP/WS 细节引用、错误码表、UI 接线状态机、诚实限制清单。
- v2.1（23:47）：追加「验证状态」一节，记录真实的 analyze/test/e2e 结果。

---

## 8. 验证状态（2026-11-28，真实运行）

~~~powershell
$env:PUB_CACHE='E:\POBR\.pub-cache'
cd E:\POBR\packages\pobr_peer
& E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe analyze
& E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe test
~~~

- analyze：**0 error / 0 warning**；余下 197 条为 style info（prefer_interpolation_to_compose_strings 等）。
- test：**10 个文件 91 个测试全过**（digest 6、protocol 14、path_guard 12、ansi 8、file_service 11、peer_server 14、terminal 7、upnp 14、beacon 5）。
- 进程内集成测试真实起 HttpServer 并读写真临时目录：401/鉴权三种携带方式、上传 1 MiB 随机文件、下载 SHA-256 一致、取消下载、越权 403、端口顺延。
- 终端测试真实启动 powershell.exe/cmd.exe 子进程：echo 标记回读、stderr 分流、关闭后 tasklist 确认 PID 消失。
- 真实运行记录：E:\POBR\_e2e\peer\e2e-report.md（含 1 MiB 上传/下载 SHA-256=85fb476c…36468、powershell 输出 pobr-ok-12346、UPnP discover 返回 null 不抛）。
- 未验证：真实路由器上的 UPnP 映射成功路径、Android 真机、跨设备 WiFi 吞吐（见第 6 节）。
