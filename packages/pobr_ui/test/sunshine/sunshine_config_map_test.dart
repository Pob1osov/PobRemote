
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:pobr_ui/pobr_ui.dart';

SunshineConfigDraft _draftFrom(Map<String, dynamic> map) =>
    SunshineConfigDraft.fromConfig(SunshineConfig.fromSunshineMap(map));

void main() {
  group('草稿：默认值打底与整体覆盖写', () {
    test('服务端没返回的键会用官方默认值补满', () {
      final SunshineConfigDraft draft =
          _draftFrom(<String, dynamic>{'locale': 'zh'});
      final Map<String, String> defaults = SunshineConfig.defaults().toSunshineMap();
      expect(draft.valueOf('locale'), 'zh');
      for (final String key in defaults.keys) {
        if (key == 'locale') continue;
        expect(draft.valueOf(key), defaults[key], reason: key);
      }
    });

    test('默认配置没有改动时 hasChanges 为 false', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      expect(draft.hasChanges, isFalse);
      expect(draft.changedKeys, isEmpty);
      expect(draft.validate(), isEmpty);
    });

    test('未知键原样保留并在保存时写回', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{
        'future_knob': 'abc',
        'locale': 'zh',
      });
      expect(draft.preservedExtraCount, 1);
      expect(draft.preservedExtra['future_knob'], 'abc');
      final SunshineConfig saved = draft.toConfig();
      expect(saved.extra['future_knob'], 'abc');
      expect(saved.toSunshineMap()['locale'], 'zh');
    });

    test('toConfig 往返保持服务端值', () {
      final SunshineConfig config = SunshineConfig.fromSunshineMap(<String, dynamic>{
        'qp': '20',
        'system_tray': 'enabled',
        'hevc_mode': '2',
        'max_stream_resolution': '1920x1080',
      });
      final SunshineConfig again = SunshineConfigDraft.fromConfig(config).toConfig();
      expect(again.qp, 20);
      expect(again.systemTray, isTrue);
      expect(again.hevcMode?.wire, '2');
      expect(again.maxStreamResolution, '1920x1080');
    });

    test('保存的配置带上版本与平台信息', () {
      final SunshineConfigDraft draft = SunshineConfigDraft.fromConfig(
        SunshineConfig.fromSunshineMap(<String, dynamic>{
          'version': '2025.1',
          'platform': 'windows',
          'qp': '20',
        }),
      );
      expect(draft.version, '2025.1');
      expect(draft.platform, 'windows');
    });
  });

  group('字段写入与即时校验', () {
    test('整数写入与格式错误', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setValue('qp', '20');
      expect(draft.valueOf('qp'), '20');
      expect(draft.errorOf('qp'), isNull);
      draft.setValue('qp', 'abc');
      expect(draft.errorOf('qp'), isNotNull);
      expect(draft.errorOf('qp')!.contains('整数'), isTrue);
      expect(draft.hasFieldErrors, isTrue);
      expect(draft.valueOf('qp'), '20');
      expect(draft.validate(), isNotEmpty);
    });

    test('数字越界交给 validate 拦下', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setValue('qp', '70');
      expect(draft.errorOf('qp'), isNull);
      final List<String> issues = draft.validate();
      expect(issues.any((String issue) => issue.contains('qp')), isTrue);
    });

    test('布尔与枚举按 wire 值写入', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setBool('system_tray', true);
      expect(draft.valueOf('system_tray'), 'enabled');
      expect(draft.boolValue('system_tray'), isTrue);
      draft.setChoice('hevc_mode', '3');
      expect(draft.valueOf('hevc_mode'), '3');
      expect(draft.errorOf('hevc_mode'), isNull);
      draft.setChoice('hevc_mode', '9');
      expect(draft.errorOf('hevc_mode'), isNotNull);
      expect(draft.valueOf('hevc_mode'), '3');
    });

    test('枚举未知值只有在与服务端一致时才允许保留', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{
        'nvenc_preset': '9',
      });
      expect(draft.choiceValue('nvenc_preset'), '9');
      draft.setChoice('nvenc_preset', '9');
      expect(draft.errorOf('nvenc_preset'), isNull);
      draft.setChoice('nvenc_preset', '8');
      expect(draft.errorOf('nvenc_preset'), isNotNull);
    });

    test('枚举字段与服务端当前值一致时不报错，未知取值才拒绝', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{
        'hevc_mode': '1',
      });
      draft.setChoice('hevc_mode', '1');
      expect(draft.errorOf('hevc_mode'), isNull);
      draft.setChoice('hevc_mode', '2');
      expect(draft.errorOf('hevc_mode'), isNull);
      draft.setChoice('hevc_mode', '7');
      expect(draft.errorOf('hevc_mode'), isNotNull);
      expect(draft.errorOf('hevc_mode')!, contains('不支持取值'));
      expect(draft.valueOf('hevc_mode'), '2');
    });

    test('keybindings 必须是偶数个扫描码', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setValue('keybindings', '[0x10,0xA0]');
      expect(draft.errorOf('keybindings'), isNull);
      expect(draft.valueOf('keybindings'), '[0x10,0xA0]');
      draft.setValue('keybindings', '[0x10,0xA0,0x11]');
      expect(draft.errorOf('keybindings'), contains('偶数'));
    });

    test('小数显示去掉多余的 .0', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setValue('minimum_fps_target', '60');
      expect(draft.displayValue('minimum_fps_target'), '60');
      draft.setValue('minimum_fps_target', '59.5');
      expect(draft.displayValue('minimum_fps_target'), '59.5');
    });

    test('清空某个键 = 不再回写该键（交给服务端默认值）', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{
        'sunshine_name': '我的主机',
      });
      draft.setValue('sunshine_name', '');
      expect(draft.valueOf('sunshine_name'), isNull);
      expect(draft.isModified('sunshine_name'), isTrue);
      expect(
        draft.toConfig().toSunshineMap().containsKey('sunshine_name'),
        isFalse,
      );
    });

    test('准备命令用结构化列表读写', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setPrepCommands('global_prep_cmd', <GlobalPrepCmd>[
        GlobalPrepCmd(doCommand: 'a', undoCommand: 'b', elevated: true),
      ]);
      final List<GlobalPrepCmd> again = draft.prepCommands('global_prep_cmd');
      expect(again.length, 1);
      expect(again.first.doCommand, 'a');
      expect(again.first.undoCommand, 'b');
      expect(again.first.elevated, isTrue);
      expect(draft.toConfig().globalPrepCmd?.length, 1);
      draft.setPrepCommands('global_prep_cmd', <GlobalPrepCmd>[]);
      expect(draft.prepCommands('global_prep_cmd'), isEmpty);
    });

    test('JSON 字段只接受对象', () {
      final SunshineConfigDraft draft =
          SunshineConfigDraft.fromConfig(SunshineConfig.defaults());
      draft.setValue('dd_mode_remapping', '{"mixed":true}');
      expect(draft.errorOf('dd_mode_remapping'), isNull);
      expect(draft.valueOf('dd_mode_remapping')!.contains('mixed'), isTrue);
      draft.setValue('dd_mode_remapping', '[1,2]');
      expect(draft.errorOf('dd_mode_remapping'), isNotNull);
    });

    test('枚举选项列表首项是未设置，并带上服务端当前值', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{
        'hevc_mode': '2',
      });
      final List<String> wires = draft.choiceWires('hevc_mode');
      expect(wires.first, '');
      expect(wires.contains('2'), isTrue);
      expect(wires.contains('0'), isTrue);
      expect(draft.choiceLabel('hevc_mode', ''), '（未设置）');
      expect(draft.choiceLabel('hevc_mode', '9'), contains('未知值'));
      expect(draft.choiceLabel('hevc_mode', '2').isNotEmpty, isTrue);
    });
  });

  group('改动追踪与放弃修改', () {
    test('changedKeys 按 schema 顺序，discardChanges 复原并递增 revision', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{'qp': '20'});
      expect(draft.hasChanges, isFalse);
      final int before = draft.revision;
      draft.setValue('qp', '30');
      draft.setChoice('locale', 'zh');
      expect(draft.changedKeys, <String>['locale', 'qp']);
      expect(draft.hasChanges, isTrue);
      draft.discardChanges();
      expect(draft.hasChanges, isFalse);
      expect(draft.valueOf('qp'), '20');
      expect(draft.revision, before + 1);
    });

    test('服务端值优先级高于默认值', () {
      final SunshineConfigDraft draft = _draftFrom(<String, dynamic>{
        'sunshine_name': '客厅主机',
        'system_tray': 'enabled',
      });
      expect(draft.valueOf('sunshine_name'), '客厅主机');
      expect(draft.baselineOf('sunshine_name'), '客厅主机');
      expect(draft.boolValue('system_tray'), isTrue);
    });
  });
}
