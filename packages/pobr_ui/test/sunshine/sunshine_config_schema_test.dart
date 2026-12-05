
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 官方历史版本留下、当前版本不再生效的键。
const List<String> _legacyKeys = <String>[
  'resolutions',
  'fps',
  'display_device_prep',
  'usb_forwarding_enabled',
  'setup_wizard_completed',
  'widget_token_configured',
];

void main() {
  group('Sunshine 配置分组结构', () {
    test('共 14 个分组、108 个配置键，键名不重复', () {
      expect(sunshineConfigGroups.length, 14);
      expect(sunshineAllFields.length, 108);
      expect(sunshineConfigKeys.length, 108);
      final Set<String> seen = <String>{};
      for (final String key in sunshineConfigKeys) {
        expect(seen.add(key), isTrue, reason: '配置键重复：$key');
      }
    });

    test('分组 id 与标题都不重复，且每组都有字段', () {
      final Set<String> ids = <String>{};
      final Set<String> titles = <String>{};
      for (final SunshineConfigGroup group in sunshineConfigGroups) {
        expect(ids.add(group.id), isTrue, reason: '分组 id 重复：${group.id}');
        expect(titles.add(group.title), isTrue, reason: '分组标题重复：${group.title}');
        expect(group.fields, isNotEmpty, reason: '分组没有字段：${group.id}');
        expect(group.description.trim(), isNotEmpty, reason: group.id);
      }
    });

    test('每个键都有中文标签与中文说明', () {
      final RegExp cjk = RegExp('[\\u4e00-\\u9fa5]');
      for (final SunshineFieldSpec field in sunshineAllFields) {
        expect(field.label.trim(), isNotEmpty, reason: field.key);
        expect(cjk.hasMatch(field.label), isTrue, reason: '标签不是中文：${field.key}');
        expect(field.description.trim(), isNotEmpty, reason: field.key);
        expect(cjk.hasMatch(field.description), isTrue, reason: '说明不是中文：${field.key}');
        if (field.deprecated) {
          expect(
            field.description.contains(sunshineLegacyNotice),
            isTrue,
            reason: '旧版键的说明没有标注不生效：${field.key}',
          );
        }
      }
    });

    test('枚举字段的选项非空且 wire 值唯一', () {
      int choiceCount = 0;
      for (final SunshineFieldSpec field in sunshineAllFields) {
        if (field.kind != SunshineFieldKind.choice) continue;
        choiceCount++;
        expect(field.options, isNotEmpty, reason: '枚举字段没有选项：${field.key}');
        final Set<String> wires = <String>{};
        for (final ConfigEnum option in field.options) {
          expect(wires.add(option.wire), isTrue, reason: 'wire 值重复：${field.key}');
          expect(option.label.trim(), isNotEmpty, reason: '选项缺少中文标签：${field.key}');
        }
        expect(
          field.optionForWire(field.options.first.wire),
          isNotNull,
          reason: '按 wire 值找不到选项：${field.key}',
        );
      }
      expect(choiceCount, greaterThan(20));
    });

    test('数值字段的取值范围有效', () {
      for (final SunshineFieldSpec field in sunshineAllFields) {
        if (field.kind != SunshineFieldKind.integer &&
            field.kind != SunshineFieldKind.decimal) {
          continue;
        }
        if (field.min != null && field.max != null) {
          expect(field.min! < field.max!, isTrue, reason: '范围颠倒：${field.key}');
        }
      }
    });

    test('旧版遗留分组：6 个键都标记为不生效', () {
      final SunshineConfigGroup legacy = sunshineConfigGroups
          .firstWhere((SunshineConfigGroup group) => group.id == 'legacy');
      expect(legacy.fields.length, _legacyKeys.length);
      expect(
        legacy.fields.map((SunshineFieldSpec field) => field.key).toList(),
        unorderedEquals(_legacyKeys),
      );
      final List<String> deprecated = sunshineAllFields
          .where((SunshineFieldSpec field) => field.deprecated)
          .map((SunshineFieldSpec field) => field.key)
          .toList();
      expect(deprecated, unorderedEquals(_legacyKeys));
      expect(sunshineLegacyNotice, contains('不生效'));
    });

    test('按键反查字段与分组', () {
      for (final SunshineFieldSpec field in sunshineAllFields) {
        expect(identical(sunshineFieldByKey(field.key), field), isTrue);
        expect(sunshineGroupByKey(field.key), isNotNull, reason: field.key);
      }
      expect(sunshineFieldByKey('不存在的键'), isNull);
      expect(sunshineGroupByKey('不存在的键'), isNull);
    });

    test('覆盖 SunshineConfig 默认值里的全部键', () {
      final Map<String, String> defaults = SunshineConfig.defaults().toSunshineMap();
      final Set<String> schemaKeys = sunshineConfigKeys.toSet();
      final List<String> unknown = defaults.keys
          .where((String key) => !schemaKeys.contains(key))
          .toList();
      expect(unknown, isEmpty, reason: '这些默认键没有界面入口：${unknown.join('、')}');
      // Sunshine 的默认配置只写出 81 个键（空字符串默认值会被 toSunshineMap 省略），
      // 其余 27 个键同样要能在界面上写入，因此改为逐键做写回验证。
      final SunshineConfigDraft draft = SunshineConfigDraft.fromConfig(
        SunshineConfig.fromSunshineMap(<String, dynamic>{}),
      );
      for (final SunshineFieldSpec field in sunshineAllFields) {
        draft.setValue(field.key, draft.displayValue(field.key));
        expect(
          draft.errorOf(field.key),
          isNull,
          reason: '字段无法按当前取值写回：${field.key}',
        );
      }
      expect(draft.toConfig().toSunshineMap(), isA<Map<String, String>>());
    });
  });
}

