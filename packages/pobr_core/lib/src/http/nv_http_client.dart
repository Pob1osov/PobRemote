import 'dart:convert';
import 'dart:math';

import '../crypto/pob_crypto.dart';
import '../http/gf_xml.dart';
import '../http/pob_http.dart';
import '../identity/client_identity.dart';
import '../pairing/pairing_models.dart';

/// Identity and state of a paired host, from /serverinfo.
class HostInfo {
  HostInfo({
    required this.hostname,
    required this.appVersion,
    required this.uniqueId,
    required this.httpsPort,
    required this.state,
    this.currentGame = 0,
    this.localIp,
    this.mac,
    this.pairStatus,
    this.serverCodecModeSupport = 0,
  });

  final String hostname;
  final String appVersion;
  final String uniqueId;
  final int httpsPort;

  /// SUNSHINE_SERVER_FREE, SUNSHINE_SERVER_BUSY or a legacy NVIDIA state.
  final String state;

  /// Identifier of the app currently running, 0 when idle.
  final int currentGame;
  final String? localIp;
  final String? mac;
  final String? pairStatus;

  /// Codec bitmask the host advertises (SCM_* constants in Limelight.h).
  final int serverCodecModeSupport;

  bool get isBusy => currentGame != 0 || state.toUpperCase().contains('BUSY');
}

/// One launchable application from /applist.
class GsApp {
  GsApp({required this.id, required this.title, this.isHdrSupported = false});

  final int id;
  final String title;
  final bool isHdrSupported;
}

/// Result of a successful /launch or /resume.
class StreamSession {
  StreamSession({required this.sessionUrl, required this.riKey, required this.riKeyId})
      : riKeyIv = _ivFor(riKeyId);

  /// rtsp:// URL the streaming client connects to.
  final String sessionUrl;

  /// 16 byte video encryption key negotiated for this session.
  final List<int> riKey;
  final int riKeyId;

  /// 16 byte AES-GCM IV: the first four bytes are the big endian [riKeyId],
  /// exactly what the native stack expects (see mcc AudioStream.c).
  final List<int> riKeyIv;

  static List<int> _ivFor(int riKeyId) {
    final iv = List<int>.filled(16, 0);
    iv[0] = (riKeyId >> 24) & 0xff;
    iv[1] = (riKeyId >> 16) & 0xff;
    iv[2] = (riKeyId >> 8) & 0xff;
    iv[3] = riKeyId & 0xff;
    return iv;
  }
}

/// Control plane of a paired GameStream host.
///
/// Every call goes over HTTPS with our client certificate, which Sunshine
/// accepts after pairing. The pairing handshake itself lives in
/// [GameStreamPairing] and runs over HTTP instead, see [PobHttpClient].
class NvHttpClient {
  NvHttpClient({
    required this.host,
    required this.identity,
    required this.uniqueId,
    this.httpsPort = 47984,
    this.httpPort = 47989,
    this.httpClient,
  }) {
    httpClient = this.httpClient ??
        PobHttpClient.control(host, identity, port: httpsPort);
  }

  final String host;

  /// Certificate and key the host approved during pairing.
  final ClientIdentity identity;

  /// Client identifier the host keys this client by, shared with pairing.
  final String uniqueId;

  final int httpsPort;
  final int httpPort;

  /// Transport used for control calls; injectable for tests.
  PobHttpClient? httpClient;

  /// A plain HTTP client for the endpoints the host keeps unauthenticated.
  PobHttpClient get pairTransport => PobHttpClient.pairing(host, port: httpPort);

  /// Fetch host state, unique id and ports.
  Future<HostInfo> serverInfo() async {
    final body = await _get('/serverinfo', 'phrase=serverinfo');
    final xml = _checked(body, '读取被控端信息');
    return HostInfo(
      hostname: GfXml.tag(xml, 'hostname') ?? host,
      appVersion: GfXml.tag(xml, 'appversion') ?? '',
      uniqueId: GfXml.tag(xml, 'uniqueid') ?? '',
      httpsPort: int.tryParse(GfXml.tag(xml, 'HttpsPort') ?? '') ?? httpsPort,
      state: GfXml.tag(xml, 'state') ?? '',
      currentGame: int.tryParse(GfXml.tag(xml, 'currentgame') ?? '') ?? 0,
      localIp: GfXml.tag(xml, 'LocalIP'),
      mac: GfXml.tag(xml, 'mac'),
      pairStatus: GfXml.tag(xml, 'PairStatus'),
      serverCodecModeSupport:
          int.tryParse(GfXml.tag(xml, 'ServerCodecModeSupport') ?? '') ?? 0,
    );
  }

  /// Fetch the list of applications the host can start.
  Future<List<GsApp>> appList() async {
    final body = await _get('/applist', 'uniqueid=' + Uri.encodeComponent(uniqueId));
    final xml = _checked(body, '读取应用列表');
    final apps = <GsApp>[];
    for (final block in _blocks(xml, 'App')) {
      final id = int.tryParse(GfXml.tag(block, 'ID') ?? '');
      if (id == null) {
        continue;
      }
      apps.add(GsApp(
        id: id,
        title: GfXml.tag(block, 'AppTitle') ?? ('应用 ' + id.toString()),
        isHdrSupported: GfXml.tag(block, 'IsHdrSupported') == '1',
      ));
    }
    return apps;
  }

  /// Start [appId] and return the RTSP session to connect to.
  ///
  /// [width], [height] and [fps] describe the stream we ask for; the host
  /// may clamp them to a supported mode.
  Future<StreamSession> launch(
    int appId, {
    int width = 1920,
    int height = 1080,
    int fps = 60,
    bool hdr = false,
    bool localAudio = false,
    String? rtspPort,
  }) async {
    final riKey = PobCrypto.randomBytes(16);
    final riKeyId = Random.secure().nextInt(1 << 31);
    final parameters = <String, String>{
      'uniqueid': uniqueId,
      'appid': appId.toString(),
      'mode': width.toString() + 'x' + height.toString() + 'x' + fps.toString(),
      'rikey': PobCrypto.toHex(riKey),
      'rikeyid': riKeyId.toString(),
      'localAudioPlayMode': localAudio ? '1' : '0',
      'hdrMode': hdr ? '1' : '0',
      'gcmap': '0',
    };
    final body = await _get('/launch', PobHttpClient.query(parameters));
    return _sessionFrom(body, '启动应用', riKey, riKeyId);
  }

  /// Ask the host to resume a session it still holds for us.
  Future<StreamSession?> resume() async {
    final riKey = PobCrypto.randomBytes(16);
    final riKeyId = Random.secure().nextInt(1 << 31);
    final body = await _get('/resume', PobHttpClient.query({
      'uniqueid': uniqueId,
      'rikey': PobCrypto.toHex(riKey),
      'rikeyid': riKeyId.toString(),
    }));
    final xml = body;
    if (GfXml.tag(xml, 'resume') != '1') {
      return null;
    }
    return _sessionFrom(xml, '恢复会话', riKey, riKeyId);
  }

  /// Terminate the running application on the host.
  Future<void> quit() async {
    await _get('/cancel', 'uniqueid=' + Uri.encodeComponent(uniqueId));
  }

  /// Forget this client on the host; it must be paired again afterwards.
  Future<void> unpair() async {
    await _get('/unpair', 'uniqueid=' + Uri.encodeComponent(uniqueId));
  }

  StreamSession _sessionFrom(String body, String action, List<int> riKey, int riKeyId) {
    final xml = _checked(body, action);
    final url = GfXml.tag(xml, 'sessionUrl0');
    if (url == null || url.isEmpty) {
      throw PairingException(
        action + '失败：被控端没有返回串流地址。',
        statusCode: GfXml.statusCode(xml),
      );
    }
    return StreamSession(sessionUrl: url, riKey: riKey, riKeyId: riKeyId);
  }

  /// Reject responses whose status code is not 200.
  String _checked(String body, String action) {
    final status = GfXml.statusCode(body);
    if (status == 200 && body.contains('<root')) {
      return body;
    }
    final message = GfXml.statusMessage(body);
    if (status == 401) {
      throw PairingException(
        '被控端拒绝了本机证书，请先在“添加设备”中完成配对。',
        statusCode: status,
      );
    }
    throw PairingException(
      action + '失败：' + (message ?? ('被控端返回状态码 ' + status.toString())),
      statusCode: status,
    );
  }

  Future<String> _get(String path, String query) async {
    final client = httpClient;
    if (client == null) {
      throw PairingException('HTTP 传输层尚未初始化。');
    }
    final response = await client.get(path + '?' + query);
    return response.body;
  }

  /// Split the repeated element of a GameStream list response.
  static List<String> _blocks(String xml, String tagName) {
    final pattern = RegExp('<' + tagName + r'[ >][\s\S]*?</' + tagName + '>');
    return pattern.allMatches(xml).map((m) => m.group(0)!).toList();
  }
}