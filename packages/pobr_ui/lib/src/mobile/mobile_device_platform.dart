import '../services.dart';

/// 设备平台：只用于界面上的小图标与「手机/平板」分组，不参与协议。
enum MobileDevicePlatform { computer, phone }

const List<String> _phoneKeywords = <String>[
  'phone',
  'iphone',
  'ipad',
  'ipod',
  'android',
  'mobile',
  'tablet',
  'galaxy',
  'pixel',
  'oneplus',
  'redmi',
  'xiaomi',
  'honor',
  'huawei',
  'mate',
  'nova',
  'watch',
  'ipados',
  'pad',
  'tab',
  '手机',
  '平板',
  '安卓',
  '华为',
  '荣耀',
  '小米',
  '红米',
  '手表',
  '平板电脑',
];

/// PobRDevice 没有平台字段（services.dart 不在本次改造范围），
/// 这里按设备名做一次可预测的启发式判断：命中手机/平板关键词即为手机端，
/// 否则一律按电脑（被控端）处理。判断结果只影响图标与分组，不影响连接。
MobileDevicePlatform mobilePlatformOf(PobrDevice device) {
  final String name = device.name.toLowerCase();
  for (final String keyword in _phoneKeywords) {
    if (name.contains(keyword)) {
      return MobileDevicePlatform.phone;
    }
  }
  return MobileDevicePlatform.computer;
}

/// 「本机」：设备名与本机设置里的设备名一致（UU 用它标注当前这台手机）。
bool isLocalDevice(PobrDevice device, String localDeviceName) {
  final String deviceName = device.name.trim();
  final String localName = localDeviceName.trim();
  return deviceName.isNotEmpty &&
      localName.isNotEmpty &&
      deviceName == localName;
}
