import 'dart:async';
import 'dart:ffi' hide Size;
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_control_drawer.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_hide_policy.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_hud.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_input_mode.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_keyboard_overlay.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_layout.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_operation_guide.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_shortcuts.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_stats_badge.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_tool_rail.dart';
import 'package:pobr_ui/src/pages/stream_ui/stream_virtual_mouse.dart';

import '../hand_drawn_icons.dart';
import '../scope.dart';
import '../services.dart';
import '../stream_geometry.dart';
import '../stream_orientation.dart';
import '../theme.dart';

/// 串流页：渲染主控画面，并把鼠标、触摸、滚轮与键盘事件转发给被控端。
class StreamPage extends StatefulWidget {
  const StreamPage({super.key, required this.device});

  final PobrDevice device;

  @override
  State<StreamPage> createState() => _StreamPageState();
}

class _StreamPageState extends State<StreamPage> {
  bool _started = false;
  bool _disconnecting = false;
  bool _hasFrame = false;
  int _activeMouseButton = 1;

  // ---------- 控制层：UU 远控页版式（零顶栏 / 左 HUD / 右工具轨 / 右抽屉 / 键盘浮层） ----------

  /// 控制层显示策略；默认跟随 UU「按键映射启用时隐藏」。
  StreamControlVisibility _visibility = StreamControlVisibility.duringMapping;

  /// 「全局隐藏」时是否已被用户唤回；常驻与按键映射策略不看这个值。
  bool _revealed = false;
  bool _controlsOpen = false;
  bool _keyboardOpen = false;
  bool _guideOpen = false;

  /// 输入语义与只读模式（对应原版的屏幕触控 / 鼠标指针 / 平板触控 / 虚拟鼠标）。
  StreamInputMode _inputMode = StreamInputMode.mouse;
  bool _watchOnly = false;
  bool _muted = false;

  /// 当前传输链路是否支持多点触控（平板触控模式）。
  /// 由输入通道自己声明：Sunshine 链路查被控端 featureFlags，CrossDesk 恒为 false。
  bool get _multiTouchAvailable {
    final PobrInputSink? sink = _inputSink;
    return sink != null && sink.supportsMultiTouch;
  }

  /// 系统返回先断流，再放行路由。
  bool _allowPop = false;
  bool _backDisconnecting = false;

  /// 「显示桌面 / 显示所有窗口」这类一键快捷操作的结果提示。
  String? _shortcutNotice;

  /// 会话计时（HUD 第一行）与提示自动消失用。
  Duration _sessionElapsed = Duration.zero;
  Timer? _sessionTimer;
  Timer? _noticeTimer;

  /// 抽屉里的「显示」参数：分辨率跟随被控端、帧率 60、码率上限 20 Mbps。
  String _resolution = 'follow';
  String _frameRate = '60';
  double _bitrateLimitMbps = 20;

  StreamLaunch? _launch;
  StreamStats? _stats;
  Object? _error;

  PobrFrameSource? _frameSource;
  ValueListenable<StreamStats>? _liveStats;
  ValueListenable<ui.Size?>? _videoSize;
  final FocusNode _focusNode = FocusNode(debugLabel: 'pobr-stream-input');

  /// 没有帧源时给界面用的占位通知器。
  static final ValueNotifier<ui.Image?> _noFrame = ValueNotifier<ui.Image?>(
    null,
  );

  // ---------- 画面几何与方向（G10 / G11 / G12） ----------

  /// 最近一次布局得到的 viewport（控件实际可用区域）。
  Size _viewport = Size.zero;

  /// 最近一帧的像素尺寸，也就是被控端画面分辨率。
  Size _frameSize = Size.zero;

  /// 本会话的方向决策；用户点过「旋转屏幕」后始终保留，重连不再重算。
  StreamOrientationDecision? _orientation;

  /// 用户手势缩放与平移（双指缩放画面，单指仍按画面矩形操作）。
  double _viewScale = 1.0;
  Offset _viewPan = Offset.zero;
  bool _zooming = false;
  double _gestureStartScale = 1.0;
  Offset _gestureStartPan = Offset.zero;

  /// 当前按下的触摸点数量：>=2 视为双指手势，不向被控端发鼠标事件。
  int _touchPointers = 0;
  bool _buttonDown = false;

  /// 长按转右键（仅「鼠标指针」模式）。
  Timer? _longPressTimer;
  Offset? _primaryDownLocal;
  bool _longPressRight = false;

  /// 双指手势只锁定一次：避免同一轮手势在缩放与滚动之间抖动。
  _TwoFingerGesture _twoFingerGesture = _TwoFingerGesture.none;
  double _gestureTravel = 0;
  Offset _gestureFocalDelta = Offset.zero;
  double _scrollRemainder = 0;
  double _gestureMaxScaleDelta = 0;

  // ---------- 平板触控（多点触控） ----------

  /// 已下发的触点：pointerId -> 是否仍在屏幕上。
  final Map<int, bool> _activeTouches = <int, bool>{};

  /// 平板触控模式下双指只做触控，不再当缩放/滚动手势。
  bool get _tabletTouchActive =>
      _inputMode == StreamInputMode.tablet && _multiTouchAvailable;

  // ---------- 虚拟鼠标 ----------

  /// 虚拟鼠标浮条的左键 / 右键是否按住。
  bool _virtualLeft = false;
  bool _virtualRight = false;

  /// 虚拟鼠标的指针位置（归一化 0..1），初始在画面正中。
  double _cursorU = 0.5;
  double _cursorV = 0.5;

  /// 进程内记住每个被控端的「旋转屏幕」设置（G12）。
  final StreamOrientationStore _orientationStore =
      StreamOrientationStore.instance;

  /// Windows 主控窗口按被控端比例定向；其它平台无操作。
  final _StreamWindowShape _windowShape = _StreamWindowShape();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindFrameSource();
    if (!_started) {
      _started = true;
      _startSessionTimer();
      unawaited(_enterStreamShell());
      unawaited(_connect());
    }
  }

  /// 进入串流页先收系统栏并暂用横屏。首帧到达后会按被控端真实比例
  /// 重新决定横/竖屏，避免“连接中/失败”阶段沿用首页的竖屏布局。
  Future<void> _enterStreamShell() async {
    if (!Platform.isAndroid) return;
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } catch (error) {
      debugPrint('进入串流全屏失败: $error');
    }
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _noticeTimer?.cancel();
    _longPressTimer?.cancel();
    _liveStats?.removeListener(_onLiveStats);
    _frameSource?.frame.removeListener(_onFrame);
    _videoSize?.removeListener(_onVideoSize);
    _releaseActiveButton();
    _releaseAllTouches();
    _restorePlatformOrientation();
    _focusNode.dispose();
    super.dispose();
  }

  /// 连接完成后帧源才会出现，所以每次依赖变化都重新绑定。
  void _bindFrameSource() {
    final PobrFrameSource? source = PobrScope.servicesOf(context).frameSource;
    if (identical(source, _frameSource)) return;
    _liveStats?.removeListener(_onLiveStats);
    _frameSource?.frame.removeListener(_onFrame);
    _videoSize?.removeListener(_onVideoSize);
    _frameSource = source;
    _liveStats = source?.liveStats;
    _videoSize = source?.videoSize;
    _liveStats?.addListener(_onLiveStats);
    source?.frame.addListener(_onFrame);
    _videoSize?.addListener(_onVideoSize);
    if (source != null) {
      _onFrame();
      _onVideoSize();
    }
  }

  /// Surface 纹理没有 ui.Image，但会单独上报真实宽高。
  void _onVideoSize() {
    final ui.Size? size = _videoSize?.value;
    if (size == null || size.width <= 0 || size.height <= 0) return;
    if (size == _frameSize && _hasFrame) return;
    _frameSize = size;
    _maybeResolveOrientation(size);
    if (!mounted) {
      _hasFrame = true;
      return;
    }
    setState(() => _hasFrame = true);
  }

  void _onFrame() {
    final ui.Image? image = _frameSource?.frame.value;
    final bool hasFrame = image != null;
    final Size frameSize = image == null
        ? _frameSize
        : Size(image.width.toDouble(), image.height.toDouble());
    final bool sizeChanged = frameSize != _frameSize;
    if (hasFrame == _hasFrame && !sizeChanged) return;
    if (!mounted) {
      _hasFrame = hasFrame;
      _frameSize = frameSize;
      return;
    }
    _frameSize = frameSize;
    // 第一次拿到画面就知道被控端真实分辨率：按宽高比选横竖屏，
    // 但同一被控端在本进程内点过「旋转屏幕」时优先跟随该设置（G11/G12）。
    _maybeResolveOrientation(frameSize);
    setState(() => _hasFrame = hasFrame);
  }

  /// 决定并应用当前会话的显示方向。
  ///
  /// 已经由用户手动旋转过（store 里有设置）时只更新远程像素尺寸，不重算方向；
  /// 被控端分辨率发生变化（例如被控端自己换分辨率）且用户没手动指定时才重新推导。
  void _maybeResolveOrientation(Size frameSize) {
    if (frameSize.width <= 0 || frameSize.height <= 0) return;
    final StreamOrientationMode? preference = _orientationStore.settingFor(
      widget.device.id,
    );
    final StreamOrientationDecision? current = _orientation;
    final double newAspect = frameSize.width / frameSize.height;
    final bool sameAspect =
        current != null &&
        current.remotePixels.width > 0 &&
        current.remotePixels.height > 0 &&
        (current.aspectRatio - newAspect).abs() < 0.02;
    if (current != null && (sameAspect || preference != null)) {
      _orientation = current.copyWith(remotePixels: frameSize);
      return;
    }
    final StreamOrientationDecision decision = decideStreamOrientation(
      remotePixels: frameSize,
      preference: preference,
    );
    _orientation = decision;
    unawaited(_applyPlatformOrientation(decision));
  }

  void _onLiveStats() {
    final StreamStats? stats = _liveStats?.value;
    if (stats == null || !mounted) return;
    setState(() => _stats = stats);
  }

  /// 会话计时：HUD 第一行「会话计时」，每秒刷新一次（UU 实测重进从 00:00:00 起）。
  void _startSessionTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) return;
      setState(() => _sessionElapsed += const Duration(seconds: 1));
    });
  }

  /// 「全局隐藏」策略下把控制层叫回来；常驻与按键映射策略不需要唤回。
  void _revealControls() {
    if (_visibility.shows(revealed: _revealed)) return;
    setState(() {
      _revealed = true;
      _controlsOpen = false;
      _keyboardOpen = false;
    });
  }

  void _showShortcutNotice(String message) {
    _noticeTimer?.cancel();
    setState(() => _shortcutNotice = message);
    _noticeTimer = Timer(const Duration(milliseconds: 2600), () {
      if (!mounted) return;
      setState(() => _shortcutNotice = null);
    });
  }

  void _onVisibilityChanged(StreamControlVisibility value) {
    setState(() {
      _visibility = value;
      _revealed = value.shows(revealed: false);
      if (value == StreamControlVisibility.global) {
        _controlsOpen = false;
        _keyboardOpen = false;
      }
    });
  }

  void _onInputModeChanged(StreamInputMode value) {
    setState(() {
      _inputMode = value;
      // 虚拟鼠标模式自己在浮条里管理左右键，切模式时先松开旧按键。
      if (value != StreamInputMode.virtualMouse) {
        _virtualLeft = false;
        _virtualRight = false;
      }
    });
    _cancelLongPress();
    _releaseActiveButton();
    if (streamInputModeNeedsMultiTouch(value) && !_multiTouchAvailable) {
      _showShortcutNotice(
        '$kStreamMultiTouchUnavailable本会话继续以单点指针操作。',
      );
      return;
    }
    _showShortcutNotice(streamInputModeNotice(value));
  }

  void _onWatchOnlyChanged(bool value) {
    if (value) {
      _cancelLongPress();
      _releaseActiveButton();
      _releaseAllTouches();
      _onVirtualButton(1, false);
      _onVirtualButton(3, false);
    }
    setState(() => _watchOnly = value);
    _showShortcutNotice(value ? '已开启仅观看，触控与键盘输入已暂停' : '已退出仅观看，输入已恢复');
  }

  /// 静音只对实现了 [PobrAudioControl] 的会话生效（CrossDesk）；否则如实提示。
  Future<void> _onMutedChanged(bool value) async {
    final PobrServices? services = PobrScope.servicesOf(context);
    final Object? candidate = services;
    final PobrAudioControl? audio = candidate is PobrAudioControl
        ? candidate
        : null;
    if (audio == null) {
      _showShortcutNotice('当前连接方式不支持远端声音');
      return;
    }
    setState(() => _muted = value);
    try {
      await audio.setMuted(value);
      _showShortcutNotice(value ? '远端声音已静音' : '远端声音已开启');
    } catch (error) {
      debugPrint('切换静音失败: $error');
      _showShortcutNotice('静音切换失败');
    }
  }

  void _openGuide() {
    setState(() {
      _guideOpen = true;
      _controlsOpen = false;
      _keyboardOpen = false;
    });
  }

  void _closeGuide() => setState(() => _guideOpen = false);

  void _onScaleChanged(double percent) {
    setState(() {
      _viewScale = (percent / 100)
          .clamp(kStreamMinScale, kStreamMaxScale)
          .toDouble();
      _viewPan = Offset.zero;
    });
  }

  /// 右侧工具轨：前两项开关面板，后两项走真实输入通道发系统快捷操作。
  void _onRailAction(StreamToolRailAction action) {
    if (action == StreamToolRailAction.controls) {
      setState(() {
        _keyboardOpen = false;
        _controlsOpen = !_controlsOpen;
      });
      return;
    }
    if (action == StreamToolRailAction.keyboard) {
      setState(() {
        _controlsOpen = false;
        _keyboardOpen = !_keyboardOpen;
      });
      _focusNode.requestFocus();
      return;
    }
    if (action == StreamToolRailAction.showDesktop) {
      _sendShortcut('显示桌面', 0x44);
      return;
    }
    _sendShortcut('显示所有窗口', 0x09);
  }

  /// Win + 虚拟键；没有输入通道时如实降级成提示，不静默。
  void _sendShortcut(String label, int virtualKey) {
    const int winModifier = 0x08;
    final PobrInputSink? sink = _inputSink;
    if (_watchOnly) {
      _showShortcutNotice('$label：仅观看模式下不发送输入');
      return;
    }
    if (sink == null) {
      _showShortcutNotice('$label：当前会话没有输入通道');
      return;
    }
    sink.key(virtualKey, true, winModifier);
    sink.key(virtualKey, false, winModifier);
    _showShortcutNotice('$label：已发送给被控端');
  }

  void _sendVirtualKeyTap(int keyCode, int modifiers) {
    if (_watchOnly) {
      _showShortcutNotice('仅观看模式下不发送键盘输入');
      return;
    }
    final PobrInputSink? sink = _inputSink;
    if (sink == null) {
      _showShortcutNotice('当前会话没有键盘输入通道');
      return;
    }
    sink.key(keyCode, true, modifiers);
    sink.key(keyCode, false, modifiers);
  }

  void _sendText(String value) {
    if (value.isEmpty) return;
    if (_watchOnly) {
      _showShortcutNotice('仅观看模式下不发送文本输入');
      return;
    }
    final PobrInputSink? sink = _inputSink;
    if (sink == null) {
      _showShortcutNotice('当前会话没有文本输入通道');
      return;
    }
    sink.text(value);
  }

  void _sendShortcutCombo(String combo) {
    final StreamKeyStroke? stroke = streamShortcutFor(combo);
    if (stroke == null) {
      _showShortcutNotice('$combo：尚未支持');
      return;
    }
    _sendVirtualKeyTap(stroke.keyCode, stroke.modifiers);
    _showShortcutNotice('$combo：已发送给被控端');
  }

  PobrInputSink? get _inputSink => PobrScope.servicesOf(context).inputSink;

  Future<void> _connect() async {
    final PobrServices services = PobrScope.servicesOf(context);
    try {
      // appId 只是偏好：真实实现会在被控端应用列表里做兜底匹配。
      final StreamLaunch launch = await services.connect(
        widget.device.host,
        widget.device.port,
        appId: 1,
        password: widget.device.password,
        transport: widget.device.transport,
      );
      if (!mounted) return;
      _bindFrameSource();
      setState(() => _launch = launch);
      _focusNode.requestFocus();
      try {
        final StreamStats stats = await services.stats();
        if (mounted) setState(() => _stats = stats);
      } catch (error) {
        debugPrint('读取串流统计失败: $error');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  Future<void> _disconnect() async {
    if (_disconnecting) return;
    setState(() {
      _disconnecting = true;
      _guideOpen = false;
      _keyboardOpen = false;
      _controlsOpen = false;
    });
    _cancelLongPress();
    _releaseActiveButton();
    _releaseAllTouches();
    _onVirtualButton(1, false);
    _onVirtualButton(3, false);
    try {
      await PobrScope.servicesOf(context).disconnect();
    } catch (error) {
      debugPrint('断开连接失败: $error');
    }
    if (!mounted) return;
    await _popAfterDisconnect();
  }

  Future<void> _popAfterDisconnect() async {
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  /// Android 返回键与 Windows Alt+Left 都走这里：先关闭临时层，再断流退出。
  Future<void> _onSystemBack() async {
    if (_backDisconnecting) return;
    if (_guideOpen) {
      _closeGuide();
      return;
    }
    if (_keyboardOpen) {
      setState(() => _keyboardOpen = false);
      return;
    }
    if (_controlsOpen) {
      setState(() => _controlsOpen = false);
      return;
    }
    _backDisconnecting = true;
    await _disconnect();
    _backDisconnecting = false;
  }

  // ---------- 输入转发 ----------

  /// Flutter 的 PointerEvent.buttons 位掩码（与 gestures 常量一致）。
  static const int _primaryButton = 0x01;
  static const int _secondaryButton = 0x02;
  static const int _middleButton = 0x04;
  static const int _backButton = 0x08;
  static const int _forwardButton = 0x10;

  int _buttonFor(int buttons) {
    if (buttons & _primaryButton != 0) return 1;
    if (buttons & _middleButton != 0) return 2;
    if (buttons & _secondaryButton != 0) return 3;
    if (buttons & _backButton != 0) return 4;
    if (buttons & _forwardButton != 0) return 5;
    return 1;
  }

  /// 画面的实际显示矩形：由 viewport、被控端像素尺寸与缩放/平移推导，
  /// 不假设画面居中或占满（G10）。
  Rect _currentImageRect(Size viewport) {
    final Size remote = _frameSize;
    if (remote.width <= 0 || remote.height <= 0) return Rect.zero;
    if (viewport.width <= 0 || viewport.height <= 0) return Rect.zero;
    return streamImageRect(viewport, remote, scale: _viewScale, pan: _viewPan);
  }

  /// 屏幕坐标 -> 被控端像素坐标；尺寸无效时返回 null。
  Offset? _remotePoint(Offset local, Size viewport) {
    final Rect rect = _currentImageRect(viewport);
    if (rect.width <= 0 || rect.height <= 0) return null;
    return mapPointerToRemote(local, viewport, rect, _frameSize);
  }

  /// 触点是否落在画面上（黑边不转发指针事件）。
  bool _isOnImage(Offset local, Size viewport) {
    final Rect rect = _currentImageRect(viewport);
    if (rect.width <= 0 || rect.height <= 0) return false;
    return isInsideImageRect(local, rect);
  }

  /// 本地坐标 -> 归一化（0..1）画面坐标；落在画面外返回 null。
  Offset? _normalizedPoint(Offset local, Size viewport) {
    final Rect rect = _currentImageRect(viewport);
    if (rect.width <= 0 || rect.height <= 0) return null;
    if (!rect.contains(local)) return null;
    return Offset(
      (local.dx - rect.left) / rect.width,
      (local.dy - rect.top) / rect.height,
    );
  }

  /// 平板触控：把一个触点事件下发给被控端。
  void _sendTouch(int eventType, int pointerId, Offset local, Size viewport) {
    final PobrInputSink? sink = _inputSink;
    if (sink == null) return;
    final Offset? unit = _normalizedPoint(local, viewport);
    if (unit == null) return;
    sink.touch(eventType, pointerId, unit.dx, unit.dy);
  }

  /// 释放所有仍在屏幕上的触点（切模式 / 断开 / 取消时调用）。
  void _releaseAllTouches() {
    if (_activeTouches.isEmpty) return;
    _inputSink?.touch(kStreamTouchCancelAll, 0, 0, 0);
    _activeTouches.clear();
  }

  /// 虚拟鼠标：把指针移到归一化坐标并同步给被控端。
  void _moveCursorTo(double u, double v) {
    _cursorU = u.clamp(0.0, 1.0);
    _cursorV = v.clamp(0.0, 1.0);
    _inputSink?.pointerMove(
      _cursorU * _frameSize.width,
      _cursorV * _frameSize.height,
      referenceWidth: _frameSize.width,
      referenceHeight: _frameSize.height,
    );
  }

  /// 虚拟鼠标浮条：左键 / 右键按下与松开（按住期间可在画面上拖动）。
  void _onVirtualButton(int button, bool pressed) {
    if (_watchOnly) return;
    final PobrInputSink? sink = _inputSink;
    if (sink == null) return;
    if (button == 1) {
      if (_virtualLeft == pressed) return;
      _virtualLeft = pressed;
    } else {
      if (_virtualRight == pressed) return;
      _virtualRight = pressed;
    }
    sink.pointerButton(button, pressed);
  }

  /// 虚拟鼠标浮条：滚轮一格。
  void _onVirtualScroll(int clicks) {
    if (_watchOnly || clicks == 0) return;
    _inputSink?.scroll(clicks);
  }

  void _handlePointerMove(PointerEvent event, Size size) {
    final PobrInputSink? sink = _inputSink;
    if (sink == null || _watchOnly) return;
    final Size viewport = size.isEmpty ? _viewport : size;
    // 平板触控：每个触点独立下发，不走鼠标通道。
    if (_tabletTouchActive && _activeTouches.containsKey(event.pointer)) {
      _sendTouch(kStreamTouchMove, event.pointer, event.localPosition, viewport);
      return;
    }
    // 虚拟鼠标：手指在画面上移动等价于移动指针，不按下任何键。
    if (_inputMode == StreamInputMode.virtualMouse) {
      final Offset? unit = _normalizedPoint(event.localPosition, viewport);
      if (unit != null) _moveCursorTo(unit.dx, unit.dy);
      return;
    }
    // 双指手势期间不向被控端发鼠标事件，避免缩放时误拖窗口。
    if (_zooming || _touchPointers > 1) return;
    final Offset? down = _primaryDownLocal;
    if (down != null && (event.localPosition - down).distance > 12) {
      _cancelLongPress();
    }
    if (!_isOnImage(event.localPosition, viewport)) return;
    final Offset? point = _remotePoint(event.localPosition, viewport);
    if (point == null) return;
    sink.pointerMove(
      point.dx,
      point.dy,
      referenceWidth: _frameSize.width,
      referenceHeight: _frameSize.height,
    );
  }

  void _handlePointerDown(PointerDownEvent event, Size size) {
    if (!_visibility.shows(revealed: _revealed)) {
      // 全局隐藏：这一下点击只负责把控制层叫回来，不向被控端注入点击。
      _revealControls();
      return;
    }
    _focusNode.requestFocus();
    final bool touch =
        event.kind == ui.PointerDeviceKind.touch ||
        event.kind == ui.PointerDeviceKind.stylus ||
        event.kind == ui.PointerDeviceKind.invertedStylus;
    final Size viewport = size.isEmpty ? _viewport : size;
    if (_tabletTouchActive && touch) {
      _activeTouches[event.pointer] = true;
      _sendTouch(kStreamTouchDown, event.pointer, event.localPosition, viewport);
      return;
    }
    if (touch) {
      _touchPointers += 1;
      if (_touchPointers > 1) {
        // 第二根手指落下：交给双指手势，先松开已按下的键。
        _cancelLongPress();
        _releaseActiveButton();
        return;
      }
    }
    if (_watchOnly) return;
    final PobrInputSink? sink = _inputSink;
    if (sink == null) return;
    if (_inputMode == StreamInputMode.virtualMouse) {
      // 虚拟鼠标：手指落下只移动指针，点击由浮条按钮负责。
      final Offset? unit = _normalizedPoint(event.localPosition, viewport);
      if (unit != null) _moveCursorTo(unit.dx, unit.dy);
      return;
    }
    if (!_isOnImage(event.localPosition, viewport)) return;
    final Offset? point = _remotePoint(event.localPosition, viewport);
    if (point == null) return;
    sink.pointerMove(
      point.dx,
      point.dy,
      referenceWidth: _frameSize.width,
      referenceHeight: _frameSize.height,
    );
    _activeMouseButton = event.kind == ui.PointerDeviceKind.mouse
        ? _buttonFor(event.buttons)
        : 1;
    _buttonDown = true;
    _longPressRight = false;
    sink.pointerButton(_activeMouseButton, true);
    if (touch &&
        _inputMode == StreamInputMode.mouse &&
        _activeMouseButton == 1) {
      _primaryDownLocal = event.localPosition;
      _longPressTimer?.cancel();
      _longPressTimer = Timer(const Duration(milliseconds: 600), () {
        _armRightClick();
      });
    }
  }

  /// 长按 600ms 后把仍按住的左键替换成右键；松开时只发送右键 up。
  void _armRightClick() {
    if (!mounted ||
        !_buttonDown ||
        _longPressRight ||
        _watchOnly ||
        _touchPointers != 1) {
      return;
    }
    if (_inputMode != StreamInputMode.mouse) return;
    final PobrInputSink? sink = _inputSink;
    if (sink == null) return;
    sink.pointerButton(_activeMouseButton, false);
    _activeMouseButton = 3;
    _buttonDown = true;
    _longPressRight = true;
    sink.pointerButton(3, true);
    _showShortcutNotice('右键模式：松开后完成右键单击');
  }

  void _cancelLongPress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _primaryDownLocal = null;
  }

  void _handlePointerUp(PointerUpEvent event) {
    _cancelLongPress();
    final Size viewport = _viewport;
    if (_tabletTouchActive && _activeTouches.remove(event.pointer) != null) {
      _sendTouch(kStreamTouchUp, event.pointer, event.localPosition, viewport);
      return;
    }
    final bool touch =
        event.kind == ui.PointerDeviceKind.touch ||
        event.kind == ui.PointerDeviceKind.stylus ||
        event.kind == ui.PointerDeviceKind.invertedStylus;
    if (touch && _touchPointers > 0) _touchPointers -= 1;
    if (_touchPointers > 0) return;
    _releaseActiveButton();
    _longPressRight = false;
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _cancelLongPress();
    if (_activeTouches.remove(event.pointer) != null) {
      _sendTouch(
        kStreamTouchCancel,
        event.pointer,
        event.localPosition,
        _viewport,
      );
    }
    _touchPointers = 0;
    _zooming = false;
    _twoFingerGesture = _TwoFingerGesture.none;
    _releaseActiveButton();
    _longPressRight = false;
  }

  void _releaseActiveButton() {
    if (!_buttonDown) return;
    _buttonDown = false;
    _inputSink?.pointerButton(_activeMouseButton, false);
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || _watchOnly) return;
    final double delta = event.scrollDelta.dy;
    if (delta == 0) return;
    _inputSink?.scroll(delta > 0 ? -1 : 1);
  }

  // ---------- 双指缩放 / 滚动与旋转（G10 / G11 / G12 / v114） ----------

  void _onScaleStart(ScaleStartDetails details) {
    if (_tabletTouchActive) return;
    if (details.pointerCount >= 2) {
      _zooming = true;
      _twoFingerGesture = _TwoFingerGesture.none;
      _gestureStartScale = _viewScale;
      _gestureStartPan = _viewPan;
      _gestureTravel = 0;
      _gestureFocalDelta = Offset.zero;
      _gestureMaxScaleDelta = 0;
      _scrollRemainder = 0;
      _cancelLongPress();
      _releaseActiveButton();
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details, Size viewport) {
    if (!_zooming) return;
    if (viewport.width <= 0 || viewport.height <= 0) return;
    if (_frameSize.width <= 0 || _frameSize.height <= 0) return;
    final Offset delta = details.focalPointDelta;
    _gestureTravel += delta.distance;
    _gestureFocalDelta += delta;
    _gestureMaxScaleDelta = _gestureMaxScaleDelta > (details.scale - 1).abs()
        ? _gestureMaxScaleDelta
        : (details.scale - 1).abs();

    if (_twoFingerGesture == _TwoFingerGesture.none) {
      if (_gestureMaxScaleDelta >= 0.035) {
        _twoFingerGesture = _TwoFingerGesture.zoom;
      } else if (_gestureTravel >= 8 &&
          _gestureFocalDelta.dy.abs() > _gestureFocalDelta.dx.abs() * 1.2) {
        _twoFingerGesture = _TwoFingerGesture.scroll;
      }
    }

    if (_twoFingerGesture == _TwoFingerGesture.scroll) {
      _scrollRemainder += delta.dy;
      const double step = 24;
      while (_scrollRemainder.abs() >= step) {
        final double direction = _scrollRemainder > 0 ? 1 : -1;
        _inputSink?.scroll(direction > 0 ? -1 : 1);
        _scrollRemainder -= direction * step;
      }
      return;
    }

    if (_twoFingerGesture != _TwoFingerGesture.zoom) return;
    final double next = nextStreamScale(_gestureStartScale, details.scale);
    final Offset nextPan = scaleStreamPanAround(
      pan: _gestureStartPan + _gestureFocalDelta,
      scale: _gestureStartScale,
      nextScale: next,
      focal: details.localFocalPoint,
      viewport: viewport,
      content: _frameSize,
    );
    setState(() {
      _viewScale = next;
      _viewPan = nextPan;
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _zooming = false;
    _twoFingerGesture = _TwoFingerGesture.none;
    _scrollRemainder = 0;
  }

  void _resetZoom() {
    if (_viewScale == 1.0 && _viewPan == Offset.zero) return;
    setState(() {
      _viewScale = 1.0;
      _viewPan = Offset.zero;
    });
  }

  String get _orientationLabel => _orientation?.label ?? '方向';

  /// 「旋转屏幕」：用户显式指定本会话的方向，写进进程内 store；
  /// 之后重连（同一进程不重启）优先跟随它，而不是按比例重算（G12）。
  void _rotateScreen() {
    final StreamOrientationDecision current =
        _orientation ??
        decideStreamOrientation(
          remotePixels: _frameSize,
          preference: _orientationStore.settingFor(widget.device.id),
        );
    final StreamOrientationDecision next = toggleStreamOrientation(current);
    _orientationStore.setFor(widget.device.id, next.mode);
    setState(() {
      _orientation = next;
      _viewScale = 1.0;
      _viewPan = Offset.zero;
    });
    unawaited(_applyPlatformOrientation(next));
  }

  int _modifiers() {
    final Set<LogicalKeyboardKey> pressed =
        HardwareKeyboard.instance.logicalKeysPressed;
    int modifiers = 0;
    if (pressed.contains(LogicalKeyboardKey.shiftLeft) ||
        pressed.contains(LogicalKeyboardKey.shiftRight)) {
      modifiers |= 0x01;
    }
    if (pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight)) {
      modifiers |= 0x02;
    }
    if (pressed.contains(LogicalKeyboardKey.altLeft) ||
        pressed.contains(LogicalKeyboardKey.altRight)) {
      modifiers |= 0x04;
    }
    if (pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight)) {
      modifiers |= 0x08;
    }
    return modifiers;
  }

  static const Map<int, int> _namedVk = <int, int>{
    0x0D: 0x0D, // enter
    0x09: 0x09, // tab
    0x08: 0x08, // backspace
    0x1B: 0x1B, // escape
    0x20: 0x20, // space
    0x2D: 0x2D, // insert
    0x2E: 0x2E, // delete
    0x24: 0x24, // home
    0x23: 0x23, // end
    0x21: 0x21, // page up
    0x22: 0x22, // page down
    0x25: 0x25, // arrow left
    0x26: 0x26, // arrow up
    0x27: 0x27, // arrow right
    0x28: 0x28, // arrow down
    0x14: 0x14, // caps lock
  };

  /// Flutter 的逻辑键 id 与 Windows 虚拟键基本同源（字母/数字为 ASCII），
  /// 这里补齐常用命名键，其余退回 ASCII 区间，完全未知的键直接丢弃。
  static int? _vkFor(LogicalKeyboardKey key) {
    final int id = key.keyId;
    final int? named = _namedVk[id];
    if (named != null) return named;
    if (id == LogicalKeyboardKey.arrowLeft.keyId) return 0x25;
    if (id == LogicalKeyboardKey.arrowUp.keyId) return 0x26;
    if (id == LogicalKeyboardKey.arrowRight.keyId) return 0x27;
    if (id == LogicalKeyboardKey.arrowDown.keyId) return 0x28;
    if (id == LogicalKeyboardKey.f1.keyId) return 0x70;
    if (id == LogicalKeyboardKey.f2.keyId) return 0x71;
    if (id == LogicalKeyboardKey.f3.keyId) return 0x72;
    if (id == LogicalKeyboardKey.f4.keyId) return 0x73;
    if (id == LogicalKeyboardKey.f5.keyId) return 0x74;
    if (id == LogicalKeyboardKey.f6.keyId) return 0x75;
    if (id == LogicalKeyboardKey.f7.keyId) return 0x76;
    if (id == LogicalKeyboardKey.f8.keyId) return 0x77;
    if (id == LogicalKeyboardKey.f9.keyId) return 0x78;
    if (id == LogicalKeyboardKey.f10.keyId) return 0x79;
    if (id == LogicalKeyboardKey.f11.keyId) return 0x7A;
    if (id == LogicalKeyboardKey.f12.keyId) return 0x7B;
    if (id >= 0x61 && id <= 0x7A) return id - 0x20;
    if (id >= 0x30 && id <= 0x39) return id;
    const Map<int, int> punctuation = <int, int>{
      0x2D: 0xBD,
      0x3D: 0xBB,
      0x5B: 0xDB,
      0x5D: 0xDD,
      0x5C: 0xDC,
      0x3B: 0xBA,
      0x27: 0xDE,
      0x2C: 0xBC,
      0x2E: 0xBE,
      0x2F: 0xBF,
      0x60: 0xC0,
    };
    return punctuation[id];
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_guideOpen) {
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.escape) {
        _closeGuide();
      }
      return KeyEventResult.handled;
    }
    if (_watchOnly) return KeyEventResult.handled;
    final PobrInputSink? sink = _inputSink;
    if (sink == null) return KeyEventResult.ignored;
    if (event is KeyUpEvent) {
      final int? code = _vkFor(event.logicalKey);
      if (code == null) return KeyEventResult.ignored;
      sink.key(code, false, _modifiers());
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      if (event.logicalKey == LogicalKeyboardKey.escape && _keyboardOpen) {
        setState(() => _keyboardOpen = false);
        _focusNode.requestFocus();
        return KeyEventResult.handled;
      }
      final int? code = _vkFor(event.logicalKey);
      if (code == null) return KeyEventResult.ignored;
      sink.key(code, true, _modifiers());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ---------- 界面 ----------

  Widget _buildSurface(Size viewport) {
    final PobrFrameSource? source = _frameSource;
    final int? textureId = source?.textureId;
    if (textureId != null) {
      if (_frameSize.width <= 0 || _frameSize.height <= 0) {
        return const _StreamSurface();
      }
      final Rect rect = streamImageRect(
        viewport,
        _frameSize,
        scale: _viewScale,
        pan: _viewPan,
      );
      if (rect.width <= 0 || rect.height <= 0) return const _StreamSurface();
      return Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fromRect(
            rect: rect,
            child: Texture(
              textureId: textureId,
              filterQuality: FilterQuality.low,
            ),
          ),
        ],
      );
    }
    return ValueListenableBuilder<ui.Image?>(
      valueListenable: source?.frame ?? _noFrame,
      builder: (BuildContext context, ui.Image? image, Widget? _) {
        if (image == null) return const _StreamSurface();
        if (image.width <= 0 || image.height <= 0) {
          return const _StreamSurface();
        }
        final Size remote = Size(
          image.width.toDouble(),
          image.height.toDouble(),
        );
        final Rect rect = streamImageRect(
          viewport,
          remote,
          scale: _viewScale,
          pan: _viewPan,
        );
        if (rect.width <= 0 || rect.height <= 0) {
          return const _StreamSurface();
        }
        // RawImage 用 BoxFit.fill 精确铺满计算出来的矩形，
        // 保证看到的画面与指针映射用的是同一个矩形。
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fromRect(
              rect: rect,
              child: RawImage(
                image: image,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.low,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) unawaited(_onSystemBack());
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF04090A),
        body: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final Size viewSize = constraints.biggest;
            // 键盘浮层打开时把画面等比压到上方（不是覆盖），指针映射用同一个压缩后的 viewport。
            final Size surfaceViewport = streamSurfaceViewport(
              viewSize,
              keyboardOpen: _keyboardOpen,
            );
            // 记录实际画面 viewport 供指针换算使用，避免键盘态误用整屏尺寸。
            _viewport = surfaceViewport;
            final double railWidth = streamToolRailWidthFor(viewSize.width);
            final double hudWidth = streamHudWidthFor(viewSize.width);
            final double drawerRightGap = streamDrawerRightGapFor(
              viewSize.width,
            );
            // HUD 与 UU 原版一致：键盘态仍在画面条带左侧常驻（限高截断）；
            // 工具轨 / 抽屉 / 吞吐徽标在键盘态让位给键盘浮层。
            final bool showHud = _visibility.shows(revealed: _revealed);
            final bool showControls = showHud && !_keyboardOpen;
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    key: const ValueKey<String>('stream-surface-area'),
                    width: surfaceViewport.width,
                    height: surfaceViewport.height,
                    child: Focus(
                      focusNode: _focusNode,
                      autofocus: true,
                      onKeyEvent: _onKey,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onScaleStart: _onScaleStart,
                        onScaleUpdate: (ScaleUpdateDetails details) =>
                            _onScaleUpdate(details, surfaceViewport),
                        onScaleEnd: _onScaleEnd,
                        onDoubleTap: _resetZoom,
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerHover: (PointerHoverEvent event) =>
                              _handlePointerMove(event, surfaceViewport),
                          onPointerMove: (PointerMoveEvent event) =>
                              _handlePointerMove(event, surfaceViewport),
                          onPointerDown: (PointerDownEvent event) =>
                              _handlePointerDown(event, surfaceViewport),
                          onPointerUp: _handlePointerUp,
                          onPointerCancel: _handlePointerCancel,
                          onPointerSignal: _handlePointerSignal,
                          child: _buildSurface(surfaceViewport),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: showHud ? hudWidth : 0,
                  top: 0,
                  right: showControls ? railWidth : 0,
                  height: surfaceViewport.height,
                  child: IgnorePointer(
                    ignoring: _hasFrame,
                    child: Center(child: _buildStatus()),
                  ),
                ),
                if (showHud)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: _keyboardOpen ? null : 0,
                    height: _keyboardOpen ? surfaceViewport.height : null,
                    child: StreamHud(
                      width: hudWidth,
                      height: _keyboardOpen ? surfaceViewport.height : null,
                      data: StreamHudData(
                        sessionElapsed: _sessionElapsed,
                        fps: _stats?.fps,
                        latencyMs: _stats?.latencyMs,
                        bitrateMbps: _stats?.bitrateMbps,
                      ),
                    ),
                  ),
                if (showControls)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: StreamToolRail(
                      width: railWidth,
                      controlsOpen: _controlsOpen,
                      keyboardOpen: _keyboardOpen,
                      onAction: _onRailAction,
                    ),
                  ),
                if (_inputMode == StreamInputMode.virtualMouse && _hasFrame)
                  Positioned.fill(
                    child: StreamVirtualMouse(
                      cursorU: _cursorU,
                      cursorV: _cursorV,
                      imageRect: _currentImageRect(surfaceViewport),
                      leftDown: _virtualLeft,
                      rightDown: _virtualRight,
                      onLeftChanged: (bool down) =>
                          _onVirtualButton(1, down),
                      onRightChanged: (bool down) =>
                          _onVirtualButton(3, down),
                      onScroll: _onVirtualScroll,
                    ),
                  ),
                if (showControls)
                  Positioned(
                    right: drawerRightGap,
                    bottom: kStreamStatsBadgeBottomGap,
                    child: StreamStatsBadge(bitrateMbps: _stats?.bitrateMbps),
                  ),
                if (showControls && _controlsOpen)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: drawerRightGap,
                    child: StreamControlDrawer(
                      width: streamDrawerWidth(viewSize.width),
                      visibility: _visibility,
                      onVisibilityChanged: _onVisibilityChanged,
                      resolution: _resolution,
                      onResolutionChanged: (String value) =>
                          setState(() => _resolution = value),
                      frameRate: _frameRate,
                      onFrameRateChanged: (String value) =>
                          setState(() => _frameRate = value),
                      bitrateMbps: _bitrateLimitMbps,
                      onBitrateChanged: (double value) =>
                          setState(() => _bitrateLimitMbps = value),
                      scalePercent: _viewScale * 100,
                      onScaleChanged: _onScaleChanged,
                      onResetScale: _resetZoom,
                      orientationLabel: _orientationLabel,
                      inputMode: _inputMode,
                      onInputModeChanged: _onInputModeChanged,
                      watchOnly: _watchOnly,
                      onWatchOnlyChanged: _onWatchOnlyChanged,
                      muted: _muted,
                      onMutedChanged: _onMutedChanged,
                      latencyMs: _stats?.latencyMs,
                      multiTouchAvailable: _multiTouchAvailable,
                      onGuide: _openGuide,
                      onRotate: _rotateScreen,
                      onExit: _disconnect,
                      onClose: () => setState(() => _controlsOpen = false),
                    ),
                  ),
                if (_keyboardOpen)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: streamKeyboardRegionHeight(viewSize.height),
                    child: StreamKeyboardOverlay(
                      onClose: () => setState(() => _keyboardOpen = false),
                      onText: _sendText,
                      onKeyTap: _sendVirtualKeyTap,
                      onShortcut: _sendShortcutCombo,
                    ),
                  ),
                if (_shortcutNotice != null)
                  Positioned(
                    left: 24,
                    right: drawerRightGap,
                    bottom: 92,
                    child: LensNotification(
                      title: _shortcutNotice!,
                      onDismiss: () => setState(() => _shortcutNotice = null),
                    ),
                  ),
                if (_guideOpen)
                  Positioned.fill(
                    child: StreamOperationGuide(onClose: _closeGuide),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 串流尺寸文案；宽或高为 0 表示串流请求跟随被控端主显示器分辨率（G9/G11）。
  String _launchSizeLabel(StreamLaunch launch) {
    if (launch.width <= 0 || launch.height <= 0) {
      return '跟随被控端分辨率';
    }
    return launch.width.toString() + ' × ' + launch.height.toString();
  }

  Widget _buildStatus() {
    if (_hasFrame) return const SizedBox.shrink();

    if (_error != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const HandDrawnIcon(
            PobrGlyph.disconnect,
            size: 56,
            color: Color(0xFFFF8E86),
            strokeWidth: 2.4,
          ),
          const SizedBox(height: 18),
          const Text(
            '连接失败',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFFF2F7F8),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              _error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: Color(0x99F2F7F8),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '在右侧工具轨「操作」→「退出远控」返回设备列表',
            style: TextStyle(fontSize: 12, color: Color(0x66F2F7F8)),
          ),
        ],
      );
    }

    if (_launch == null) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              valueColor: AlwaysStoppedAnimation<Color>(PobrColors.primary),
            ),
          ),
          SizedBox(height: 22),
          Text(
            '正在连接…',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.6,
              color: Color(0xCCF2F7F8),
            ),
          ),
        ],
      );
    }

    final StreamLaunch launch = _launch!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0x66F2F7F8)),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          '已连接，等待画面…',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: Color(0xCCF2F7F8),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _launchSizeLabel(launch) + ' · ' + launch.fps.toString() + ' Hz',
          style: const TextStyle(
            fontSize: 12,
            height: 1.4,
            color: Color(0x66F2F7F8),
          ),
        ),
      ],
    );
  }

  // ---------- 平台方向：Android 锁屏幕方向，Windows 调整窗口比例 ----------

  /// 按方向决策切换平台表现（G11）。
  ///
  /// Android 用 SystemChrome 锁定横/竖屏；Windows 把主控窗口调成
  /// 与被控端一致的比例，这样横屏被控端是横窗口、竖屏被控端是竖窗口。
  Future<void> _applyPlatformOrientation(
    StreamOrientationDecision decision,
  ) async {
    debugPrint('串流方向: ' + decision.description);
    if (Platform.isAndroid) {
      try {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        await SystemChrome.setPreferredOrientations(
          decision.landscape
              ? const <DeviceOrientation>[
                  DeviceOrientation.landscapeLeft,
                  DeviceOrientation.landscapeRight,
                ]
              : const <DeviceOrientation>[DeviceOrientation.portraitUp],
        );
      } catch (error) {
        debugPrint('设置屏幕方向失败: ' + error.toString());
      }
      return;
    }
    if (Platform.isWindows) {
      _windowShape.apply(decision);
    }
  }

  /// 离开串流页时恢复平台默认表现。
  void _restorePlatformOrientation() {
    if (Platform.isAndroid) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      unawaited(
        SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
          DeviceOrientation.portraitUp,
        ]),
      );
      return;
    }
    if (Platform.isWindows) {
      _windowShape.restore();
    }
  }
}

enum _TwoFingerGesture { none, zoom, scroll }

class _StreamSurface extends StatelessWidget {
  const _StreamSurface();
  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.15),
          radius: 1.2,
          colors: <Color>[Color(0xFF0B191C), Color(0xFF04090A)],
          stops: <double>[0.0, 1.0],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}

// ---------- Windows 窗口定向（G11） ----------

typedef _EnumWindowsProcNative = IntPtr Function(
  Pointer<Void> hwnd,
  IntPtr lParam,
);

/// EnumWindows 回调：第一个属于本进程的可见窗口即为目标。
int _enumWindowsCallback(Pointer<Void> hwnd, int lParam) {
  final _Win32? win = _Win32.enumerating;
  if (win == null) return 0;
  if (win.isOwnWindow(hwnd) && win.isWindowVisible(hwnd)) {
    _Win32.found = hwnd;
    return 0;
  }
  return 1;
}

/// 把 Windows 主控窗口调成与被控端画面一致的比例。
///
/// 只操作本进程自己的窗口：先试 GetActiveWindow / GetForegroundWindow，
/// 用进程 id 校验；必要时 EnumWindows 枚举顶层窗口兜底。
/// 不引入 package:ffi，分配器直接用 msvcrt 的 malloc/free。
class _StreamWindowShape {
  _Win32? _win32;
  bool _applied = false;
  int _savedX = 0;
  int _savedY = 0;
  int _savedWidth = 0;
  int _savedHeight = 0;

  void apply(StreamOrientationDecision decision) {
    if (!Platform.isWindows) return;
    try {
      final _Win32 win = _win32 ??= _Win32();
      final Pointer<Void>? maybeWindow = win.ownWindow();
      if (maybeWindow == null) {
        debugPrint('窗口定向: 找不到本进程窗口，跳过');
        return;
      }
      final List<int>? window = win.windowRect(maybeWindow);
      final List<int>? client = win.clientRect(maybeWindow);
      if (window == null || client == null) return;
      if (!_applied) {
        _savedX = window[0];
        _savedY = window[1];
        _savedWidth = window[2] - window[0];
        _savedHeight = window[3] - window[1];
      }
      final int nonClientWidth =
          (window[2] - window[0]) - (client[2] - client[0]);
      final int nonClientHeight =
          (window[3] - window[1]) - (client[3] - client[1]);
      final Size remote = decision.remotePixels;
      double ratio = remote.width > 0 && remote.height > 0
          ? remote.width / remote.height
          : 16 / 9;
      if (!ratio.isFinite || ratio <= 0) ratio = 16 / 9;
      ratio = ratio.clamp(0.25, 4.0);
      // 横屏模式要求客户区更宽，竖屏模式要求客户区更高；被控端比例与目标
      // 方向相反时取倒数，保证「旋转屏幕」一定真的把窗口转过来。
      if (decision.landscape && ratio < 1) {
        ratio = 1 / ratio;
      } else if (!decision.landscape && ratio > 1) {
        ratio = 1 / ratio;
      }
      ratio = ratio.clamp(0.25, 4.0);
      final int screenWidth = win.screenWidth;
      final int screenHeight = win.screenHeight;
      final int maxClientWidth = (screenWidth * 0.86).round();
      final int maxClientHeight = (screenHeight * 0.82).round();
      int clientWidth;
      int clientHeight;
      if (ratio >= 1) {
        clientHeight = maxClientHeight;
        clientWidth = (clientHeight * ratio).round();
        if (clientWidth > maxClientWidth) {
          clientWidth = maxClientWidth;
          clientHeight = (clientWidth / ratio).round();
        }
      } else {
        clientWidth = maxClientWidth;
        clientHeight = (clientWidth / ratio).round();
        if (clientHeight > maxClientHeight) {
          clientHeight = maxClientHeight;
          clientWidth = (clientHeight * ratio).round();
        }
      }
      final int windowWidth = clientWidth + nonClientWidth;
      final int windowHeight = clientHeight + nonClientHeight;
      final int x = (screenWidth - windowWidth) ~/ 2;
      final int y = (screenHeight - windowHeight) ~/ 2;
      win.resizeWindow(maybeWindow, x, y, windowWidth, windowHeight);
      _applied = true;
      debugPrint(
        '窗口定向: ' +
            decision.label +
            ' 客户区 ' +
            clientWidth.toString() +
            'x' +
            clientHeight.toString() +
            '（被控端 ' +
            remote.width.round().toString() +
            'x' +
            remote.height.round().toString() +
            '）',
      );
    } catch (error) {
      debugPrint('窗口定向失败: ' + error.toString());
    }
  }

  void restore() {
    if (!_applied) return;
    final _Win32? win = _win32;
    if (win == null) return;
    try {
      final Pointer<Void>? maybeWindow = win.ownWindow();
      if (maybeWindow == null) return;
      win.resizeWindow(
        maybeWindow,
        _savedX,
        _savedY,
        _savedWidth,
        _savedHeight,
      );
      _applied = false;
      debugPrint('窗口定向: 已恢复原窗口尺寸');
    } catch (error) {
      debugPrint('恢复窗口尺寸失败: ' + error.toString());
    }
  }
}

/// Windows user32/kernel32/msvcrt 的最小封装。
class _Win32 {
  _Win32()
    : _user32 = DynamicLibrary.open('user32.dll'),
      _kernel32 = DynamicLibrary.open('kernel32.dll'),
      _msvcrt = DynamicLibrary.open('msvcrt.dll');

  static _Win32? enumerating;
  static Pointer<Void>? found;

  final DynamicLibrary _user32;
  final DynamicLibrary _kernel32;
  final DynamicLibrary _msvcrt;

  late final Pointer<Uint8> Function(int) _malloc = _msvcrt
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');

  late final void Function(Pointer<Uint8>) _free = _msvcrt
      .lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('free');

  late final Pointer<Void> Function() _getForegroundWindow = _user32
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'GetForegroundWindow',
      );

  late final Pointer<Void> Function() _getActiveWindow = _user32
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'GetActiveWindow',
      );

  late final int Function() _getCurrentProcessId = _kernel32
      .lookupFunction<Uint32 Function(), int Function()>('GetCurrentProcessId');

  late final int Function(Pointer<Void>, Pointer<Uint32>)
  _getWindowThreadProcessId = _user32
      .lookupFunction<
        Uint32 Function(Pointer<Void>, Pointer<Uint32>),
        int Function(Pointer<Void>, Pointer<Uint32>)
      >('GetWindowThreadProcessId');

  late final int Function(Pointer<Void>, Pointer<Int32>) _getWindowRect =
      _user32.lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Int32>),
        int Function(Pointer<Void>, Pointer<Int32>)
      >('GetWindowRect');

  late final int Function(Pointer<Void>, Pointer<Int32>) _getClientRect =
      _user32.lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Int32>),
        int Function(Pointer<Void>, Pointer<Int32>)
      >('GetClientRect');

  late final int Function(Pointer<Void>) _isWindowVisible = _user32
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('IsWindowVisible');

  late final int Function(Pointer<NativeFunction<_EnumWindowsProcNative>>, int)
  _enumWindows = _user32
      .lookupFunction<
        Int32 Function(Pointer<NativeFunction<_EnumWindowsProcNative>>, IntPtr),
        int Function(Pointer<NativeFunction<_EnumWindowsProcNative>>, int)
      >('EnumWindows');

  late final int Function(Pointer<Void>, Pointer<Void>, int, int, int, int, int)
  _setWindowPos = _user32
      .lookupFunction<
        Int32 Function(
          Pointer<Void>,
          Pointer<Void>,
          Int32,
          Int32,
          Int32,
          Int32,
          Uint32,
        ),
        int Function(Pointer<Void>, Pointer<Void>, int, int, int, int, int)
      >('SetWindowPos');

  late final int Function(int) _getSystemMetrics = _user32
      .lookupFunction<Int32 Function(Int32), int Function(int)>(
        'GetSystemMetrics',
      );

  Pointer<Int32> allocInts(int count) => _malloc(count * 4).cast<Int32>();

  void freePtr(Pointer<Int32> pointer) => _free(pointer.cast<Uint8>());

  int get screenWidth => _getSystemMetrics(0);

  int get screenHeight => _getSystemMetrics(1);

  bool isWindowVisible(Pointer<Void> hwnd) => _isWindowVisible(hwnd) != 0;

  bool isOwnWindow(Pointer<Void> hwnd) {
    final int pid = _getCurrentProcessId();
    final Pointer<Uint32> out = allocInts(1).cast<Uint32>();
    try {
      _getWindowThreadProcessId(hwnd, out);
      return out[0] == pid;
    } finally {
      freePtr(out.cast<Int32>());
    }
  }

  Pointer<Void>? ownWindow() {
    for (final Pointer<Void> Function() candidate in <Pointer<Void> Function()>[
      _getActiveWindow,
      _getForegroundWindow,
    ]) {
      final Pointer<Void> hwnd = candidate();
      if (hwnd == nullptr) continue;
      if (isOwnWindow(hwnd) && isWindowVisible(hwnd)) return hwnd;
    }
    final Pointer<NativeFunction<_EnumWindowsProcNative>> callback =
        Pointer.fromFunction<_EnumWindowsProcNative>(_enumWindowsCallback, 0);
    enumerating = this;
    found = null;
    try {
      _enumWindows(callback, 0);
    } finally {
      enumerating = null;
    }
    return found;
  }

  List<int>? windowRect(Pointer<Void> hwnd) => _rect(hwnd, _getWindowRect);

  List<int>? clientRect(Pointer<Void> hwnd) => _rect(hwnd, _getClientRect);

  List<int>? _rect(
    Pointer<Void> hwnd,
    int Function(Pointer<Void>, Pointer<Int32>) read,
  ) {
    final Pointer<Int32> rect = allocInts(4);
    try {
      if (read(hwnd, rect) == 0) return null;
      return <int>[rect[0], rect[1], rect[2], rect[3]];
    } finally {
      freePtr(rect);
    }
  }

  void resizeWindow(Pointer<Void> hwnd, int x, int y, int width, int height) {
    _setWindowPos(hwnd, nullptr, x, y, width, height, 0x0004 | 0x0010);
  }
}
