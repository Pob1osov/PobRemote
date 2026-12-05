import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_live/pobr_live.dart';

/// 真实独立实例日志片段（2026-11-29 01:25:50，Sunshine 2026.914.233613），
/// 那时只有虚拟屏接在桌面上。
const String _virtualOnlyLog = r'''
[2026-11-29 01:25:50.101]: Info: Result of ALL display config query:
[2026-11-29 01:25:50.102]: Info: Creating device id from EDID + instance ID: [00ffff...]
[2026-11-29 01:25:50.103]: Info: Created device id: \\?\DISPLAY#MTT1337#1&33320f0&3&UID256#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7} -> {f8eb32ab-e556-5015-b383-2f2dbbcc08b3}
[2026-11-29 01:25:50.104]: Info: Device {f8eb32ab-e556-5015-b383-2f2dbbcc08b3} (active: 1) at index 0 added to the source data list.
[2026-11-29 01:25:50.105]: Info: Currently available display devices:
[2026-11-29 01:25:50.106]: Info: 	Device index: 0
[2026-11-29 01:25:50.107]: Info: 	VDD by MTT
''';

/// 用户自装 Sunshine 踩坑日志片段：output_name 指向虚拟屏后串流失败。
const String _brokenLog = r'''
[2026-11-28 22:14:02.310]: Info: Applying configuration to the display device.
[2026-11-28 22:14:02.320]: Info: Available display devices:
[2026-11-28 22:14:02.320]: Info: 	DISPLAY NAME: \\.\DISPLAY1
[2026-11-28 22:14:02.320]: Info: 	DISPLAY NAME: NOT AVAILABLE
[2026-11-28 22:14:02.360]: Info: Using client-specified display: \\.\DISPLAY29
[2026-11-28 22:14:02.400]: Error: DuplicateOutput() test failed [0x80070005]
[2026-11-28 22:14:02.500]: Error: No displays were found after reenumeration!
[2026-11-28 22:14:02.600]: Error: Failed to create display for: \\.\DISPLAY29
''';

const String _physicalPath =
    r'\\?\DISPLAY#VSC1B45#5&16ed8452&0&UID4357#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}';
const String _virtualPath =
    r'\\?\DISPLAY#MTT1337#1&33320f0&3&UID256#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}';

PobrDisplayDescriptor _display({
  required String adapter,
  required String device,
  required String name,
  int width = 2560,
  int height = 1440,
  bool primary = false,
  bool attached = true,
}) {
  return PobrDisplayDescriptor(
    adapterName: adapter,
    monitorDeviceId: device,
    monitorName: name,
    adapterDescription: 'NVIDIA GeForce RTX 5070',
    width: width,
    height: height,
    refreshHz: 240,
    primary: primary,
    attached: attached,
  );
}

void main() {
  group('parseSunshineDeviceIds', () {
    test('解析真实日志里的设备路径与 Sunshine GUID', () {
      final Map<String, String> ids = parseSunshineDeviceIds(_virtualOnlyLog);
      expect(ids.length, 1);
      expect(
        ids[normalizeMonitorDeviceId(_virtualPath)],
        '{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}',
      );
    });

    test('normalizeMonitorDeviceId 统一斜杠与大小写', () {
      // 同一路径的两种写法：Sunshine 日志与 Windows API 都给反斜杠形态，
      // 这里验证大小写与正斜杠会被拉平，前缀本身保留。
      expect(
        normalizeMonitorDeviceId(r'\\?\DISPLAY#VSC1B45#5&16ed8452&0&UID4357'),
        normalizeMonitorDeviceId('//?/display#vsc1b45#5&16ed8452&0&uid4357'),
      );
    });

    test('sunshineDeviceIdFor 拿不到时返回 null', () {
      final Map<String, String> ids = parseSunshineDeviceIds(_virtualOnlyLog);
      expect(sunshineDeviceIdFor(_physicalPath, ids), isNull);
      expect(
        sunshineDeviceIdFor(_virtualPath, ids),
        '{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}',
      );
      expect(sunshineDeviceIdFor('', ids), isNull);
    });
  });

  group('selectPrimaryDisplay', () {
    test('主显示器 + 虚拟副屏时选物理主屏', () {
      final PobrDisplayDescriptor physical = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
        primary: true,
      );
      final PobrDisplayDescriptor virtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
      );
      expect(
        selectPrimaryDisplay(<PobrDisplayDescriptor>[virtual, physical]),
        same(physical),
      );
    });

    test('虚拟屏也标了 primary 时优先物理屏', () {
      final PobrDisplayDescriptor physical = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
        primary: true,
      );
      final PobrDisplayDescriptor virtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
        primary: true,
      );
      expect(
        selectPrimaryDisplay(<PobrDisplayDescriptor>[virtual, physical]),
        same(physical),
      );
    });

    test('没有 primary 标记时选第一个非虚拟屏', () {
      final PobrDisplayDescriptor virtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
      );
      final PobrDisplayDescriptor physical = _display(
        adapter: r'\\.\DISPLAY2',
        device: _physicalPath,
        name: 'VX24G81-2K',
      );
      expect(
        selectPrimaryDisplay(<PobrDisplayDescriptor>[virtual, physical]),
        same(physical),
      );
    });

    test('只有虚拟屏时退回它并标记 looksVirtual', () {
      final PobrDisplayDescriptor virtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
        primary: true,
      );
      final PobrDisplayDescriptor? picked = selectPrimaryDisplay(
        <PobrDisplayDescriptor>[virtual],
      );
      expect(picked, same(virtual));
      expect(picked!.looksVirtual, isTrue);
    });

    test('空列表返回 null；未接桌面的排后面', () {
      expect(selectPrimaryDisplay(const <PobrDisplayDescriptor>[]), isNull);
      final PobrDisplayDescriptor detached = _display(
        adapter: r'\\.\DISPLAY3',
        device: _physicalPath,
        name: 'VX24G81-2K',
        attached: false,
        primary: true,
      );
      final PobrDisplayDescriptor attachedVirtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
        attached: true,
      );
      expect(
        selectPrimaryDisplay(<PobrDisplayDescriptor>[
          detached,
          attachedVirtual,
        ]),
        same(attachedVirtual),
      );
    });
  });

  group('excludedDisplays', () {
    test('列出非主显示器与虚拟屏', () {
      final PobrDisplayDescriptor physical = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
        primary: true,
      );
      final PobrDisplayDescriptor virtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
      );
      final List<PobrDisplayDescriptor> excluded = excludedDisplays(
        <PobrDisplayDescriptor>[physical, virtual],
        physical,
      );
      expect(excluded.length, 1);
      expect(excluded.single, same(virtual));
    });
  });

  group('conf 读写', () {
    const String conf =
        'min_log_level = verbose\n'
        'port = 49989\n'
        'display_device_prep = ensure_active\n'
        'output_name = {f8eb32ab-e556-5015-b383-2f2dbbcc08b3}\n'
        'resolutions = [1920x1080,1280x720]\n';

    test('读已有 key', () {
      expect(readSunshineConfValue(conf, 'port'), '49989');
      expect(
        readSunshineConfValue(conf, 'display_device_prep'),
        'ensure_active',
      );
      expect(readSunshineConfValue(conf, 'not_there'), isNull);
    });

    test('原位替换 key 且保留其它行', () {
      final String next = writeSunshineConfValue(
        conf,
        'display_device_prep',
        'ensure_only_display',
      );
      expect(
        readSunshineConfValue(next, 'display_device_prep'),
        'ensure_only_display',
      );
      expect(readSunshineConfValue(next, 'port'), '49989');
      expect(next.contains('resolutions = [1920x1080,1280x720]'), isTrue);
      expect(next.trim().split('\n').length, conf.trim().split('\n').length);
    });

    test('没有该 key 时追加到末尾并保留末尾换行', () {
      final String next = writeSunshineConfValue(
        'port = 49989\n',
        'output_name',
        '{aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee}',
      );
      expect(
        readSunshineConfValue(next, 'output_name'),
        '{aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee}',
      );
      expect(next.endsWith('\n'), isTrue);
    });

    test('value 传 null 删除该行', () {
      final String next = writeSunshineConfValue(
        conf,
        'display_device_prep',
        null,
      );
      expect(readSunshineConfValue(next, 'display_device_prep'), isNull);
      expect(readSunshineConfValue(next, 'port'), '49989');
    });
  });

  group('planSunshineDisplayPolicy', () {
    test('主显示器在日志里有 GUID 时写 prep 与 output_name', () {
      final PobrDisplayDescriptor physical = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
        primary: true,
      );
      const String log =
          'Created device id: $_physicalPath -> {11111111-2222-3333-4444-555555555555}\n';
      final SunshineDisplayPlan plan = planSunshineDisplayPolicy(
        confText: 'port = 49989\n',
        displays: <PobrDisplayDescriptor>[physical],
        sunshineLogText: log,
      );
      expect(plan.changed, isTrue);
      expect(plan.primary, same(physical));
      expect(plan.outputName, '{11111111-2222-3333-4444-555555555555}');
      expect(
        readSunshineConfValue(plan.confText, 'display_device_prep'),
        'ensure_only_display',
      );
      expect(
        readSunshineConfValue(plan.confText, 'output_name'),
        '{11111111-2222-3333-4444-555555555555}',
      );
      expect(readSunshineConfValue(plan.confText, 'port'), '49989');
    });

    test('日志里还没有主显示器时不覆盖原有 output_name', () {
      final PobrDisplayDescriptor physical = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
        primary: true,
      );
      const String conf =
          'port = 49989\noutput_name = {f8eb32ab-e556-5015-b383-2f2dbbcc08b3}\n';
      final SunshineDisplayPlan plan = planSunshineDisplayPolicy(
        confText: conf,
        displays: <PobrDisplayDescriptor>[physical],
        sunshineLogText: _virtualOnlyLog,
      );
      expect(plan.outputName, isNull);
      expect(
        readSunshineConfValue(plan.confText, 'output_name'),
        '{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}',
      );
      expect(
        readSunshineConfValue(plan.confText, 'display_device_prep'),
        'ensure_only_display',
      );
      expect(plan.notes.any((String n) => n.contains('output_name')), isTrue);
    });

    test('没有显示器时保留 output_name 不动并给说明', () {
      const String conf = 'port = 49989\ndisplay_device_prep = ensure_active\n';
      final SunshineDisplayPlan plan = planSunshineDisplayPolicy(
        confText: conf,
        displays: const <PobrDisplayDescriptor>[],
        sunshineLogText: '',
      );
      expect(plan.primary, isNull);
      expect(plan.outputName, isNull);
      // display_device_prep 仍会被改成 ensure_only_display（策略本身要求）。
      expect(
        readSunshineConfValue(plan.confText, 'display_device_prep'),
        'ensure_only_display',
      );
      expect(plan.notes.any((String n) => n.contains('没有枚举到')), isTrue);
    });

    test('主显示器是虚拟屏时给出告警', () {
      final PobrDisplayDescriptor virtual = _display(
        adapter: r'\\.\DISPLAY29',
        device: _virtualPath,
        name: 'VDD by MTT',
        primary: true,
      );
      final SunshineDisplayPlan plan = planSunshineDisplayPolicy(
        confText: '',
        displays: <PobrDisplayDescriptor>[virtual],
        sunshineLogText: _virtualOnlyLog,
      );
      expect(plan.primary!.looksVirtual, isTrue);
      expect(plan.notes.any((String n) => n.contains('虚拟显示器')), isTrue);
    });
  });

  group('auditSunshineLog', () {
    test('干净日志：只选了一个物理显示器', () {
      const String log =
          'Created device id: $_physicalPath -> {11111111-2222-3333-4444-555555555555}\n'
          'Device {11111111-2222-3333-4444-555555555555} (active: 1) at index 0 added to the source data list.\n';
      final SunshineLogAudit audit = auditSunshineLog(log);
      expect(audit.selectedDevices, <String>[
        '{11111111-2222-3333-4444-555555555555}',
      ]);
      expect(audit.errors, isEmpty);
      expect(audit.hasKnownDisplayErrors, isFalse);
      expect(audit.usesSingleDisplay, isTrue);
    });

    test('踩坑日志：DuplicateOutput / 重枚举失败 / 客户端指定显示器都被抓出来', () {
      final SunshineLogAudit audit = auditSunshineLog(_brokenLog);
      expect(audit.duplicateOutputErrors, 1);
      expect(audit.noDisplaysAfterReenumeration, 1);
      expect(audit.hasKnownDisplayErrors, isTrue);
      expect(audit.errors.length, greaterThanOrEqualTo(3));
      expect(audit.warnings.length, 1);
      expect(audit.usesSingleDisplay, isFalse);
      expect(audit.summary.contains('errors='), isTrue);
    });

    test('两个显示器都进源列表时不算单显示器', () {
      const String log =
          'Device {11111111-2222-3333-4444-555555555555} (active: 1) at index 0 added to the source data list.\n'
          'Device {aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee} (active: 1) at index 1 added to the source data list.\n';
      final SunshineLogAudit audit = auditSunshineLog(log);
      expect(audit.selectedDevices.length, 2);
      expect(audit.usesSingleDisplay, isFalse);
    });

    test('空日志不误判', () {
      final SunshineLogAudit audit = auditSunshineLog('');
      expect(audit.deviceIds, isEmpty);
      expect(audit.selectedDevices, isEmpty);
      expect(audit.usesSingleDisplay, isFalse);
    });
  });

  group('readTextTail', () {
    test('只读文件末尾，且允许截断在半个字符上', () {
      final Directory dir = Directory.systemTemp.createTempSync('pobr-tail');
      addTearDown(() => dir.deleteSync(recursive: true));
      final File file = File('${dir.path}/sunshine.log');
      final String head = 'x'.padRight(4096, 'x');
      file.writeAsStringSync('$head\nTAIL-MARKER\n');
      final String tail = readTextTail(file, maxBytes: 64);
      expect(tail.contains('TAIL-MARKER'), isTrue);
      expect(tail.length, lessThanOrEqualTo(64));
      expect(readTextTail(File('${dir.path}/missing.log')), '');
    });
  });

  group('PobrDisplayDescriptor', () {
    test('比例与横竖屏判断', () {
      final PobrDisplayDescriptor landscape = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
      );
      expect(landscape.aspectRatio, closeTo(2560 / 1440, 1e-9));
      expect(landscape.isLandscape, isTrue);
      final PobrDisplayDescriptor portrait = _display(
        adapter: r'\\.\DISPLAY2',
        device: _physicalPath,
        name: 'P',
        width: 1080,
        height: 1920,
      );
      expect(portrait.isLandscape, isFalse);
    });

    test('toJson / fromJson 往返', () {
      final PobrDisplayDescriptor display = _display(
        adapter: r'\\.\DISPLAY1',
        device: _physicalPath,
        name: 'VX24G81-2K',
        primary: true,
      );
      final PobrDisplayDescriptor back = PobrDisplayDescriptor.fromJson(
        display.toJson(),
      );
      expect(back.adapterName, display.adapterName);
      expect(back.monitorDeviceId, display.monitorDeviceId);
      expect(back.width, display.width);
      expect(back.primary, isTrue);
      expect(back.label, display.label);
    });
  });

  group('SunshineLogAudit 显示能力', () {
    test('识别非服务模式禁用显示器切换，同时确认只用一块屏', () {
      const String log = r'''
[2026-11-29 12:01:58.030]: Info: Display device configuration is disabled. Reverting any active display device configuration.
[2026-11-29 12:01:58.036]: Info: Device {7f617638-ff4b-5c98-8227-12d79d7d9dd0} (active: 1) at index 0 added to the source data list.
[2026-11-29 12:01:58.274]: Info: Desktop resolution [2560x1440]
''';
      final SunshineLogAudit audit = auditSunshineLog(log);
      expect(audit.prepDisabled, isTrue);
      expect(audit.usesSingleDisplay, isTrue);
      expect(audit.hasKnownDisplayErrors, isFalse);
      expect(audit.summary.contains('displayPrep=disabled'), isTrue);
    });

    test('普通日志不误报显示能力被禁用', () {
      final SunshineLogAudit audit = auditSunshineLog(_virtualOnlyLog);
      expect(audit.prepDisabled, isFalse);
      expect(audit.summary.contains('displayPrep=disabled'), isFalse);
    });
  });

  group('Sunshine hostname 分辨率标记（主控端读回被控端尺寸）', () {
    test('生成与解析标记', () {
      expect(sunshineDisplayHostnameTag(2560, 1440), '-POBR-2560x1440');
      final tag = parseSunshineHostnameTag('POBCOMP-POBR-2560x1440');
      expect(tag, isNotNull);
      expect(tag!.width, 2560);
      expect(tag.height, 1440);
      expect(parseSunshineHostnameTag('POBCOMP-POBR-1440x2560')!.height, 2560);
    });

    test('重复应用不叠加标记，空名字用 PobR 兜底', () {
      final String once = applySunshineHostnameTag('POBCOMP', 2560, 1440);
      expect(once, 'POBCOMP-POBR-2560x1440');
      final String twice = applySunshineHostnameTag(once, 1440, 2560);
      expect(twice, 'POBCOMP-POBR-1440x2560');
      expect(parseSunshineHostnameTag(twice)!.width, 1440);
      expect(
        applySunshineHostnameTag('   ', 1920, 1080),
        'PobR-POBR-1920x1080',
      );
    });

    test('无标记与明显无效的尺寸返回 null', () {
      expect(parseSunshineHostnameTag('POBCOMP'), isNull);
      expect(parseSunshineHostnameTag(''), isNull);
      expect(parseSunshineHostnameTag('-POBR-12x12'), isNull);
      expect(parseSunshineHostnameTag('-POBR-99999x99999'), isNull);
      expect(parseSunshineHostnameTag('POBCOMP-POBR-2560x1440-extra'), isNull);
    });

    test('conf 往返后仍能解析出被控端尺寸', () {
      const String conf =
          'port = 49989\ndisplay_device_prep = ensure_only_display\n';
      final String updated = writeSunshineConfValue(
        conf,
        'sunshine_name',
        applySunshineHostnameTag('POBCOMP', 1440, 2560),
      );
      expect(
        readSunshineConfValue(updated, 'sunshine_name'),
        'POBCOMP-POBR-1440x2560',
      );
      expect(readSunshineConfValue(updated, 'port'), '49989');
      expect(
        readSunshineConfValue(updated, 'display_device_prep'),
        'ensure_only_display',
      );
      final tag = parseSunshineHostnameTag(
        readSunshineConfValue(updated, 'sunshine_name')!,
      );
      expect(tag!.width, 1440);
      expect(tag.height, 2560);
    });

    test('applyHostnameTag 写入 conf 且保留其它键（Windows）', () {
      if (!displaysSupported) {
        return;
      }
      final Directory dir = Directory.systemTemp.createTempSync(
        'pobr_hostname_',
      );
      try {
        final String sep = Platform.pathSeparator;
        final File exe = File(dir.path + sep + 'sunshine.exe')
          ..writeAsStringSync('');
        final Directory configDir = Directory(dir.path + sep + 'config')
          ..createSync();
        final File conf = File(configDir.path + sep + 'sunshine.conf')
          ..writeAsStringSync('port = 49989\nsunshine_name = POBCOMP\n');
        final SunshineDisplayPolicyFile policy = SunshineDisplayPolicyFile(
          executablePath: exe.path,
        );
        final String? base = policy.applyHostnameTag(width: 2560, height: 1440);
        expect(base, 'POBCOMP');
        final String text = conf.readAsStringSync();
        expect(
          readSunshineConfValue(text, 'sunshine_name'),
          'POBCOMP-POBR-2560x1440',
        );
        expect(readSunshineConfValue(text, 'port'), '49989');
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('没有 sunshine_name 时用 hostname 键作基础名（Windows）', () {
      if (!displaysSupported) {
        return;
      }
      final Directory dir = Directory.systemTemp.createTempSync(
        'pobr_hostname2_',
      );
      try {
        final String sep = Platform.pathSeparator;
        final File exe = File(dir.path + sep + 'sunshine.exe')
          ..writeAsStringSync('');
        final Directory configDir = Directory(dir.path + sep + 'config')
          ..createSync();
        final File conf = File(configDir.path + sep + 'sunshine.conf')
          ..writeAsStringSync('hostname = OLDHOST\n');
        final SunshineDisplayPolicyFile policy = SunshineDisplayPolicyFile(
          executablePath: exe.path,
        );
        final String? base = policy.applyHostnameTag(width: 1080, height: 1920);
        expect(base, 'OLDHOST');
        final String text = conf.readAsStringSync();
        expect(
          readSunshineConfValue(text, 'sunshine_name'),
          'OLDHOST-POBR-1080x1920',
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    });
  });
}
