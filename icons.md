# icons.md — 图标清单（Alpha v0.0.110）

## 1. 应用启动图标（位图资产）

| 文件名 | 图片 | 用途 / 显示位置 |
| --- | --- | --- |
| android/app/src/main/res/mipmap-mdpi/ic_launcher.png | （由 POBR-iconALPHA.png 缩放 48px） | Android 启动器图标，低密度屏 |
| android/app/src/main/res/mipmap-hdpi/ic_launcher.png | （72px） | Android 启动器图标，中密度屏 |
| android/app/src/main/res/mipmap-xhdpi/ic_launcher.png | （96px） | Android 启动器图标，高密度屏 |
| android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png | （144px） | Android 启动器图标，超高密度屏 |
| android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png | （192px） | Android 启动器图标，最高密度屏 |
| windows/runner/resources/app_icon.ico | （256/128/64/48/32/16 多尺寸 ICO） | Windows 桌面快捷方式、任务栏、窗口图标 |
| E:/POBR/AgentFiles/POBR-iconALPHA.png | 源图（Alpha 版） | 当前版本图标的母版，用于生成上面各尺寸 |
| E:/POBR/AgentFiles/POBR-iconBETA.png | 源图（Beta 版） | 进入 Beta v0.0.200 时替换 |
| E:/POBR/AgentFiles/POBR-iconRELEASE.png | 源图（Release 版） | 进入 Release v0.1.100 时替换 |

## 1b. 界面内位图图标（图片资源）

| 文件名 | 图片 | 用途 / 显示位置 |
| --- | --- | --- |
| packages/pobr_ui/assets/phone.png（来自 E:/POBR/AgentFiles/phone.png，3325 字节） | 手机形图标 | Windows「全部设备」的手机/平板分组行、设备详情平台徽标、收藏设备列表；深色模式由 PhoneDeviceIcon(inverted: true) 用 ColorFilter 反色 |

实现：E:/POBR/packages/pobr_ui/lib/src/phone_icon.dart（PhoneDeviceIcon，参数 size / inverted / opacity；PobrDark.isDark(context) 判定深浅色）。

## 1c. UU 远程 v4.49.0 APK 原版贴图（Alpha v0.0.115 界面重绘轮新增）

来源：`E:\POBR\_src\uu449\assets\composeRes\**\drawable\*.png|webp`（APK 内 374 张）。
落地：`packages/pobr_ui/assets/uu/<模块>__<文件名>`，共 **288 张**；完整清单见 `E:\POBR\_src\uu449_res\icons_inventory.csv`，剔除的 86 张见 `docs/uu-apk-reverse.md` 第 3 节。
渲染：`packages/pobr_ui/lib/src/uu/uu_assets.dart`（`UuAssets` 常量 + `UuAssetIcon`，可染色 / 反色 / 缺资源时渲染空盒子）。

| 文件名（示例） | 图片 | 用途 / 显示位置 |
| --- | --- | --- |
| api_device__ic_device_type_win.png / _online / _offline | Windows 四宫格图标（蓝底白格 / 灰底） | 设备卡缩略图、平台角标、全部设备页平台图标、我的页头像 |
| api_device__ic_device_type_android.png / _online / _offline | Android 机器人图标 | 同上（手机/平板） |
| api_device__ic_device_type_iphone / mac / linux / ohos / tv（各含 _online / _offline） | 其它平台图标 | 备用（当前 PobR 只区分电脑 / 手机） |
| api_device__wallpaper_windows.webp / _android / _macos / _linux | 离线设备占位壁纸 | 离线设备卡缩略图底图 |
| app__ic_home_all_devices.png | 显示器+手机叠加图标 | 首页右上「全部设备」胶囊 |
| app__ic_home_up_arrow.png / app__ic_home_down_arrow.png | 折叠箭头 | 在线/离线分组标题 |
| app__ic_arrow_right_16.png | 右箭头 | 列表右箭头、页头返回键（旋转 180°）、抽屉子页箭头 |
| app__ic_more_vertical_black_20.png | 竖三点 | 设备详情页「⋮」 |
| app__ic_grid_more_black_20.png | 四宫格 | 设备详情功能条「更多」、⋮ 菜单「设备详情」 |
| app__ic_tool_file_transfer.png | 文件+箭头 | 功能条「文件传输」、文件页「发送文件」入口、更多工具页行首 |
| app__ic_tool_view_mode.png | 播放框 | 功能条「观看模式」、更多工具页行首 |
| app__ic_tool_terminal.png | 终端窗口 | 功能条「终端」、更多工具页行首 |
| app__ic_tool_wake_on_lan.png | 显示器+闪电 | 功能条「远程开机」（灰禁用）、设置页「远程开机支持 Wake On LAN」 |
| app__ic_tool_reboot.png / app__ic_tool_shutdown.png | 重启 / 关机 | 更多工具页「重启」「关机」行首 |
| app__ic_tool_port_mapping.png | 端口映射 | 桌面端端口映射页备用 |
| app__ic_toolbar_control_center_24.png | 两个滑块 | 串流工具轨「操作」 |
| app__ic_toolbar_keyboard_24.png | 键盘 | 串流工具轨「键盘」 |
| app__ic_toolbar_desktop_24.png | 显示器 | 串流工具轨「显示桌面」 |
| app__ic_toolbar_expand_windows_24.png | 田字窗口 | 串流工具轨「显示所有窗口」 |
| app__ic_toolbar_exit_remote_24.png | 门+右箭头 | 抽屉快捷宫格「退出远控」 |
| app__ic_toolbar_rotation.png | 矩形+旋转箭头 | 抽屉快捷宫格「旋转屏幕」 |
| app__ic_toolbar_audio_on_24.png / app__ic_toolbar_audio_off_24.png | 喇叭 / 喇叭斜线 | 抽屉快捷宫格「静音 / 已静音」、设置页「声音」 |
| app__ic_toolbar_view_only_24.png | 眼睛 | 抽屉快捷宫格「仅观看」 |
| app__ic_toolbar_gesture_guide.png | 手指点击 | 抽屉快捷宫格与更多子页「操控指南」 |
| app__ic_toolbar_display_24.png | 显示器 | 抽屉「显示」行、设置页「显示画面」 |
| app__ic_toolbar_more_24.png | 四宫格 | 抽屉「更多」行 |
| app__ic_toolbar_safety_24.png | 盾牌 | 抽屉「安全」行（尚未接入） |
| app__ic_toolbar_attachment_24.png | 外设 | 抽屉「外设」行（尚未接入） |
| app__ic_toolbar_network_24.png | 地球 | 更多子页「网络状态」 |
| app__ic_toolbar_hide_toolbar_24.png | 四角括号 | 更多子页「自动隐藏工具栏」、设置页「深色模式」 |
| app__ic_toolbar_advanced_options.png | 滑杆 | 更多子页「高级选项」、我的页「设置」行 |
| app__ic_toolbar_vk_mode_24.png | A 字母方块 | 抽屉「按键映射」行 |
| app__ic_toolbar_fullscreen_24.png | 四角框 | 设置页「允许本机共享屏幕」 |
| app__ic_toolbar_task_manager_24.png / _lock_desktop_24 / _auto_lock_24 / _auto_unlock_24 / _lock_24 / _privacy_screen_24 / _floatwindow_24 / _microphone_enable / _microphone_disable / _gamepad / _mouse / _quit_full_screen_24 / _switch_channel_24 / _timed_shutdown / _boot_16 / _reboot_16 / _reboot_24 / _shutdown_24 / _shutdown / _windows_24 / _mac_24 / _annotation_24 / _duration / _hide_toolbar_24 / _into_floatwindow_24 / _item_selected_20 / _radio_normal_16 / _radio_selected_16 / _more_8 / _more_normal_8 / _mobile_data | 工具栏各功能图标 | 备用（对应功能尚未接入） |
| app__ic_info_20.png / app__ic_info_16.png | 圆圈 i | 我的页「消息中心」、设置页「关于」 |
| app__ic_warn_blue_16.png / app__ic_warn_grey_12.png / app__ic_warn_red_36.png / app__ic_warn_yellow_36.png / app__ic_warn_red.png | 警示图标 | 我的页「帮助与反馈」、文件页状态卡 |
| app__ic_app_grid_add.png | 圆圈加号 | 快速启动虚线卡「添加应用」 |
| app__ic_gallery.webp | 相册+播放 | 文件传输页「发送照片 & 视频」入口 |
| app__ic_transfer_from_device.webp | 显示器→手机 | 文件传输页「从电脑下载文件到手机」入口 |
| app__ic_upload_file_12.webp / app__ic_download_file_12.webp | 上传 / 下载小图标 | 传输任务行方向图标 |
| app__ic_yellow_folder.webp | 黄色文件夹 | 远端浏览的目录行 |
| app__icon_word / _excel / _ppt / _pdf / _text / _pic / _video / _file_other / _shortcut / _disk / _computer.webp | 文件类型图标 | 传输任务行、远端浏览列表 |
| app__ic_file.webp / app__ic_file_transfer_black_20.png / _white_24.png / _disable_24.png | 文件图标 | 备用 |
| app__ic_toast_fail_32.png / plugin_account__ic_toast_success_32.png / _warning_32.png | 结果反馈图标 | 备用 |
| app__ic_close_16.png / app__ic_close_grey_16.png / app__ic_close_ring.png / app__ic_close_ring_hollow_20.png / kmp_widget__ic_close_black_20.png / kmp_widget__ic_close_black_30.webp / kmp_widget__ic_close_grey_16.png | 关闭图标 | 键盘浮层关闭钮（`ic_close_grey_16`） |
| kmp_keyboard__ic_key_enter / _del / _command / _window / _top / _bottom / _left / _right / _add / _reduce.webp | 键帽图标 | 完整键盘页 Enter / 退格 / Win / 方向键 |
| kmp_keyboard__ic_keyboard_collapse_20 / _done_20 / _edit_20 / _ime_switch_20 / _more_20 / _screen_min_20 / _resize_*_32.webp | 键盘工具图标 | 备用 |
| app__ic_pointer_left_mouse / _left_selected / _right_mouse / _right_selected / _middle_mouse / _middle_selected / _roller / _roller_selected.png | 鼠标按键图标 | 虚拟鼠标浮条的左键 / 右键 / 滚轮（`_middle_*` 备用） |
| app__ic_cursor_arrow / _hand / _ibeam / _cross / _help / _no / _person / _pin / _wait / _app_starting / _size_*.webp | 鼠标指针图形 | 虚拟鼠标模式画在画面上的指针（`ic_cursor_arrow`） |
| app__gesture_drag_mouse / _scale / _scroll_roller / _change_screen.webp / app__gesture_guide_line.png | 手势插画 | 备用（操控指南当前用自绘插画） |
| app__empty_device_guide_computer.webp / _phone.webp / _line.webp / kmp_widget__ic_empty_box.webp | 空状态插画 | 首页「还没有添加设备」 |
| app__ic_search_20.png / app__ic_search_grey_20.png / app__ic_page_reload.png / app__ic_page_reload2.png / app__ic_clear_black_20.png / app__ic_delete_16.png / app__ic_edit_with_line.png / app__ic_drag_handle.png / app__ic_handle_80.png / app__ic_check.png / app__ic_checkbox_*_24.webp / app__ic_blue_info_20.png / app__ic_stat_info_switch_24.png | 通用小图标 | 备用 |
| app__ic_network_good_18 / _normal_18 / _bad_18.png / app__ic_network_good_21 / _normal_21 / _bad_21.png | 网络质量图标 | 备用（网络状态子页当前只显示毫秒值） |
| app__ic_lagging_hint_network.png / app__ic_lagging_hint_performance.png | 卡顿提示插画 | 备用 |
| app__ic_remote_mute.png / app__ic_remote_sync_clipboard.png | 被控端静音 / 同步剪贴板 | 备用（安全子页尚未接入） |
| app__ic_gamepad_manager_ps / _xbox.png / app__ic_gamepad_empty_hint.png / app__ic_normal_controller_20.png / app__ic_controller_count.png | 手柄图标 | 备用（外设子页尚未接入） |
| app__ic_device_keyboard.webp / app__ic_device_mouse.webp | 外接键鼠图标 | 备用 |
| app__ic_touchpad_*.webp / app__touchpad_guide_*.webp | 触控板图标与引导 | 备用 |
| app__ic_wol_boot.webp / app__ic_wol_boot_pressed.webp / app__ic_bg_boot_device.webp / app__ic_loading_boot_device.webp / app__ic_loading_spinner_24.png / app__ic_progress_loading_32.webp / kmp_widget__ic_loading_*.png / kmp_widget__ic_animate_loading_blue.webp / kmp_widget__ic_web_loading.webp | 开机 / 加载动画 | 备用 |
| app__ic_pc_spec_check.png / app__ic_manage_apps.png / app__ic_fingerprint_24.png / app__ic_floatwindow_36.png / app__ic_screen_36.png / app__ic_cutout_24.png / app__ic_game_load_error.png / app__mac_capture_denied.webp / app__ic_widget_*_hint.png / app__ic_connect_history.png / app__ic_transfer_* / app__ic_cancel_transferring* / app__ic_pause_transferring* / app__ic_retry_transfer* / app__ic_delete_transferred.webp / plugin_file__file_icon_transfer.webp / plugin_notification__ic_notification.png / plugin_account__ic_search_18.png / _ic_edit_delete_grey_24.png / _ic_triangle_down_grey_16.png / _ic_toast_* / kmp_widget__ic_result_successful_40.png / kmp_widget__ic_warn_16.png / kmp_widget__ic_arrow_left_black_30.png / kmp_widget__ic_arrow_right_grey_16.png | 其它界面贴图 | 备用（当前未引用） |

实现：`E:/POBR/packages/pobr_ui/lib/src/uu/uu_assets.dart`（常量）+ `UuAssetIcon`（`size` / `color` 染色 / `invert` 反色 / `opacity`）。
着色约定：黑色线性贴图在浅色页染 `surfaces.text`、深色页 `invert: true`；彩色贴图（`ic_gallery`、`ic_transfer_from_device`、`ic_device_type_*`、`wallpaper_*`）不染色也不反色；串流控制层固定深色 scrim，贴图一律染 `UuTokens.scrimText`。

## 2. 界面内手绘简笔画图标（CustomPainter，非图片文件）

实现文件：E:/POBR/packages/pobr_ui/lib/src/hand_drawn_icons.dart，枚举 PobrGlyph。

| 枚举名 | 图形 | 用途 / 显示位置 |
| --- | --- | --- |
| monitor | 电脑显示器 | Android Dock 左侧“设备”按钮 |
| phone | 手机 | 旧版 Windows 左侧 Dock（v0.0.110 起侧栏改用手机图标位图，见 1b） |
| plus | 白色加号（容器为 60% 平滑圆角、底色 #00C8C8） | 两端 Dock 中间的“添加设备/添加被控端”按钮 |
| gear | 齿轮 | Dock 右侧“设置”按钮 |
| back | 左向箭头“<” | 添加设备页左上角返回 |
| more | 三个点 | 设备卡片次要操作 |
| power | 电源符号 | 被控端开关状态 |
| keyboard | 键盘 | 串流页底部“键盘”按钮 |
| mouse | 鼠标 | 串流页底部“鼠标”按钮 |
| fullscreen | 四角框 | 串流页底部“全屏”按钮 |
| disconnect | 断开连线 | 串流页顶部“断开”按钮 |

## 2b. 移动端图标集（CustomPainter，mobile_icons.dart）

实现文件：E:/POBR/packages/pobr_ui/lib/src/mobile/mobile_icons.dart，枚举 MobileIconKind，颜色跟随浅/深色表面。

| 枚举名 | 图形 | 用途 / 显示位置 |
| --- | --- | --- |
| chevronRight | 右尖括号 | 设备卡/列表行右箭头 |
| chevronDown | 下尖括号 | 分组折叠箭头 |
| moreVertical | 三个点 | 设备详情页「⋮」 |
| fileTransfer | 文件传输 | 设备详情功能条「文件传输」 |
| play | 播放三角 | 功能条「观看模式」 |
| terminal | 终端窗口 | 功能条「终端」 |
| power | 电源 | 功能条「远程开机」 |
| grid | 九宫格 | 功能条「更多」/ 全部设备胶囊 |
| download | 下载 | 「我的」页「已接收文件」 |
| upload | 上传 | 文件传输页上传按钮 |
| folder | 文件夹 | 文件传输页目录行 |
| mail | 信封 | 「我的」页「消息中心」 |
| help | 问号圆 | 「我的」页「帮助与反馈」 |
| person | 人形 | 「我的」页头像 |
| plus | 加号 | 快速启动添加（Dock 的加号由 lens/plus_mark.dart 绘制） |
| gear | 齿轮 | 「我的」页设置行 |
| keyboard | 键盘 | 终端页键盘切换 |
| screenShare | 屏幕共享 | 设置页「允许本机共享屏幕」 |
| wakeOnLan | 无线唤醒 | 设置页「远程开机支持 Wake On LAN」 |
| close | 叉 | 弹窗关闭 |

## 3. 说明
- 界面内图标全部为代码绘制的简笔画，不引入图片资源，颜色跟随主题（前景/主色）。
- 新增图标时请同时更新本表，并在 changelog.md 记录。
