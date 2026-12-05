import 'package:material_ui/material_ui.dart';
import 'package:pobr_peer/pobr_peer.dart';

/// 被控服务（PeerServer）在界面侧的最小快照。
class PeerHostSnapshot {
  const PeerHostSnapshot({
    required this.running,
    this.port,
    this.token = '',
    this.root = '',
    this.clients = 0,
    this.terminals = 0,
    this.error,
    this.starting = false,
  });

  /// 服务是否在监听。
  final bool running;

  /// 实际监听端口；未启动时为 null。
  final int? port;

  /// 6 位访问码。
  final String token;

  /// 共享根目录。
  final String root;

  /// 当前连接数。
  final int clients;

  /// 当前终端会话数。
  final int terminals;

  /// 启动失败原因；正常时为 null。
  final String? error;

  /// 是否正在启动。
  final bool starting;

  /// 是否可用。
  bool get available => running && port != null;
}

/// 被控服务控制器接口，由应用层（PobRemote_C/lib/peer_host.dart）实现并注册。
abstract class PeerHostController extends ChangeNotifier {
  /// 当前快照。
  PeerHostSnapshot get snapshot;

  /// 重新生成 6 位访问码。
  Future<void> regenerateAccessCode();

  /// 修改共享根目录。
  Future<void> updateSharedRoot(String root);

  /// 重新尝试启动服务。
  Future<void> restart();

  /// 强制刷新快照（连接数等）。
  void refresh();
}

/// 未接入被控服务时的占位实现。
class UnavailablePeerHost extends PeerHostController {
  UnavailablePeerHost({String? reason})
    : _snapshot = PeerHostSnapshot(
        running: false,
        error: reason ?? '被控服务未启动',
      );

  PeerHostSnapshot _snapshot;

  @override
  PeerHostSnapshot get snapshot => _snapshot;

  @override
  Future<void> regenerateAccessCode() async {}

  @override
  Future<void> updateSharedRoot(String root) async {
    _snapshot = PeerHostSnapshot(running: false, error: '被控服务未启动');
    notifyListeners();
  }

  @override
  Future<void> restart() async {}

  @override
  void refresh() {}
}

/// 被控服务控制器的注册点：应用启动时注入，未注入时给出占位实现。
class PeerHostRegistry {
  PeerHostRegistry._();

  static PeerHostController? _controller;

  /// 注册（传 null 表示撤销）。
  static void register(PeerHostController? controller) {
    _controller = controller;
  }

  /// 当前控制器。
  static PeerHostController get instance =>
      _controller ?? (_fallback ??= UnavailablePeerHost());

  static PeerHostController? _fallback;
}

/// 主控端连接参数与已建立的连接。
class PeerConnectionController extends ChangeNotifier {
  PeerConnectionController();

  /// 进程内共享实例（三页共用一个连接）。
  static final PeerConnectionController shared = PeerConnectionController();

  String _host = '127.0.0.1';
  int _port = 47995;
  String _token = '';
  bool _busy = false;
  String? _error;
  String _peerName = '';
  String _rootName = '';
  bool _connected = false;

  /// 主机地址。
  String get host => _host;

  /// 端口。
  int get port => _port;

  /// 访问码。
  String get token => _token;

  /// 是否正在连接。
  bool get busy => _busy;

  /// 最近一次错误。
  String? get error => _error;

  /// 是否已连接。
  bool get connected => _connected;

  /// 对端机器名。
  String get peerName => _peerName;

  /// 对端根目录名。
  String get rootName => _rootName;

  /// 连接成功后创建；断开后为 null。
  PeerClientHolder? _holder;

  /// 已建立的连接载体。
  PeerClientHolder? get holder => _holder;

  /// 把被控服务快照里的端口/访问码填进连接参数（同机自测用）。
  void applyHostSnapshot(PeerHostSnapshot snapshot) {
    if (!snapshot.available) {
      return;
    }
    _port = snapshot.port!;
    if (snapshot.token.isNotEmpty) {
      _token = snapshot.token;
    }
    notifyListeners();
  }

  /// 更新参数。
  void setParams({String? host, int? port, String? token}) {
    if (host != null) {
      _host = host.trim();
    }
    if (port != null) {
      _port = port;
    }
    if (token != null) {
      _token = token.trim();
    }
    notifyListeners();
  }

  /// 建立连接并验证访问码；成功返回 true。
  Future<bool> connect() async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final PeerClientHolder holder = PeerClientHolder(
        host: _host,
        port: _port,
        token: _token,
      );
      final identity = await holder.client.ping();
      _peerName = identity.name;
      _rootName = identity.rootName ?? '';
      _holder = holder;
      _connected = true;
      _busy = false;
      notifyListeners();
      return true;
    } on PeerException catch (error) {
      _error = peerErrorText(error);
      _connected = false;
      _holder = null;
    } on Object catch (error) {
      _error = error.toString();
      _connected = false;
      _holder = null;
    }
    _busy = false;
    notifyListeners();
    return false;
  }

  /// 断开连接。
  void disconnect() {
    _holder?.close();
    _holder = null;
    _connected = false;
    _peerName = '';
    _rootName = '';
    notifyListeners();
  }

  /// 清理错误。
  void clearError() {
    _error = null;
    notifyListeners();
  }
}

/// 一个 PeerClient 的薄包装，便于页面持有与释放。
class PeerClientHolder {
  PeerClientHolder({required String host, required int port, required String token})
    : client = PeerClient(host: host, port: port, token: token);

  /// 底层客户端。
  final PeerClient client;

  /// 关闭。
  void close() {
    client.close();
  }
}

/// 把 PeerException 翻译成中文提示。
String peerErrorText(PeerException error) {
  switch (error.code) {
    case PeerErrorCode.authRequired:
    case PeerErrorCode.authInvalid:
      return '访问码不正确，请在被控端设置页确认 6 位访问码。';
    case PeerErrorCode.connectionFailed:
      return '连不上被控服务，请确认地址、端口与被控端已启动。';
    case PeerErrorCode.unavailable:
      return '被控服务未启动或端口不可用。';
    case PeerErrorCode.notFound:
    case PeerErrorCode.routeNotFound:
      return '目标不存在：' + (error.path ?? '');
    case PeerErrorCode.alreadyExists:
      return '目标已存在：' + (error.path ?? '');
    case PeerErrorCode.directoryNotEmpty:
      return '目录非空，先清空再删除。';
    case PeerErrorCode.isADirectory:
    case PeerErrorCode.notADirectory:
      return '文件与目录类型不匹配：' + error.message;
    case PeerErrorCode.forbiddenPath:
      return '路径超出被控端共享根目录。';
    case PeerErrorCode.badRequest:
      return '参数不合法：' + error.message;
    case PeerErrorCode.payloadTooLarge:
      return '文件超过被控端允许的上传大小。';
    case PeerErrorCode.unsupported:
      return '被控端不支持该操作：' + error.message;
    case PeerErrorCode.terminalStartFailed:
      return '被控端无法启动 shell 子进程。';
    case PeerErrorCode.terminalClosed:
      return '终端会话已关闭。';
    case PeerErrorCode.terminalTimeout:
      return '终端长时间无响应，连接已断开，请重新连接。';
    case PeerErrorCode.cancelled:
      return '传输已取消。';
    case PeerErrorCode.upnpNoGateway:
      return '路由器不支持或未开启 UPnP，无法自动做端口映射。';
    case PeerErrorCode.upnpNoService:
      return '路由器缺少 WAN 连接服务，无法做端口映射。';
    case PeerErrorCode.upnpNoPermission:
      return '路由器拒绝该映射请求（权限或参数不符）。';
    case PeerErrorCode.upnpConflict:
      return '该外部端口已被占用，换一个外部端口。';
    case PeerErrorCode.upnpMappingNotFound:
      return '没有找到这条端口映射（可能已被删除）。';
    case PeerErrorCode.upnpHttp:
      return 'UPnP 请求失败（路由器无响应或地址不可达）。';
    case PeerErrorCode.upnpParse:
      return '路由器返回的设备描述无法解析。';
    case PeerErrorCode.upnpSoap:
      return '路由器返回错误：' + error.message;
    default:
      return error.message;
  }
}
