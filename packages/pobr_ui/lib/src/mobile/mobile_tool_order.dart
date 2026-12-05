import 'package:flutter/foundation.dart';

/// 「更多工具」列表顺序的本机持久化。
///
/// pobr_ui 不绑定具体存储插件：宿主 app 通过 [mobilePreferenceReader] /
/// [mobilePreferenceWriter] 注入实现（Android 端写入应用私有目录），
/// 未注入时顺序只保留在本次运行的内存里。
typedef MobilePreferenceReader = Future<String?> Function(String key);
typedef MobilePreferenceWriter = Future<void> Function(
  String key,
  String value,
);

MobilePreferenceReader? mobilePreferenceReader;
MobilePreferenceWriter? mobilePreferenceWriter;

/// 更多工具顺序在偏好存储里的键。
const String kMobileMoreOrderKey = 'mobile_more_tool_order';

/// 默认顺序（与原版远控「更多工具」一致）。
const List<String> kMobileMoreToolIds = <String>[
  'files',
  'view',
  'terminal',
  'wake',
  'restart',
  'shutdown',
];

/// 工具 id 到显示名的映射。
const Map<String, String> kMobileMoreToolLabels = <String, String>{
  'files': '文件传输',
  'view': '观看模式',
  'terminal': '终端',
  'wake': '远程开机',
  'restart': '重启',
  'shutdown': '关机',
};

/// 把存储里的逗号分隔顺序规整成完整、无重复的列表（缺失项补到末尾）。
List<String> normalizeMobileMoreOrder(String? raw) {
  final Set<String> known = kMobileMoreToolIds.toSet();
  final List<String> result = <String>[];
  if (raw != null) {
    for (final String part in raw.split(',')) {
      final String id = part.trim().toLowerCase();
      if (known.contains(id) && !result.contains(id)) {
        result.add(id);
      }
    }
  }
  for (final String id in kMobileMoreToolIds) {
    if (!result.contains(id)) {
      result.add(id);
    }
  }
  return result;
}

/// 读取本机保存的顺序；没有存储实现时返回默认顺序。
Future<List<String>> loadMobileMoreOrder() async {
  final MobilePreferenceReader? reader = mobilePreferenceReader;
  if (reader == null) {
    return List<String>.of(kMobileMoreToolIds);
  }
  try {
    return normalizeMobileMoreOrder(await reader(kMobileMoreOrderKey));
  } catch (error) {
    debugPrint('读取更多工具顺序失败：' + error.toString());
    return List<String>.of(kMobileMoreToolIds);
  }
}

/// 保存顺序；失败只记日志，不阻塞拖拽交互。
Future<void> saveMobileMoreOrder(List<String> order) async {
  final MobilePreferenceWriter? writer = mobilePreferenceWriter;
  if (writer == null) {
    return;
  }
  try {
    await writer(kMobileMoreOrderKey, order.join(','));
  } catch (error) {
    debugPrint('保存更多工具顺序失败：' + error.toString());
  }
}
