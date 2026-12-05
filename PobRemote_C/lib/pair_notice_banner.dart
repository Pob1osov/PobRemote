import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 顶部浮层提示条：把 [LiveServices] 的失败原因直接显示给用户。
///
/// pobr_ui 的配对对话框没有错误回调，配对失败时 PairHandle.completed 不会结束，
/// 所以失败信息统一写进 LiveServices.lastError，由这里覆盖在页面上方展示：
/// 10 秒后自动收起，也可以点「关闭」。
class PairNoticeBanner extends StatefulWidget {
  const PairNoticeBanner({
    super.key,
    required this.services,
    required this.child,
  });

  final LiveServices services;
  final Widget child;

  @override
  State<PairNoticeBanner> createState() => _PairNoticeBannerState();
}

class _PairNoticeBannerState extends State<PairNoticeBanner> {
  static const Duration _visibleFor = Duration(seconds: 10);

  String? _message;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.services.lastError.addListener(_onErrorChanged);
    final String? current = widget.services.lastError.value;
    if (current != null && current.trim().isNotEmpty) {
      _message = current;
      _timer = Timer(_visibleFor, _autoHide);
    }
  }

  @override
  void dispose() {
    widget.services.lastError.removeListener(_onErrorChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _onErrorChanged() {
    final String? message = widget.services.lastError.value;
    if (message == null || message.trim().isEmpty) return;
    _timer?.cancel();
    setState(() {
      _message = message;
    });
    _timer = Timer(_visibleFor, _autoHide);
  }

  void _autoHide() {
    if (!mounted) return;
    setState(() {
      _message = null;
    });
  }

  void _dismiss() {
    _timer?.cancel();
    setState(() {
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final String? message = _message;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (message != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    key: const ValueKey<String>('live-pair-notice'),
                    padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                    decoration: BoxDecoration(
                      color: palette.isDark
                          ? const Color(0xFF3A1D1B)
                          : const Color(0xFFFDECEA),
                      borderRadius: BorderRadius.circular(pobrRadiusMd.radius),
                      border: Border.all(
                        color: PobrColors.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: HandDrawnIcon(
                            PobrGlyph.disconnect,
                            size: 16,
                            color: PobrColors.danger,
                            strokeWidth: 2.2,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            message,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                              color: palette.text,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _dismiss,
                          style: TextButton.styleFrom(
                            foregroundColor: PobrColors.danger,
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('关闭'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}