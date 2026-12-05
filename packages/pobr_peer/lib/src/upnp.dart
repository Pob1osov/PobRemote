/// UPnP IGD（Internet Gateway Device）支持：SSDP 发现 + SOAP 端口映射。
///
/// 只用 dart:io / dart:convert，不依赖第三方 XML 库。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'models.dart';

// ---------------------------------------------------------------------------
// 极简 XML 解析
// ---------------------------------------------------------------------------

/// 一个 XML 元素。
class XmlNode {
  XmlNode(this.name, {Map<String, String>? attributes})
    : attributes = attributes ?? const <String, String>{};

  /// 完整标签名（可能带命名空间前缀）。
  final String name;
  final Map<String, String> attributes;
  final List<XmlNode> children = <XmlNode>[];
  final StringBuffer _text = StringBuffer();

  /// 元素内直接文本（已去实体、已 trim）。
  String get text => _text.toString().trim();

  /// 去掉命名空间前缀后的本地名。
  String get localName => XmlNode.localNameOf(name);

  /// 属性值（区分大小写）。
  String? attribute(String key) {
    final String? direct = attributes[key];
    if (direct != null) return direct;
    final String lower = key.toLowerCase();
    for (final MapEntry<String, String> entry in attributes.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  /// 直接子元素里找本地名匹配的第一个。
  XmlNode? find(String localName) {
    for (final XmlNode child in children) {
      if (child.localName == localName) return child;
    }
    return null;
  }

  /// 直接子元素里所有本地名匹配的元素。
  Iterable<XmlNode> findAll(String localName) {
    return children.where((XmlNode child) => child.localName == localName);
  }

  /// 直接子元素的文本。
  String? findText(String localName) {
    final XmlNode? child = find(localName);
    return child == null ? null : child.text;
  }

  /// 深度优先遍历所有后代。
  Iterable<XmlNode> get descendants {
    return _walk(this).skip(1);
  }

  static Iterable<XmlNode> _walk(XmlNode node) sync* {
    yield node;
    for (final XmlNode child in node.children) {
      yield* _walk(child);
    }
  }

  /// 所有后代里本地名匹配的元素。
  Iterable<XmlNode> findDescendants(String localName) {
    return descendants.where((XmlNode node) => node.localName == localName);
  }

  /// 解析出错时抛出的 XML 错误。
  static String localNameOf(String qualifiedName) {
    final int colon = qualifiedName.indexOf(':');
    return colon < 0 ? qualifiedName : qualifiedName.substring(colon + 1);
  }

  @override
  String toString() => '<' + name + '>(' + children.length.toString() + ' children)';
}

/// 足以解析 UPnP 设备描述的极简 XML 解析器。
///
/// 支持：XML 声明、注释、CDATA、DOCTYPE、自闭合标签、单双引号属性、
/// 常见实体与数字实体。不支持 DTD 实体定义与混合内容精确定位。
abstract final class MiniXml {
  static XmlNode parse(String input) {
    final XmlNode document = XmlNode('#document');
    final List<XmlNode> stack = <XmlNode>[document];
    final int length = input.length;
    int index = 0;
    while (index < length) {
      final int lt = input.indexOf('<', index);
      if (lt < 0) {
        _addText(stack.last, input.substring(index));
        break;
      }
      if (lt > index) {
        _addText(stack.last, input.substring(index, lt));
      }
      if (input.startsWith('<!--', lt)) {
        final int end = input.indexOf('-->', lt + 4);
        index = end < 0 ? length : end + 3;
        continue;
      }
      if (input.startsWith('<![CDATA[', lt)) {
        final int end = input.indexOf(']]>', lt + 9);
        if (end < 0) {
          throw UpnpException(
            PeerErrorCode.upnpParse,
            'CDATA 没有结束标记',
          );
        }
        stack.last._text.write(input.substring(lt + 9, end));
        index = end + 3;
        continue;
      }
      if (input.startsWith('<?', lt)) {
        final int end = input.indexOf('?>', lt + 2);
        index = end < 0 ? length : end + 2;
        continue;
      }
      if (input.startsWith('<!', lt)) {
        final int end = input.indexOf('>', lt + 2);
        index = end < 0 ? length : end + 1;
        continue;
      }
      final int gt = _findTagEnd(input, lt + 1);
      if (gt < 0) {
        throw UpnpException(
          PeerErrorCode.upnpParse,
          'XML 标签没有结束的 >',
        );
      }
      final String inner = input.substring(lt + 1, gt);
      index = gt + 1;
      if (inner.startsWith('/')) {
        final String closeName = inner.substring(1).trim();
        for (int k = stack.length - 1; k > 0; k--) {
          if (stack[k].name == closeName) {
            final int removeFrom = k;
            stack.removeRange(removeFrom, stack.length);
            break;
          }
        }
        continue;
      }
      final bool selfClosing = inner.endsWith('/');
      final String body =
          selfClosing ? inner.substring(0, inner.length - 1) : inner;
      final int space = _firstWhitespace(body);
      final String name = (space < 0 ? body : body.substring(0, space)).trim();
      if (name.isEmpty) {
        continue;
      }
      final Map<String, String> attrs = space < 0
          ? const <String, String>{}
          : _parseAttributes(body.substring(space + 1));
      final XmlNode node = XmlNode(name, attributes: attrs);
      stack.last.children.add(node);
      if (!selfClosing) stack.add(node);
    }
    return document;
  }

  static int _findTagEnd(String text, int from) {
    String? quote;
    for (int i = from; i < text.length; i++) {
      final String ch = text[i];
      if (quote != null) {
        if (ch == quote) quote = null;
        continue;
      }
      if (ch == '"' || ch == "'") {
        quote = ch;
        continue;
      }
      if (ch == '>') return i;
    }
    return -1;
  }

  static int _firstWhitespace(String text) {
    for (int i = 0; i < text.length; i++) {
      final String ch = text[i];
      if (ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n') return i;
    }
    return -1;
  }

  static final RegExp _attributePattern = RegExp(
    '([^\\s=/>]+)\\s*=\\s*("([^"]*)"|\'([^\']*)\')',
  );

  static Map<String, String> _parseAttributes(String text) {
    final Map<String, String> result = <String, String>{};
    for (final RegExpMatch match in _attributePattern.allMatches(text)) {
      final String name = match.group(1)!;
      final String raw = match.group(3) ?? match.group(4) ?? '';
      result[name] = _decodeEntities(raw);
    }
    return result;
  }

  static void _addText(XmlNode node, String raw) {
    if (raw.isEmpty) return;
    node._text.write(_decodeEntities(raw));
  }

  static String _decodeEntities(String raw) {
    if (!raw.contains('&')) return raw;
    final StringBuffer out = StringBuffer();
    int index = 0;
    while (index < raw.length) {
      final int amp = raw.indexOf('&', index);
      if (amp < 0) {
        out.write(raw.substring(index));
        break;
      }
      out.write(raw.substring(index, amp));
      final int semi = raw.indexOf(';', amp + 1);
      if (semi < 0 || semi - amp > 12) {
        out.write('&');
        index = amp + 1;
        continue;
      }
      final String entity = raw.substring(amp + 1, semi);
      final String? decoded = _decodeEntity(entity);
      if (decoded == null) {
        out.write(raw.substring(amp, semi + 1));
      } else {
        out.write(decoded);
      }
      index = semi + 1;
    }
    return out.toString();
  }

  static String? _decodeEntity(String entity) {
    switch (entity) {
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'amp':
        return '&';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
      case 'nbsp':
        return ' ';
    }
    if (entity.startsWith('#x') || entity.startsWith('#X')) {
      final int? code = int.tryParse(entity.substring(2), radix: 16);
      if (code != null) return String.fromCharCode(code);
    }
    if (entity.startsWith('#')) {
      final int? code = int.tryParse(entity.substring(1));
      if (code != null) return String.fromCharCode(code);
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// SSDP 发现
// ---------------------------------------------------------------------------

/// 一个 SSDP 响应。
class SsdpSearchResult {
  const SsdpSearchResult({
    required this.location,
    required this.searchTarget,
    this.usn,
    this.server,
    this.address,
  });

  final Uri location;
  final String searchTarget;
  final String? usn;
  final String? server;

  /// 响应包来源地址（通常是网关 LAN IP）。
  final String? address;

  @override
  String toString() => 'SsdpSearchResult(' + location.toString() + ')';
}

/// SSDP 广播地址。
const String ssdpMulticastAddress = '239.255.255.250';

/// SSDP 端口。
const int ssdpPort = 1900;

/// IGD 设备搜索目标。
const String igdDeviceSearchTarget =
    'urn:schemas-upnp-org:device:InternetGatewayDevice:1';

/// 发 M-SEARCH 收集响应的 LOCATION。
///
/// 没有网关、没有网络或 socket 打不开时返回空列表，不抛异常。
Future<List<SsdpSearchResult>> ssdpSearch({
  String searchTarget = igdDeviceSearchTarget,
  Duration timeout = const Duration(seconds: 2),
  int mx = 2,
}) async {
  RawDatagramSocket? socket;
  StreamSubscription<RawSocketEvent>? subscription;
  final List<SsdpSearchResult> results = <SsdpSearchResult>[];
  final Set<String> seen = <String>{};
  try {
    socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      0,
      reuseAddress: true,
    );
    socket.broadcastEnabled = true;
    final List<int> request = utf8.encode(
      'M-SEARCH * HTTP/1.1\r\n'
      'HOST: ' +
          ssdpMulticastAddress +
          ':' +
          ssdpPort.toString() +
          '\r\n'
              'MAN: "ssdp:discover"\r\n'
              'MX: ' +
          mx.toString() +
          '\r\n'
              'ST: ' +
          searchTarget +
          '\r\n\r\n',
    );
    final InternetAddress multicast = InternetAddress(ssdpMulticastAddress);
    void sendOnce() {
      try {
        socket?.send(request, multicast, ssdpPort);
      } on SocketException {
        // 没有多播能力时只能等超时。
      } on Object {
        // 同上。
      }
    }

    subscription = socket.listen((RawSocketEvent event) {
      if (event != RawSocketEvent.read) return;
      final Datagram? datagram = socket?.receive();
      if (datagram == null) return;
      final String text = utf8.decode(datagram.data, allowMalformed: true);
      final Map<String, String> headers = _parseHttpHeaders(text);
      final String? location = headers['location'];
      if (location == null) return;
      Uri uri;
      try {
        uri = Uri.parse(location);
      } on FormatException {
        return;
      }
      if (!seen.add(uri.toString())) return;
      results.add(
        SsdpSearchResult(
          location: uri,
          searchTarget: headers['st'] ?? searchTarget,
          usn: headers['usn'],
          server: headers['server'],
          address: datagram.address.address,
        ),
      );
    });
    sendOnce();
    Timer(const Duration(milliseconds: 300), sendOnce);
    await Future<void>.delayed(timeout);
  } on SocketException {
    return results;
  } on Object {
    return results;
  } finally {
    await subscription?.cancel();
    socket?.close();
  }
  return results;
}

Map<String, String> _parseHttpHeaders(String text) {
  final Map<String, String> headers = <String, String>{};
  final List<String> lines = text.split('\r\n');
  for (final String line in lines.skip(1)) {
    if (line.isEmpty) break;
    final int colon = line.indexOf(':');
    if (colon <= 0) continue;
    headers[line.substring(0, colon).trim().toLowerCase()] =
        line.substring(colon + 1).trim();
  }
  return headers;
}

// ---------------------------------------------------------------------------
// UPnP 客户端
// ---------------------------------------------------------------------------

/// WAN 连接服务类型（WANIPConnection 优先，WANPPPConnection 用作回落）。
const List<String> wanConnectionServiceTypes = <String>[
  'urn:schemas-upnp-org:service:WANIPConnection:2',
  'urn:schemas-upnp-org:service:WANIPConnection:1',
  'urn:schemas-upnp-org:service:WANPPPConnection:1',
];

/// 一个 UPnP IGD 客户端。
///
/// 用 [discover] 找网关；找不到返回 null（不抛异常）。后续调用会自动
/// 重新发现一次并在真的没有网关时抛 [UpnpException]（upnpNoGateway）。
///
/// 测试时可以直接传入 [gateway] 和 [httpClient]，避免真实网络。
class UpnpClient {
  UpnpClient({
    UpnpGatewayInfo? gateway,
    Duration searchTimeout = const Duration(seconds: 2),
    Duration requestTimeout = const Duration(seconds: 5),
    HttpClient? httpClient,
    String? localAddress,
  }) : _gateway = gateway,
       _searchTimeout = searchTimeout,
       _requestTimeout = requestTimeout,
       _httpClient = httpClient,
       _localAddressOverride = localAddress;

  final Duration _searchTimeout;
  final Duration _requestTimeout;
  final HttpClient? _httpClient;
  final String? _localAddressOverride;

  UpnpGatewayInfo? _gateway;
  HttpClient? _client;
  bool _closed = false;

  /// 当前使用的网关（discover 之后非 null）。
  UpnpGatewayInfo? get gateway => _gateway;

  /// 是否已经找到网关。
  bool get isReady => _gateway != null;

  /// SSDP 发现 IGD 并读取设备描述；没有网关返回 null。
  Future<UpnpGatewayInfo?> discover({Duration? timeout}) async {
    if (_gateway != null) return _gateway;
    final List<SsdpSearchResult> responses = await ssdpSearch(
      timeout: timeout ?? _searchTimeout,
    );
    for (final SsdpSearchResult response in responses) {
      try {
        final UpnpGatewayInfo gateway = await _loadDescription(response);
        _gateway = gateway;
        return gateway;
      } on UpnpException {
        continue;
      } on Object {
        continue;
      }
    }
    // 有的路由器只认 ST=upnp:rootdevice；最后再试一次。
    if (responses.isEmpty) {
      final List<SsdpSearchResult> roots = await ssdpSearch(
        searchTarget: 'upnp:rootdevice',
        timeout: timeout ?? _searchTimeout,
      );
      for (final SsdpSearchResult response in roots) {
        try {
          final UpnpGatewayInfo gateway = await _loadDescription(response);
          _gateway = gateway;
          return gateway;
        } on Object {
          continue;
        }
      }
    }
    return null;
  }

  /// 确保有网关，否则抛 upnpNoGateway。
  Future<UpnpGatewayInfo> requireGateway() async {
    final UpnpGatewayInfo? cached = _gateway ?? await discover();
    if (cached == null) {
      throw UpnpException(
        PeerErrorCode.upnpNoGateway,
        '没有找到支持 UPnP IGD 的路由器（SSDP 无响应或设备描述里没有 WAN 连接服务）',
      );
    }
    return cached;
  }

  /// 查询外部 IP。
  Future<String> getExternalIp() async {
    final Map<String, String> response = await _invoke(
      'GetExternalIPAddress',
      const <String, String>{},
    );
    final String value = response['NewExternalIPAddress'] ?? '';
    if (value.isEmpty) {
      throw UpnpException(
        PeerErrorCode.upnpSoap,
        '网关返回了空的外部 IP',
        soapAction: 'GetExternalIPAddress',
      );
    }
    _gateway = _gateway == null
        ? null
        : UpnpGatewayInfo(
            descriptionUrl: _gateway!.descriptionUrl,
            controlUrl: _gateway!.controlUrl,
            serviceType: _gateway!.serviceType,
            friendlyName: _gateway!.friendlyName,
            modelName: _gateway!.modelName,
            manufacturer: _gateway!.manufacturer,
            localAddress: _gateway!.localAddress,
            externalIp: value,
          );
    return value;
  }

  /// 添加 TCP/UDP 端口映射；[externalPort] 省略时用 [internalPort]。
  Future<UpnpPortMapping> addPortMapping({
    required int internalPort,
    int? externalPort,
    String protocol = 'TCP',
    String description = 'PobR peer',
    int leaseDuration = 0,
    String? internalClient,
  }) async {
    if (internalPort <= 0 || internalPort > 65535) {
      throw PeerBadRequestException('内网端口不合法：' + internalPort.toString());
    }
    final int external = externalPort ?? internalPort;
    if (external <= 0 || external > 65535) {
      throw PeerBadRequestException('外网端口不合法：' + external.toString());
    }
    final String transport = protocol.toUpperCase();
    final String client = internalClient ??
        _localAddressOverride ??
        (await requireGateway()).localAddress ??
        (await localIpv4Address()) ??
        '';
    if (client.isEmpty) {
      throw UpnpException(
        PeerErrorCode.upnpNoPermission,
        '无法确定本机局域网 IP，不能建立映射',
      );
    }
    await _invoke('AddPortMapping', <String, String>{
      'NewRemoteHost': '',
      'NewExternalPort': external.toString(),
      'NewProtocol': transport,
      'NewInternalPort': internalPort.toString(),
      'NewInternalClient': client,
      'NewEnabled': '1',
      'NewPortMappingDescription': description,
      'NewLeaseDuration': leaseDuration.toString(),
    });
    return UpnpPortMapping(
      externalPort: external,
      internalPort: internalPort,
      protocol: transport,
      internalClient: client,
      description: description,
      leaseSeconds: leaseDuration,
    );
  }

  /// 列出映射（从 [start] 开始，最多 [limit] 条）。
  Future<List<UpnpPortMapping>> listMappings({
    int start = 0,
    int limit = 32,
    String? protocol,
  }) async {
    final List<UpnpPortMapping> mappings = <UpnpPortMapping>[];
    for (int index = start; index < start + limit; index++) {
      try {
        final Map<String, String> response = await _invoke(
          'GetGenericPortMappingEntry',
          <String, String>{'NewPortMappingIndex': index.toString()},
        );
        final UpnpPortMapping mapping = UpnpPortMapping(
          externalPort: _toInt(response['NewExternalPort']),
          internalPort: _toInt(response['NewInternalPort']),
          protocol: (response['NewProtocol'] ?? 'TCP').toUpperCase(),
          internalClient: response['NewInternalClient'] ?? '',
          description: response['NewPortMappingDescription'] ?? '',
          enabled: (response['NewEnabled'] ?? '1') != '0',
          leaseSeconds: _toInt(response['NewLeaseDuration']),
          remoteHost: response['NewRemoteHost'] ?? '',
        );
        if (protocol == null ||
            mapping.protocol == protocol.toUpperCase()) {
          mappings.add(mapping);
        }
      } on UpnpException catch (error) {
        if (error.code == PeerErrorCode.upnpMappingNotFound) break;
        rethrow;
      }
    }
    return mappings;
  }

  /// 删除映射。
  Future<void> deletePortMapping({
    required int externalPort,
    String protocol = 'TCP',
  }) async {
    if (externalPort <= 0 || externalPort > 65535) {
      throw PeerBadRequestException('外网端口不合法：' + externalPort.toString());
    }
    await _invoke('DeletePortMapping', <String, String>{
      'NewRemoteHost': '',
      'NewExternalPort': externalPort.toString(),
      'NewProtocol': protocol.toUpperCase(),
    });
  }

  /// 关闭内部 HttpClient。
  void close() {
    _closed = true;
    _client?.close(force: true);
    _client = null;
    _httpClient?.close(force: true);
  }

  // -- 内部 ---------------------------------------------------------------

  Future<UpnpGatewayInfo> _loadDescription(SsdpSearchResult response) async {
    final HttpClient client = _http();
    final HttpClientRequest request = await client
        .getUrl(response.location)
        .timeout(_requestTimeout);
    request.headers.set('User-Agent', 'PobR-peer/0.0.110 UPnP/1.1');
    final HttpClientResponse httpResponse = await request.close().timeout(
      _requestTimeout,
    );
    if (httpResponse.statusCode != 200) {
      throw UpnpException(
        PeerErrorCode.upnpHttp,
        '设备描述返回 HTTP ' + httpResponse.statusCode.toString(),
      );
    }
    final String xml = await httpResponse
        .transform(const Utf8Decoder(allowMalformed: true))
        .join()
        .timeout(_requestTimeout);
    final XmlNode document = MiniXml.parse(xml);
    final XmlNode? rootDevice = _rootDevice(document);
    if (rootDevice == null) {
      throw UpnpException(
        PeerErrorCode.upnpParse,
        '设备描述里没有 device 节点',
      );
    }
    final XmlNode? serviceNode = _wanConnectionService(rootDevice);
    if (serviceNode == null) {
      throw UpnpException(
        PeerErrorCode.upnpNoService,
        '设备描述里没有 WANIPConnection/WANPPPConnection 服务',
      );
    }
    final String? controlPath = serviceNode.findText('controlURL');
    if (controlPath == null || controlPath.isEmpty) {
      throw UpnpException(
        PeerErrorCode.upnpNoService,
        'WAN 连接服务缺少 controlURL',
      );
    }
    final Uri controlUrl = response.location.resolve(controlPath);
    final String serviceType =
        serviceNode.findText('serviceType') ?? wanConnectionServiceTypes[1];
    final String? localAddress =
        _localAddressOverride ?? await _localAddressFor(response.location);
    return UpnpGatewayInfo(
      descriptionUrl: response.location,
      controlUrl: controlUrl,
      serviceType: serviceType,
      friendlyName: rootDevice.findText('friendlyName'),
      modelName: rootDevice.findText('modelName'),
      manufacturer: rootDevice.findText('manufacturer'),
      localAddress: localAddress,
    );
  }

  static XmlNode? _rootDevice(XmlNode document) {
    for (final XmlNode node in document.findDescendants('device')) {
      final String? type = node.findText('deviceType');
      if (type != null && type.contains('InternetGatewayDevice')) {
        return node;
      }
    }
    // 回落到第一个 device（某些设备不带 deviceType）。
    for (final XmlNode node in document.findDescendants('device')) {
      return node;
    }
    return null;
  }

  static XmlNode? _wanConnectionService(XmlNode rootDevice) {
    final List<XmlNode> services =
        rootDevice.findDescendants('service').toList(growable: false);
    for (final String wanted in wanConnectionServiceTypes) {
      for (final XmlNode service in services) {
        final String? type = service.findText('serviceType');
        if (type != null && type.startsWith(wanted.substring(0, wanted.length - 2))) {
          return service;
        }
      }
    }
    for (final XmlNode service in services) {
      final String? type = service.findText('serviceType');
      if (type != null &&
          (type.contains('WANIPConnection') || type.contains('WANPPPConnection'))) {
        return service;
      }
    }
    return null;
  }

  Future<Map<String, String>> _invoke(
    String action,
    Map<String, String> arguments,
  ) async {
    final UpnpGatewayInfo gateway = await requireGateway();
    if (_closed) {
      throw UpnpException(PeerErrorCode.unavailable, 'UpnpClient 已关闭');
    }
    final StringBuffer body = StringBuffer();
    body.write(
      '<?xml version="1.0" encoding="utf-8"?>'
      '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
      's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
      '<s:Body><u:',
    );
    body.write(action);
    body.write(' xmlns:u="');
    body.write(gateway.serviceType);
    body.write('">');
    for (final MapEntry<String, String> entry in arguments.entries) {
      body.write('<');
      body.write(entry.key);
      body.write('>');
      body.write(_escapeXml(entry.value));
      body.write('</');
      body.write(entry.key);
      body.write('>');
    }
    body.write('</u:');
    body.write(action);
    body.write('></s:Body></s:Envelope>');
    final List<int> bytes = utf8.encode(body.toString());
    final HttpClient client = _http();
    final HttpClientRequest request = await client
        .postUrl(gateway.controlUrl)
        .timeout(_requestTimeout);
    request.headers.set('Content-Type', 'text/xml; charset="utf-8"');
    request.headers.set(
      'SOAPAction',
      '"' + gateway.serviceType + '#' + action + '"',
    );
    request.headers.set('User-Agent', 'PobR-peer/0.0.110 UPnP/1.1');
    request.contentLength = bytes.length;
    request.add(bytes);
    final HttpClientResponse response = await request.close().timeout(
      _requestTimeout,
    );
    final String text = await response
        .transform(const Utf8Decoder(allowMalformed: true))
        .join()
        .timeout(_requestTimeout);
    if (text.contains('UPnPError') || response.statusCode >= 400) {
      throw _soapFault(text, response.statusCode, action);
    }
    final XmlNode document = MiniXml.parse(text);
    final XmlNode? responseNode =
        document.findDescendants(action + 'Response').isEmpty
        ? null
        : document.findDescendants(action + 'Response').first;
    if (responseNode == null) {
      throw UpnpException(
        PeerErrorCode.upnpSoap,
        'SOAP 响应里没有 ' + action + 'Response',
        soapAction: action,
      );
    }
    final Map<String, String> values = <String, String>{};
    for (final XmlNode child in responseNode.children) {
      values[child.localName] = child.text;
    }
    return values;
  }

  UpnpException _soapFault(String text, int status, String action) {
    int? errorCode;
    String? description;
    final RegExpMatch? codeMatch =
        RegExp(r'<errorCode>\s*(\d+)\s*</errorCode>', caseSensitive: false)
            .firstMatch(text);
    if (codeMatch != null) errorCode = int.tryParse(codeMatch.group(1)!);
    final RegExpMatch? descMatch = RegExp(
      'errorDescription>([^<]*)<',
      caseSensitive: false,
    ).firstMatch(text);
    if (descMatch != null) description = descMatch.group(1)?.trim();
    final String code = _mapUpnpError(errorCode);
    return UpnpException(
      code,
      _explain(code, errorCode, description, action, status),
      upnpErrorCode: errorCode,
      soapAction: action,
    );
  }

  static String _mapUpnpError(int? upnpCode) {
    switch (upnpCode) {
      case 606:
      case 602:
        return PeerErrorCode.upnpNoPermission;
      case 718:
      case 733:
      case 725:
      case 724:
        return PeerErrorCode.upnpConflict;
      case 713:
      case 714:
        return PeerErrorCode.upnpMappingNotFound;
      case 401:
      case 402:
      case 501:
        return PeerErrorCode.upnpSoap;
      default:
        return PeerErrorCode.upnpSoap;
    }
  }

  static String _explain(
    String code,
    int? upnpCode,
    String? description,
    String action,
    int status,
  ) {
    final String upstream = description == null || description.isEmpty
        ? 'HTTP ' + status.toString()
        : description;
    switch (code) {
      case PeerErrorCode.upnpNoPermission:
        return '路由器拒绝了这个操作（UPnP 错误 ' +
            (upnpCode?.toString() ?? '?') +
            '：' +
            upstream +
            '）。检查路由器是否允许 UPnP 配置。';
      case PeerErrorCode.upnpConflict:
        return '端口映射冲突（UPnP 错误 ' +
            (upnpCode?.toString() ?? '?') +
            '：' +
            upstream +
            '）。换一个外部端口或先删除旧映射。';
      case PeerErrorCode.upnpMappingNotFound:
        return '映射不存在（UPnP 错误 ' +
            (upnpCode?.toString() ?? '?') +
            '：' +
            upstream +
            '）';
      default:
        return '网关执行 ' +
            action +
            ' 失败（UPnP 错误 ' +
            (upnpCode?.toString() ?? '?') +
            '：' +
            upstream +
            '）';
    }
  }

  HttpClient _http() {
    final HttpClient client = _httpClient ?? HttpClient();
    client.connectionTimeout = _requestTimeout;
    client.userAgent = 'PobR-peer/0.0.110';
    _client = client;
    return client;
  }

  /// 选一个和网关同网段的本机 IPv4。
  Future<String?> _localAddressFor(Uri descriptionUrl) async {
    final String? override = _localAddressOverride;
    if (override != null && override.isNotEmpty) return override;
    final String? sameSubnet = await _localAddressMatching(descriptionUrl.host);
    return sameSubnet ?? await localIpv4Address();
  }

  static Future<String?> _localAddressMatching(String gatewayHost) async {
    final String? prefix = _subnetPrefix(gatewayHost);
    if (prefix == null) return null;
    try {
      final List<NetworkInterface> interfaces =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      for (final NetworkInterface interface in interfaces) {
        for (final InternetAddress address in interface.addresses) {
          if (address.isLoopback) continue;
          if (_subnetPrefix(address.address) == prefix) return address.address;
        }
      }
    } on Object {
      return null;
    }
    return null;
  }

  static String? _subnetPrefix(String ip) {
    final List<String> parts = ip.split('.');
    if (parts.length != 4) return null;
    return parts[0] + '.' + parts[1] + '.' + parts[2];
  }

  static int _toInt(String? value) {
    if (value == null) return 0;
    return int.tryParse(value.trim()) ?? 0;
  }

  static String _escapeXml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}

/// 本机第一个非环回 IPv4 地址（找不到返回 null）。
Future<String?> localIpv4Address() async {
  try {
    final List<NetworkInterface> interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final NetworkInterface interface in interfaces) {
      for (final InternetAddress address in interface.addresses) {
        if (address.isLoopback) continue;
        if (address.address.startsWith('169.254.')) continue;
        return address.address;
      }
    }
  } on Object {
    return null;
  }
  return null;
}
