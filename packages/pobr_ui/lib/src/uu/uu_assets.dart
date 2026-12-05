import 'package:material_ui/material_ui.dart';

/// 原版远控 v4.49.0 APK 内的原版贴图路径。
///
/// 全部来自 `E:\POBR\_src\uu449\assets\composeRes\**\drawable\*`，已按
/// `<模块>__<文件名>` 扁平化复制到 `packages/pobr_ui/assets/uu/`。
/// 与服务器 / 会员 / 支付 / 账号相关的贴图（vip、u_coin、campaign、
/// cloud、profile、wechat、scan、notify 等 86 张）在复制后已删除，
/// 清单见 `E:\POBR\_src\uu449_res\icons_inventory.csv` 与 changelog。
abstract final class UuAssets {
  const UuAssets._();

  static const String _base = 'assets/uu/';

  // ------------------------------------------------------------ 设备平台
  static const String deviceWin = '${_base}api_device__ic_device_type_win.png';
  static const String deviceWinOnline =
      '${_base}api_device__ic_device_type_win_online.png';
  static const String deviceWinOffline =
      '${_base}api_device__ic_device_type_win_offline.png';
  static const String deviceAndroid =
      '${_base}api_device__ic_device_type_android.png';
  static const String deviceAndroidOnline =
      '${_base}api_device__ic_device_type_android_online.png';
  static const String deviceAndroidOffline =
      '${_base}api_device__ic_device_type_android_offline.png';
  static const String deviceIphone =
      '${_base}api_device__ic_device_type_iphone.png';
  static const String deviceIphoneOnline =
      '${_base}api_device__ic_device_type_iphone_online.png';
  static const String deviceIphoneOffline =
      '${_base}api_device__ic_device_type_iphone_offline.png';
  static const String deviceMac = '${_base}api_device__ic_device_type_mac.png';
  static const String deviceMacOnline =
      '${_base}api_device__ic_device_type_mac_online.png';
  static const String deviceMacOffline =
      '${_base}api_device__ic_device_type_mac_offline.png';
  static const String deviceLinux =
      '${_base}api_device__ic_device_type_linux.png';
  static const String deviceLinuxOnline =
      '${_base}api_device__ic_device_type_linux_online.png';
  static const String deviceLinuxOffline =
      '${_base}api_device__ic_device_type_linux_offline.png';
  static const String deviceOhos = '${_base}api_device__ic_device_type_ohos.png';
  static const String deviceOhosOnline =
      '${_base}api_device__ic_device_type_ohos_online.png';
  static const String deviceOhosOffline =
      '${_base}api_device__ic_device_type_ohos_offline.png';

  // ------------------------------------------------------------ 离线占位壁纸
  static const String wallpaperWindows =
      '${_base}api_device__wallpaper_windows.webp';
  static const String wallpaperMacos = '${_base}api_device__wallpaper_macos.webp';
  static const String wallpaperAndroid =
      '${_base}api_device__wallpaper_android.webp';
  static const String wallpaperLinux = '${_base}api_device__wallpaper_linux.webp';

  // ------------------------------------------------------------ 设备列表 / 详情
  static const String allDevices = '${_base}app__ic_home_all_devices.png';
  static const String homeDevice = '${_base}app__ic_home_device.png';
  static const String homeDeviceNormal =
      '${_base}app__ic_home_device_normal.webp';
  static const String homeDeviceSelected =
      '${_base}app__ic_home_device_selected.webp';
  static const String chevronUp = '${_base}app__ic_home_up_arrow.png';
  static const String chevronDown = '${_base}app__ic_home_down_arrow.png';
  static const String moreVertical =
      '${_base}app__ic_more_vertical_black_20.png';
  static const String gridMore = '${_base}app__ic_grid_more_black_20.png';
  static const String horizontalMore =
      '${_base}app__ic_horizontal_more_black_20.png';
  static const String arrowRight = '${_base}app__ic_arrow_right_16.png';
  static const String arrowLeftWhite =
      '${_base}app__ic_arrow_left_12_white.png';
  static const String closeBlack = '${_base}kmp_widget__ic_close_black_20.png';
  static const String closeGrey = '${_base}kmp_widget__ic_close_grey_16.png';
  static const String closeRing = '${_base}app__ic_close_ring.png';
  static const String closeRingHollow =
      '${_base}app__ic_close_ring_hollow_20.png';
  static const String info = '${_base}app__ic_info_20.png';
  static const String infoSmall = '${_base}app__ic_info_16.png';
  static const String warnBlue = '${_base}app__ic_warn_blue_16.png';
  static const String check = '${_base}app__ic_check.png';
  static const String search = '${_base}app__ic_search_20.png';
  static const String appGridAdd = '${_base}app__ic_app_grid_add.png';
  static const String manageApps = '${_base}app__ic_manage_apps.png';
  static const String emptyComputer =
      '${_base}app__empty_device_guide_computer.webp';
  static const String emptyPhone =
      '${_base}app__empty_device_guide_phone.webp';
  static const String emptyLine = '${_base}app__empty_device_guide_line.webp';
  static const String emptyBox = '${_base}kmp_widget__ic_empty_box.webp';

  // ------------------------------------------------------------ 设备功能条
  static const String toolFileTransfer = '${_base}app__ic_tool_file_transfer.png';
  static const String toolViewMode = '${_base}app__ic_tool_view_mode.png';
  static const String toolTerminal = '${_base}app__ic_tool_terminal.png';
  static const String toolWakeOnLan = '${_base}app__ic_tool_wake_on_lan.png';
  static const String toolPortMapping = '${_base}app__ic_tool_port_mapping.png';
  static const String toolReboot = '${_base}app__ic_tool_reboot.png';
  static const String toolShutdown = '${_base}app__ic_tool_shutdown.png';
  static const String fileTransferWhite =
      '${_base}app__ic_file_transfer_white_24.png';
  static const String fileTransferBlack =
      '${_base}app__ic_file_transfer_black_20.png';
  static const String fileTransferDisabled =
      '${_base}app__ic_file_transfer_disable_24.png';
  static const String viewOnlyBlack = '${_base}app__ic_view_only_black_20.png';
  static const String terminalSmall = '${_base}app__ic_terminal_16.png';

  // ------------------------------------------------------------ 串流工具轨 / 抽屉
  static const String toolbarControlCenter =
      '${_base}app__ic_toolbar_control_center_24.png';
  static const String toolbarKeyboard =
      '${_base}app__ic_toolbar_keyboard_24.png';
  static const String toolbarDesktop = '${_base}app__ic_toolbar_desktop_24.png';
  static const String toolbarExpandWindows =
      '${_base}app__ic_toolbar_expand_windows_24.png';
  static const String toolbarExitRemote =
      '${_base}app__ic_toolbar_exit_remote_24.png';
  static const String toolbarRotation = '${_base}app__ic_toolbar_rotation.png';
  static const String toolbarAudioOn = '${_base}app__ic_toolbar_audio_on_24.png';
  static const String toolbarAudioOff =
      '${_base}app__ic_toolbar_audio_off_24.png';
  static const String toolbarViewOnly =
      '${_base}app__ic_toolbar_view_only_24.png';
  static const String toolbarGestureGuide =
      '${_base}app__ic_toolbar_gesture_guide.png';
  static const String toolbarDisplay = '${_base}app__ic_toolbar_display_24.png';
  static const String toolbarSafety = '${_base}app__ic_toolbar_safety_24.png';
  static const String toolbarSafetyWarn =
      '${_base}app__ic_toolbar_safety_warn_24.png';
  static const String toolbarMore = '${_base}app__ic_toolbar_more_24.png';
  static const String toolbarNetwork = '${_base}app__ic_toolbar_network_24.png';
  static const String toolbarAdvanced =
      '${_base}app__ic_toolbar_advanced_options.png';
  static const String toolbarHideToolbar =
      '${_base}app__ic_toolbar_hide_toolbar_24.png';
  static const String toolbarMouse = '${_base}app__ic_toolbar_mouse.png';
  static const String toolbarGamepad = '${_base}app__ic_toolbar_gamepad.png';
  static const String toolbarVkMode = '${_base}app__ic_toolbar_vk_mode_24.png';
  static const String toolbarTaskManager =
      '${_base}app__ic_toolbar_task_manager_24.png';
  static const String toolbarLockDesktop =
      '${_base}app__ic_toolbar_lock_desktop_24.png';
  static const String toolbarAutoLock = '${_base}app__ic_toolbar_auto_lock_24.png';
  static const String toolbarAutoUnlock =
      '${_base}app__ic_toolbar_auto_unlock_24.png';
  static const String toolbarLock = '${_base}app__ic_toolbar_lock_24.png';
  static const String toolbarFullscreen =
      '${_base}app__ic_toolbar_fullscreen_24.png';
  static const String toolbarQuitFullScreen =
      '${_base}app__ic_toolbar_quit_full_screen_24.png';
  static const String toolbarFloatWindow =
      '${_base}app__ic_toolbar_floatwindow_24.png';
  static const String toolbarPrivacyScreen =
      '${_base}app__ic_toolbar_privacy_screen_24.png';
  static const String toolbarAttachment =
      '${_base}app__ic_toolbar_attachment_24.png';
  static const String toolbarMicrophoneOn =
      '${_base}app__ic_toolbar_microphone_enable.png';
  static const String toolbarMicrophoneOff =
      '${_base}app__ic_toolbar_microphone_disable.png';
  static const String toolbarItemSelected =
      '${_base}app__ic_toolbar_item_selected_20.png';
  static const String toolbarRadioNormal =
      '${_base}app__ic_toolbar_radio_normal_16.png';
  static const String toolbarRadioSelected =
      '${_base}app__ic_toolbar_radio_selected_16.png';
  static const String statInfoSwitch = '${_base}app__ic_stat_info_switch_24.png';
  static const String remoteMute = '${_base}app__ic_remote_mute.png';
  static const String remoteSyncClipboard =
      '${_base}app__ic_remote_sync_clipboard.png';
  static const String networkGood = '${_base}app__ic_network_good_18.png';
  static const String networkNormal = '${_base}app__ic_network_normal_18.png';
  static const String networkBad = '${_base}app__ic_network_bad_18.png';
  static const String laggingNetwork =
      '${_base}app__ic_lagging_hint_network.png';
  static const String laggingPerformance =
      '${_base}app__ic_lagging_hint_performance.png';

  // ------------------------------------------------------------ 操控指南手势
  static const String gestureDrag = '${_base}app__gesture_drag_mouse.webp';
  static const String gestureScale = '${_base}app__gesture_scale.webp';
  static const String gestureScroll =
      '${_base}app__gesture_scroll_roller.webp';
  static const String gestureChangeScreen =
      '${_base}app__gesture_change_screen.webp';
  static const String gestureLine = '${_base}app__gesture_guide_line.png';

  // ------------------------------------------------------------ 键盘键帽图标
  static const String keyEnter = '${_base}kmp_keyboard__ic_key_enter.webp';
  static const String keyDel = '${_base}kmp_keyboard__ic_key_del.webp';
  static const String keyCommand = '${_base}kmp_keyboard__ic_key_command.webp';
  static const String keyWindow = '${_base}kmp_keyboard__ic_key_window.webp';
  static const String keyTop = '${_base}kmp_keyboard__ic_key_top.webp';
  static const String keyBottom = '${_base}kmp_keyboard__ic_key_bottom.webp';
  static const String keyLeft = '${_base}kmp_keyboard__ic_key_left.webp';
  static const String keyRight = '${_base}kmp_keyboard__ic_key_right.webp';
  static const String keyAdd = '${_base}kmp_keyboard__ic_key_add.webp';
  static const String keyReduce = '${_base}kmp_keyboard__ic_key_reduce.webp';
  static const String keyboardCollapse =
      '${_base}kmp_keyboard__ic_keyboard_collapse_20.webp';
  static const String keyboardDone =
      '${_base}kmp_keyboard__ic_keyboard_done_20.webp';
  static const String keyboardEdit =
      '${_base}kmp_keyboard__ic_keyboard_edit_20.webp';
  static const String keyboardImeSwitch =
      '${_base}kmp_keyboard__ic_keyboard_ime_switch_20.webp';
  static const String keyboardMore =
      '${_base}kmp_keyboard__ic_keyboard_more_20.webp';
  static const String keyboardScreenMin =
      '${_base}kmp_keyboard__ic_keyboard_screen_min_20.webp';

  // ------------------------------------------------------------ 指针 / 触控板
  static const String pointerLeft = '${_base}app__ic_pointer_left_mouse.png';
  static const String pointerLeftSelected =
      '${_base}app__ic_pointer_left_selected.png';
  static const String pointerRight = '${_base}app__ic_pointer_right_mouse.png';
  static const String pointerRightSelected =
      '${_base}app__ic_pointer_right_selected.png';
  static const String pointerMiddle = '${_base}app__ic_pointer_middle_mouse.png';
  static const String pointerMiddleSelected =
      '${_base}app__ic_pointer_middle_selected.png';
  static const String pointerRoller = '${_base}app__ic_pointer_roller.png';
  static const String pointerRollerSelected =
      '${_base}app__ic_pointer_roller_selected.png';
  static const String cursorArrow = '${_base}app__ic_cursor_arrow.webp';
  static const String cursorHand = '${_base}app__ic_cursor_hand.webp';
  static const String cursorIbeam = '${_base}app__ic_cursor_ibeam.webp';

  // ------------------------------------------------------------ 文件 / 传输
  static const String fileIcon = '${_base}app__ic_file.webp';
  static const String folderYellow = '${_base}app__ic_yellow_folder.webp';
  static const String uploadFile = '${_base}app__ic_upload_file_12.webp';
  static const String downloadFile = '${_base}app__ic_download_file_12.webp';
  static const String transferFromDevice =
      '${_base}app__ic_transfer_from_device.webp';
  static const String gallery = '${_base}app__ic_gallery.webp';
  static const String iconWord = '${_base}app__icon_word.webp';
  static const String iconExcel = '${_base}app__icon_excel.webp';
  static const String iconPpt = '${_base}app__icon_ppt.webp';
  static const String iconPdf = '${_base}app__icon_pdf.webp';
  static const String iconText = '${_base}app__icon_text.webp';
  static const String iconPic = '${_base}app__icon_pic.webp';
  static const String iconVideo = '${_base}app__icon_video.webp';
  static const String iconOther = '${_base}app__icon_file_other.webp';
  static const String iconShortcut = '${_base}app__icon_shortcut.webp';
  static const String iconDisk = '${_base}app__icon_disk.webp';
  static const String iconComputer = '${_base}app__icon_computer.webp';

  // ------------------------------------------------------------ 状态 / 反馈
  static const String toastSuccess =
      '${_base}plugin_account__ic_toast_success_32.png';
  static const String toastWarning =
      '${_base}plugin_account__ic_toast_warning_32.png';
  static const String toastFail = '${_base}app__ic_toast_fail_32.png';
  static const String resultSuccess =
      '${_base}kmp_widget__ic_result_successful_40.png';
  static const String warnYellow = '${_base}app__ic_warn_yellow_36.png';
  static const String warnRed = '${_base}app__ic_warn_red_36.png';
  static const String warnGrey = '${_base}app__ic_warn_grey_12.png';
  static const String loadingBlue = '${_base}kmp_widget__ic_loading_blue_32.png';
  static const String loadingWhite =
      '${_base}kmp_widget__ic_loading_white_32.png';
  static const String spinnerBlack =
      '${_base}kmp_widget__ic_loading_spinner_black_24.webp';
  static const String spinnerWhite =
      '${_base}kmp_widget__ic_loading_spinner_white_24.webp';
  static const String pageReload = '${_base}app__ic_page_reload.png';
}

/// 渲染一张 UU 原版贴图。
///
/// - [color] 非空时用 [ColorFilter.mode] 把贴图整体染成该色（单色线性图标用）。
/// - [invert] 为 true 时反色（深色页上的黑色线性图标）。
/// - 贴图缺失时渲染空盒子，不抛异常（测试环境可能没有打包资源）。
class UuAssetIcon extends StatelessWidget {
  const UuAssetIcon(
    this.asset, {
    super.key,
    this.size = 24,
    this.color,
    this.invert = false,
    this.opacity = 1,
    this.fit = BoxFit.contain,
  });

  final String asset;
  final double size;
  final Color? color;
  final bool invert;
  final double opacity;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      asset,
      package: 'pobr_ui',
      width: size,
      height: size,
      fit: fit,
      filterQuality: FilterQuality.medium,
      isAntiAlias: true,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          SizedBox(width: size, height: size),
    );
    if (invert) {
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -1, 0, 0, 0, 255,
          0, -1, 0, 0, 255,
          0, 0, -1, 0, 255,
          0, 0, 0, 1, 0,
        ]),
        child: image,
      );
    }
    final Color? tint = color;
    if (tint != null) {
      image = ColorFiltered(
        colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
        child: image,
      );
    }
    if (opacity < 1) {
      image = Opacity(opacity: opacity, child: image);
    }
    return SizedBox(width: size, height: size, child: image);
  }
}
