import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';
import 'package:pob_remote_c/sunshine_supervisor.dart';

void main() {
  group('Sunshine 自启', () {
    test('找不到 sunshine.exe 时返回可读的失败原因而不是抛异常', () async {
      final SunshineSupervisor supervisor = SunshineSupervisor(
        executableCandidates: const <String>[],
        probe: () async => false,
      );
      final result = await supervisor.ensureRunning();
      expect(result.ok, isFalse);
      expect(result.alreadyRunning, isFalse);
      expect(result.message, contains('sunshine.exe'));
    });

    test('已在运行时直接复用，并带上已保存的门户账号', () async {
      final MemorySettingsPersistence store = MemorySettingsPersistence(
        <String, Object?>{
          'sunshineUsername': 'pobr',
          'sunshinePassword': 'secret-pass',
        },
      );
      final SunshineSupervisor supervisor = SunshineSupervisor(
        persistence: store,
        executableCandidates: const <String>[],
        probe: () async => true,
      );
      final result = await supervisor.ensureRunning();
      expect(result.ok, isTrue);
      expect(result.alreadyRunning, isTrue);
      expect(result.username, 'pobr');
      expect(result.password, 'secret-pass');
      expect(result.hasPortalCredential, isTrue);
    });

    test('没有保存密码时不返回凭据，但不会抛异常', () async {
      final SunshineSupervisor supervisor = SunshineSupervisor(
        executableCandidates: const <String>[],
        probe: () async => true,
      );
      final result = await supervisor.ensureRunning();
      expect(result.ok, isTrue);
      expect(result.hasPortalCredential, isFalse);
    });
  });
}