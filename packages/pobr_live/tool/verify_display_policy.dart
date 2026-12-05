// 开发期验证工具：输出拼接保持直白，关闭插值风格提示。
// ignore_for_file: prefer_interpolation_to_compose_strings
import 'dart:io';

// 直接引用实现文件：pobr_live 的桶文件会拉进 Flutter 依赖，纯 dart VM 跑不起来。
import 'package:pobr_live/src/display_target.dart';

/// 独立验证 G9 显示策略：枚举本机显示器、生成计划、看是否正确写入 Sunshine 配置。
///
/// 用法：
///   dart run tool/verify_display_policy.dart `/sunshine.exe 路径` [--apply|--inspect]
///
/// 默认只读检查（--inspect）；--apply 才会把 display_device_prep / output_name
/// 写进该副本的 config/sunshine.conf。
Future<void> main(List<String> args) async {
  final executable = args.isNotEmpty
      ? args.first
      : r'E:\POBR\_e2e\sunshine_g9\sunshine.exe';
  final apply = args.contains('--apply');
  final displays = queryLocalDisplays();
  stdout.writeln('=== 本机显示器（EnumDisplayDevicesW） ===');
  if (displays.isEmpty) {
    stdout.writeln('（未枚举到显示器，非 Windows 或接口不可用）');
  }
  for (final display in displays) {
    stdout.writeln(
      '- label=' + display.label +
          ' adapter=' + display.adapterName +
          ' size=' + display.width.toString() + 'x' + display.height.toString() +
          ' primary=' + display.primary.toString() +
          ' attached=' + display.attached.toString() +
          ' virtual=' + display.looksVirtual.toString(),
    );
    stdout.writeln('  deviceId=' + display.monitorDeviceId);
    stdout.writeln('  monitor=' + display.monitorName + ' adapterDesc=' + display.adapterDescription);
  }
  final primary = selectPrimaryDisplay(displays);
  stdout.writeln('主显示器: ' + (primary == null ? '（无）' : primary.label));
  stdout.writeln('应排除: ' + excludedDisplays(displays, primary).map((d) => d.label).join(', '));

  final policy = SunshineDisplayPolicyFile(executablePath: executable);
  stdout.writeln('conf: ' + policy.confFile.path + ' log: ' + policy.logFile.path);
  final SunshineDisplayReport report =
      apply ? policy.apply() : policy.inspect();
  stdout.writeln('=== 报告（' + (apply ? 'apply' : 'inspect') + '）===');
  stdout.writeln(report.summary);
  if (report.plan != null) {
    stdout.writeln('changed=' + report.plan!.changed.toString() +
        ' prep=' + report.plan!.prep.value +
        ' outputName=' + (report.plan!.outputName ?? '（保持原值）'));
    for (final note in report.plan!.notes) {
      stdout.writeln('note: ' + note);
    }
  }
  final audit = report.audit;
  if (audit != null) {
    stdout.writeln('=== 日志审计 ===');
    stdout.writeln('usesSingleDisplay=' + audit.usesSingleDisplay.toString() +
        ' knownErrors=' + audit.hasKnownDisplayErrors.toString());
    stdout.writeln('selectedDevices=' + audit.selectedDevices.join(','));
    for (final e in audit.errors) {
      stdout.writeln('error: ' + e);
    }
    for (final w in audit.warnings) {
      stdout.writeln('warning: ' + w);
    }
  }
  if (policy.confFile.existsSync()) {
    stdout.writeln('=== conf 现状 ===');
    for (final line in policy.confFile.readAsLinesSync()) {
      stdout.writeln(line);
    }
  }
  exitCode = 0;
}
