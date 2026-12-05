import 'package:material_ui/material_ui.dart';

import '../liquid_glass.dart';
import '../services.dart';
import '../smooth_rrect.dart';
import '../theme.dart';
import '../widgets.dart';
import 'mobile_peer_gateway.dart';

/// 输入访问码的小浮层。返回 null 表示用户取消。
Future<MobilePeerAuth?> showMobilePeerAuthDialog(
  BuildContext context, {
  required PobrDevice device,
  MobilePeerAuth? initial,
  String? errorText,
}) async {
  final MobilePeerAuth? result = await showDialog<MobilePeerAuth>(
    context: context,
    barrierColor: const Color(0x8C061214),
    builder: (BuildContext dialogContext) {
      return _MobilePeerAuthDialog(
        device: device,
        initial: initial,
        errorText: errorText,
      );
    },
  );
  return result;
}

class _MobilePeerAuthDialog extends StatefulWidget {
  const _MobilePeerAuthDialog({
    required this.device,
    required this.initial,
    required this.errorText,
  });

  final PobrDevice device;
  final MobilePeerAuth? initial;
  final String? errorText;

  @override
  State<_MobilePeerAuthDialog> createState() => _MobilePeerAuthDialogState();
}

class _MobilePeerAuthDialogState extends State<_MobilePeerAuthDialog> {
  late final TextEditingController _token = TextEditingController(
    text: widget.initial?.token ?? '',
  );
  late final TextEditingController _port = TextEditingController(
    text: (widget.initial?.port ?? kMobilePeerDefaultPort).toString(),
  );
  String? _error;

  @override
  void dispose() {
    _token.dispose();
    _port.dispose();
    super.dispose();
  }

  void _submit() {
    final String token = _token.text.trim();
    if (token.isEmpty) {
      setState(() => _error = '请输入 6 位访问码');
      return;
    }
    final int port = int.tryParse(_port.text.trim()) ?? kMobilePeerDefaultPort;
    Navigator.of(
      context,
    ).pop(MobilePeerAuth(host: widget.device.host, port: port, token: token));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0x00000000),
      elevation: 0,
      child: LiquidGlass(
        width: 344,
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        borderRadius: pobrRadiusXl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              '连接被控端服务',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.device.name + ' · ' + widget.device.host,
              style: TextStyle(
                fontSize: 12,
                color: PobrPalette.of(context).muted,
              ),
            ),
            const SizedBox(height: 16),
            PobrTextField(
              controller: _token,
              label: '访问码',
              hint: '6 位访问码，在被控端「设置 → 被控服务」查看',
              autofocus: true,
              maxLength: 12,
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 10),
            PobrTextField(
              controller: _port,
              label: '端口',
              hint: kMobilePeerDefaultPort.toString(),
              keyboardType: TextInputType.number,
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  color: PobrPalette.of(context).danger,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: GlassButton(
                    label: '取消',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: '连接',
                    height: 48,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
