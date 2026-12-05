
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:pobr_ui/pobr_ui.dart';

void main() {
  group('把异常翻译成中文提示', () {
    test('尚未设置门户账号', () {
      final String text = describeSunshineError(
        SunshineNotConfiguredException('重定向到 /welcome'),
      );
      expect(text, contains('还没有设置门户账号'));
      expect(text, contains('47990'));
    });

    test('用户名或密码错误', () {
      final String text = describeSunshineError(
        SunshineAuthException('鉴权失败', statusCode: 401),
      );
      expect(text, contains('用户名或密码不正确'));
    });

    test('来源 IP 不被允许（403）', () {
      final String text = describeSunshineError(
        SunshineAuthException('鉴权失败', statusCode: 403),
      );
      expect(text, contains('只允许本机访问'));
    });

    test('配置校验失败会列出全部问题', () {
      final String text = describeSunshineError(
        SunshineValidationException(<String>['qp 超范围', 'port 太小']),
      );
      expect(text, contains('配置校验未通过'));
      expect(text, contains('qp 超范围'));
      expect(text, contains('port 太小'));
      expect(text, contains('；'));
    });

    test('校验问题为空时给通用提示', () {
      expect(
        describeSunshineError(SunshineValidationException(<String>[])),
        '配置校验未通过，请检查输入。',
      );
    });

    test('网络层失败提示检查端口', () {
      final String text = describeSunshineError(
        SunshineNetworkException('连接被拒绝'),
      );
      expect(text, contains('连不上 Sunshine 门户'));
      expect(text, contains('47990'));
    });

    test('服务端 API 错误优先展示原始 error', () {
      expect(
        describeSunshineError(
          SunshineApiException('接口失败', statusCode: 400, error: 'invalid pin'),
        ),
        'Sunshine 返回错误：invalid pin',
      );
      expect(
        describeSunshineError(SunshineApiException('接口失败')),
        'Sunshine 返回错误：接口失败',
      );
    });

    test('普通 Sunshine 异常直接用它的中文 message', () {
      expect(
        describeSunshineError(SunshineException('重启超时')),
        '重启超时',
      );
      expect(
        describeSunshineError(SunshineException('')),
        'Sunshine 操作失败。',
      );
    });

    test('格式错误与未知异常兜底', () {
      expect(
        describeSunshineError(const FormatException('bad json')),
        contains('数据格式不正确'),
      );
      expect(
        describeSunshineError(StateError('boom')),
        contains('操作失败'),
      );
    });
  });

  group('错误分类', () {
    test('鉴权类与网络类可以区分', () {
      expect(sunshineErrorIsAuth(SunshineAuthException('x')), isTrue);
      expect(
        sunshineErrorIsAuth(SunshineNotConfiguredException('x')),
        isTrue,
      );
      expect(sunshineErrorIsAuth(SunshineNetworkException('x')), isFalse);
      expect(sunshineErrorIsOffline(SunshineNetworkException('x')), isTrue);
      expect(sunshineErrorIsOffline(SunshineAuthException('x')), isFalse);
    });

    test('连接状态的中文描述', () {
      expect(describeSunshinePhase(true, false), '已连接 Sunshine 门户');
      expect(describeSunshinePhase(false, true), '正在连接 Sunshine 门户…');
      expect(describeSunshinePhase(false, false), '尚未连接 Sunshine 门户');
    });
  });
}
