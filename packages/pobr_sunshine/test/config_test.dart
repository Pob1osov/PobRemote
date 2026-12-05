import 'dart:convert';

import 'package:pobr_sunshine/pobr_sunshine.dart';
import 'package:test/test.dart';

/// Sunshine 的 `sunshine.conf` 的全部键：config.cpp:apply_config 解析的 102 个
/// 已知键，加上本机 Sunshine 分支遗留的 6 个键（resolutions、fps、
/// display_device_prep、usb_forwarding_enabled、setup_wizard_completed、
/// widget_token_configured），共 108 个。
const List<String> allConfigKeys = <String>[
  'qp',
  'hevc_mode',
  'av1_mode',
  'mpeg2_mode',
  'h263p_mode',
  'min_threads',
  'max_stream_resolution',
  'sw_preset',
  'sw_tune',
  'nvenc_preset',
  'nvenc_vbv_increase',
  'nvenc_spatial_aq',
  'nvenc_twopass',
  'nvenc_h264_cavlc',
  'nvenc_split_encode',
  'nvenc_realtime_hags',
  'nvenc_opengl_vulkan_on_dxgi',
  'nvenc_latency_over_power',
  'qsv_preset',
  'qsv_coder',
  'qsv_slow_hevc',
  'amd_quality',
  'amd_rc',
  'amd_coder',
  'amd_usage',
  'amd_preanalysis',
  'amd_vbaq',
  'amd_enforce_hrd',
  'amd_max_au_size',
  'vt_coder',
  'vt_realtime',
  'vaapi_quality',
  'vaapi_rc',
  'vaapi_blbrc',
  'vaapi_strict_rc_buffer',
  'vk_tune',
  'vk_rc_mode',
  'vk_quality',
  'capture',
  'fp16_sdr_gamma_encoded',
  'encoder',
  'adapter_name',
  'output_name',
  'dd_configuration_option',
  'dd_resolution_option',
  'dd_manual_resolution',
  'dd_refresh_rate_option',
  'dd_manual_refresh_rate',
  'dd_hdr_option',
  'dd_config_revert_delay',
  'dd_config_revert_on_disconnect',
  'dd_mode_remapping',
  'dd_wa_hdr_toggle_delay',
  'max_bitrate',
  'minimum_fps_target',
  'pkey',
  'cert',
  'sunshine_name',
  'log_path',
  'file_state',
  'credentials_file',
  'external_ip',
  'global_prep_cmd',
  'audio_sink',
  'virtual_sink',
  'stream_audio',
  'install_steam_audio_drivers',
  'external_audio',
  'origin_web_ui_allowed',
  'csrf_allowed_origins',
  'ping_timeout',
  'lan_encryption_mode',
  'wan_encryption_mode',
  'packetsize',
  'dscp_tagging',
  'file_apps',
  'fec_percentage',
  'keybindings',
  'key_rightalt_to_key_win',
  'back_button_timeout',
  'key_repeat_frequency',
  'key_repeat_delay',
  'gamepad_driver',
  'gamepad',
  'ds4_back_as_touchpad_click',
  'motion_as_ds4',
  'touchpad_as_ds4',
  'virtualhid_randomize_mac',
  'keyboard',
  'mouse',
  'controller',
  'always_send_scancodes',
  'high_resolution_scrolling',
  'native_pen_touch',
  'notify_pre_releases',
  'system_tray',
  'port',
  'address_family',
  'bind_address',
  'upnp',
  'locale',
  'min_log_level',
  'resolutions',
  'fps',
  'display_device_prep',
  'usb_forwarding_enabled',
  'setup_wizard_completed',
  'widget_token_configured',
];

/// 每个键都给一个合法、非空、能被 Sunshine 解析的写法。
Map<String, String> fullConfigMap() => <String, String>{
      'qp': '40',
      'hevc_mode': '2',
      'av1_mode': '3',
      'mpeg2_mode': '1',
      'h263p_mode': '0',
      'min_threads': '4',
      'max_stream_resolution': '2560x1440',
      'sw_preset': 'fast',
      'sw_tune': 'zerolatency',
      'nvenc_preset': '5',
      'nvenc_vbv_increase': '20',
      'nvenc_spatial_aq': 'enabled',
      'nvenc_twopass': 'full_res',
      'nvenc_h264_cavlc': 'disabled',
      'nvenc_split_encode': 'enabled',
      'nvenc_realtime_hags': 'disabled',
      'nvenc_opengl_vulkan_on_dxgi': 'enabled',
      'nvenc_latency_over_power': 'disabled',
      'qsv_preset': 'slow',
      'qsv_coder': 'cabac',
      'qsv_slow_hevc': 'enabled',
      'amd_quality': 'quality',
      'amd_rc': 'cqp',
      'amd_coder': 'cavlc',
      'amd_usage': 'lowlatency_high_quality',
      'amd_preanalysis': 'enabled',
      'amd_vbaq': 'disabled',
      'amd_enforce_hrd': 'enabled',
      'amd_max_au_size': '1024',
      'vt_coder': 'cabac',
      'vt_realtime': 'disabled',
      'vaapi_quality': 'quality',
      'vaapi_rc': 'cbr',
      'vaapi_blbrc': 'enabled',
      'vaapi_strict_rc_buffer': 'enabled',
      'vk_tune': '4',
      'vk_rc_mode': '4',
      'vk_quality': 'quality',
      'capture': 'dxgi',
      'fp16_sdr_gamma_encoded': 'enabled',
      'encoder': 'nvenc',
      'adapter_name': 'NVIDIA GeForce RTX 4090',
      'output_name': '{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}',
      'dd_configuration_option': 'ensure_primary',
      'dd_resolution_option': 'manual',
      'dd_manual_resolution': '2560x1440',
      'dd_refresh_rate_option': 'manual',
      'dd_manual_refresh_rate': '144',
      'dd_hdr_option': 'disabled',
      'dd_config_revert_delay': '5000',
      'dd_config_revert_on_disconnect': 'enabled',
      'dd_mode_remapping':
          '{"mixed":[{"requested_resolution":"1920x1080","requested_fps":"60","final_resolution":"2560x1440","final_refresh_rate":"120"}],"resolution_only":[],"refresh_rate_only":[]}',
      'dd_wa_hdr_toggle_delay': '1500',
      'max_bitrate': '80000',
      'minimum_fps_target': '30.0',
      'pkey': 'credentials/cakey.pem',
      'cert': 'credentials/cacert.pem',
      'sunshine_name': 'MyHost',
      'log_path': 'appdata/sunshine.log',
      'file_state': 'sunshine_state.json',
      'credentials_file': 'credentials.json',
      'external_ip': '1.2.3.4',
      'global_prep_cmd':
          '[{"do":"shutdown /s /t 0","undo":"","elevated":true}]',
      'audio_sink': '{0.0.0.00000000}.{sink-guid}',
      'virtual_sink': 'Sunshine Virtual Sink',
      'stream_audio': 'enabled',
      'install_steam_audio_drivers': 'disabled',
      'external_audio': 'enabled',
      'origin_web_ui_allowed': 'lan',
      'csrf_allowed_origins': 'https://localhost,https://pobr.lan',
      'ping_timeout': '20000',
      'lan_encryption_mode': '1',
      'wan_encryption_mode': '2',
      'packetsize': '1346',
      'dscp_tagging': 'disabled',
      'file_apps': 'apps.json',
      'fec_percentage': '30',
      'keybindings': '[0x10,0xA0,0x11,0xA2,0x12,0xA4,0x5B,0x5C]',
      'key_rightalt_to_key_win': 'disabled',
      'back_button_timeout': '500',
      'key_repeat_frequency': '30.0',
      'key_repeat_delay': '300',
      'gamepad_driver': 'virtualhid',
      'gamepad': 'auto',
      'ds4_back_as_touchpad_click': 'disabled',
      'motion_as_ds4': 'disabled',
      'touchpad_as_ds4': 'enabled',
      'virtualhid_randomize_mac': 'enabled',
      'keyboard': 'enabled',
      'mouse': 'enabled',
      'controller': 'enabled',
      'always_send_scancodes': 'disabled',
      'high_resolution_scrolling': 'enabled',
      'native_pen_touch': 'disabled',
      'notify_pre_releases': 'enabled',
      'system_tray': 'disabled',
      'port': '47989',
      'address_family': 'both',
      'bind_address': '0.0.0.0',
      'upnp': 'enabled',
      'locale': 'zh_TW',
      'min_log_level': 'debug',
      'resolutions': '[1280x720,1920x1080]',
      'fps': '[60,90]',
      'display_device_prep': 'ensure_only_display',
      'usb_forwarding_enabled': 'enabled',
      'setup_wizard_completed': 'true',
      'widget_token_configured': 'false',
    };

SunshineConfig parseWire(Map<String, String> wire) =>
    SunshineConfig.fromSunshineMap(<String, dynamic>{...wire});

void expectIssue(SunshineConfig config, String needle) {
  final List<String> issues = config.validate();
  expect(issues, isNotEmpty, reason: '期望 ' + needle + ' 校验失败，但 validate() 通过了');
  expect(issues.any((String issue) => issue.contains(needle)), isTrue,
      reason: '期望错误信息提到 ' + needle + '，实际为: ' + issues.join(' | '));
}

void checkEnum<T extends ConfigEnum>(
    List<T> values, T? Function(Object?) parse) {
  expect(values, isNotEmpty);
  for (final T value in values) {
    expect(value.label, isNotEmpty, reason: '枚举 ' + value.wire + ' 缺少中文 label');
    expect(parse(value.wire), equals(value), reason: '无法解析 ' + value.wire);
    expect(parse('  ' + value.wire.toUpperCase() + '  '), equals(value),
        reason: '大小写/空白不宽容: ' + value.wire);
  }
}

void main() {
  group('全量配置键覆盖', () {
    test('108 个键全部被强类型字段接收，且二次往返完全稳定', () {
      final SunshineConfig config = parseWire(fullConfigMap());
      final Map<String, String> wire = config.toSunshineMap();

      final Set<String> missing =
          allConfigKeys.toSet().difference(wire.keys.toSet());
      final Set<String> unexpected =
          wire.keys.toSet().difference(allConfigKeys.toSet());
      expect(missing, isEmpty, reason: '这些键没有写回: ' + missing.join(','));
      expect(unexpected, isEmpty, reason: '出现了非预期键: ' + unexpected.join(','));

      final Map<String, String> again = parseWire(wire).toSunshineMap();
      expect(again, equals(wire), reason: '第二次序列化结果必须与第一次完全相同');

      expect(wire.containsKey('status'), isFalse);
      expect(wire.containsKey('version'), isFalse);
      expect(wire.containsKey('platform'), isFalse);
    });

    test('强类型字段从 sunshine.conf 文本正确解析', () {
      final SunshineConfig c = parseWire(fullConfigMap());

      expect(c.qp, 40);
      expect(c.hevcMode, HevcMode.main);
      expect(c.av1Mode, Av1Mode.main10);
      expect(c.mpeg2Mode, Mpeg2Mode.disabled);
      expect(c.h263pMode, H263pMode.auto);
      expect(c.minThreads, 4);
      expect(c.maxStreamResolution, '2560x1440');
      expect(c.swPreset, SwPreset.fast);
      expect(c.swTune, 'zerolatency');
      expect(c.nvencPreset, 5);
      expect(c.nvencTwopass, NvencTwopass.fullRes);
      expect(c.nvencSplitEncode, NvencSplitEncode.enabled);
      expect(c.qsvPreset, QsvPreset.slow);
      expect(c.qsvCoder, EntropyCoder.cabac);
      expect(c.amdQuality, AmdQuality.quality);
      expect(c.amdRc, AmdRcMode.cqp);
      expect(c.amdCoder, EntropyCoder.cavlc);
      expect(c.amdUsage, AmdUsage.lowlatencyHighQuality);
      expect(c.amdMaxAuSize, 1024);
      expect(c.vtCoder, EntropyCoder.cabac);
      expect(c.vaapiRc, VaapiRcMode.cbr);
      expect(c.vkTune, 4);
      expect(c.vkRcMode, 4);
      expect(c.vkQuality, VkQuality.quality);
      expect(c.capture, 'dxgi');
      expect(c.encoder, 'nvenc');
      expect(c.adapterName, 'NVIDIA GeForce RTX 4090');
      expect(c.outputName, '{f8eb32ab-e556-5015-b383-2f2dbbcc08b3}');

      expect(c.ddConfigurationOption, DdConfigurationOption.ensurePrimary);
      expect(c.ddResolutionOption, DdResolutionOption.manual);
      expect(c.ddManualResolution, '2560x1440');
      expect(c.ddRefreshRateOption, DdRefreshRateOption.manual);
      expect(c.ddManualRefreshRate, '144');
      expect(c.ddHdrOption, DdHdrOption.disabled);
      expect(c.ddConfigRevertDelay, 5000);
      expect(c.ddConfigRevertOnDisconnect, isTrue);
      expect(c.ddWaHdrToggleDelay, 1500);
      expect(c.maxBitrate, 80000);
      expect(c.minimumFpsTarget, 30.0);

      expect(c.pkey, 'credentials/cakey.pem');
      expect(c.cert, 'credentials/cacert.pem');
      expect(c.sunshineName, 'MyHost');
      expect(c.fileState, 'sunshine_state.json');
      expect(c.globalPrepCmd, hasLength(1));
      expect(c.globalPrepCmd!.single.doCommand, 'shutdown /s /t 0');
      expect(c.globalPrepCmd!.single.undoCommand, '');
      expect(c.globalPrepCmd!.single.elevated, isTrue);

      expect(c.audioSink, '{0.0.0.00000000}.{sink-guid}');
      expect(c.virtualSink, 'Sunshine Virtual Sink');
      expect(c.streamAudio, isTrue);
      expect(c.installSteamAudioDrivers, isFalse);
      expect(c.externalAudio, isTrue);

      expect(c.originWebUiAllowed, OriginWebUiAllowed.lan);
      expect(c.csrfAllowedOrigins,
          <String>['https://localhost', 'https://pobr.lan']);
      expect(c.pingTimeout, 20000);
      expect(c.lanEncryptionMode, EncryptionMode.opportunistic);
      expect(c.wanEncryptionMode, EncryptionMode.mandatory);
      expect(c.packetsize, 1346);
      expect(c.dscpTagging, isFalse);
      expect(c.fecPercentage, 30);

      expect(c.keybindings,
          <int>[0x10, 0xA0, 0x11, 0xA2, 0x12, 0xA4, 0x5B, 0x5C]);
      expect(c.keyRightaltToKeyWin, isFalse);
      expect(c.backButtonTimeout, 500);
      expect(c.keyRepeatFrequency, 30.0);
      expect(c.keyRepeatDelay, 300);
      expect(c.gamepadDriver, GamepadDriver.virtualhid);
      expect(c.gamepad, 'auto');
      expect(c.virtualhidRandomizeMac, isTrue);
      expect(c.alwaysSendScancodes, isFalse);
      expect(c.nativePenTouch, isFalse);

      expect(c.notifyPreReleases, isTrue);
      expect(c.systemTray, isFalse);
      expect(c.port, 47989);
      expect(c.addressFamily, SunshineAddressFamily.both);
      expect(c.bindAddress, '0.0.0.0');
      expect(c.upnp, isTrue);
      expect(c.locale, SunshineLocale.zhTw);
      expect(c.minLogLevel, MinLogLevel.debug);

      expect(c.resolutions, <String>['1280x720', '1920x1080']);
      expect(c.fps, <int>[60, 90]);
      expect(c.displayDevicePrep, DdConfigurationOption.ensureOnlyDisplay);
      expect(c.usbForwardingEnabled, isTrue);
      expect(c.setupWizardCompleted, isTrue);
      expect(c.widgetTokenConfigured, isFalse);

      expect(c.extra, isEmpty);
      expect(c.validate(), isEmpty);
    });

    test('空配置只序列化已设置的字段，null 与空串都不提交', () {
      final SunshineConfig empty = SunshineConfig();
      expect(empty.toSunshineMap(), isEmpty);

      empty.port = 47989;
      empty.fecPercentage = 0;
      empty.capture = '';
      empty.csrfAllowedOrigins = <String>[];
      expect(empty.toSunshineMap(),
          equals(<String, String>{'port': '47989', 'fec_percentage': '0'}));
    });

    test('defaults() 使用 Sunshine 官方默认值且能直接通过校验', () {
      final SunshineConfig c = SunshineConfig.defaults();
      expect(c.validate(), isEmpty);
      expect(c.qp, 28);
      expect(c.port, 47989);
      expect(c.fecPercentage, 20);
      expect(c.ddConfigRevertDelay, 3000);
      expect(c.ddWaHdrToggleDelay, 0);
      expect(c.minimumFpsTarget, 0.0);
      expect(c.pingTimeout, 10000);
      expect(c.packetsize, 0);
      expect(c.maxBitrate, 0);
      expect(c.locale, SunshineLocale.en);
      expect(c.minLogLevel, MinLogLevel.info);
      expect(c.originWebUiAllowed, OriginWebUiAllowed.lan);
      expect(c.addressFamily, SunshineAddressFamily.ipv4);
      expect(c.hevcMode, HevcMode.auto);
      expect(c.av1Mode, Av1Mode.auto);
      expect(c.lanEncryptionMode, EncryptionMode.never);
      expect(c.wanEncryptionMode, EncryptionMode.opportunistic);
      expect(c.keyRightaltToKeyWin, isFalse);
      expect(c.ddConfigurationOption, DdConfigurationOption.disabled);
      expect(c.keybindings, <int>[0x10, 0xA0, 0x11, 0xA2, 0x12, 0xA4]);
    });
  });

  group('SunshineConfig.validate', () {
    test('捕获超出 Sunshine 范围的数值', () {
      expectIssue(SunshineConfig.defaults()..port = 70000, 'port');
      expectIssue(SunshineConfig.defaults()..port = 1000, 'port');
      expectIssue(SunshineConfig.defaults()..packetsize = 100, 'packetsize');
      expectIssue(SunshineConfig.defaults()..fecPercentage = 101, 'fec_percentage');
      expectIssue(SunshineConfig.defaults()..minThreads = 0, 'min_threads');
      expectIssue(SunshineConfig.defaults()..qp = 64, 'qp');
      expectIssue(SunshineConfig.defaults()..nvencPreset = 8, 'nvenc_preset');
      expectIssue(
          SunshineConfig.defaults()..nvencVbvIncrease = 401, 'nvenc_vbv_increase');
      expectIssue(SunshineConfig.defaults()..vkTune = 5, 'vk_tune');
      expectIssue(SunshineConfig.defaults()..vkRcMode = 3, 'vk_rc_mode');
      expectIssue(SunshineConfig.defaults()..minimumFpsTarget = 1001.0,
          'minimum_fps_target');
      expectIssue(
          SunshineConfig.defaults()..ddConfigRevertDelay = -1, 'dd_config_revert_delay');
      expectIssue(SunshineConfig.defaults()..ddWaHdrToggleDelay = 5000,
          'dd_wa_hdr_toggle_delay');
      expectIssue(SunshineConfig.defaults()..keyRepeatDelay = -1, 'key_repeat_delay');
      expectIssue(
          SunshineConfig.defaults()..keyRepeatFrequency = -1.0, 'key_repeat_frequency');
      expectIssue(SunshineConfig.defaults()..pingTimeout = -2, 'ping_timeout');
      expectIssue(SunshineConfig.defaults()..maxBitrate = -1, 'max_bitrate');
      expectIssue(SunshineConfig.defaults()..amdMaxAuSize = -2, 'amd_max_au_size');
    });

    test('捕获非法的字符串写法与列表', () {
      expectIssue(
          SunshineConfig.defaults()..maxStreamResolution = 'abc',
          'max_stream_resolution');
      expectIssue(
          SunshineConfig.defaults()..keybindings = <int>[0x10],
          'keybindings');
      expectIssue(
          SunshineConfig.defaults()..keybindings = <int>[0x10, 0x1FFFF],
          'keybindings');
      expectIssue(
          SunshineConfig.defaults()
            ..csrfAllowedOrigins = <String>['http://evil.example'],
          'csrf_allowed_origins');
      expectIssue(SunshineConfig.defaults()..resolutions = <String>['abc'],
          'resolutions');
      expectIssue(SunshineConfig.defaults()..fps = <int>[0], 'fps');
    });

    test('合法边界值不报错', () {
      final SunshineConfig c = SunshineConfig.defaults()
        ..port = 1019
        ..packetsize = 200
        ..fecPercentage = 100
        ..qp = 63
        ..vkRcMode = 0
        ..ddWaHdrToggleDelay = 3000
        ..minimumFpsTarget = 1000.0
        ..resolutions = <String>['1280x720']
        ..fps = <int>[60];
      expect(c.validate(), isEmpty);
    });
  });

  group('枚举', () {
    test('每个枚举的 wire 都能解析回自身，且都有中文 label', () {
      checkEnum<HevcMode>(HevcMode.values, HevcMode.fromWire);
      checkEnum<Av1Mode>(Av1Mode.values, Av1Mode.fromWire);
      checkEnum<Mpeg2Mode>(Mpeg2Mode.values, Mpeg2Mode.fromWire);
      checkEnum<H263pMode>(H263pMode.values, H263pMode.fromWire);
      checkEnum<NvencTwopass>(NvencTwopass.values, NvencTwopass.fromWire);
      checkEnum<NvencSplitEncode>(
          NvencSplitEncode.values, NvencSplitEncode.fromWire);
      checkEnum<SwPreset>(SwPreset.values, SwPreset.fromWire);
      checkEnum<QsvPreset>(QsvPreset.values, QsvPreset.fromWire);
      checkEnum<EntropyCoder>(EntropyCoder.values, EntropyCoder.fromWire);
      checkEnum<AmdQuality>(AmdQuality.values, AmdQuality.fromWire);
      checkEnum<AmdRcMode>(AmdRcMode.values, AmdRcMode.fromWire);
      checkEnum<AmdUsage>(AmdUsage.values, AmdUsage.fromWire);
      checkEnum<VaapiQuality>(VaapiQuality.values, VaapiQuality.fromWire);
      checkEnum<VaapiRcMode>(VaapiRcMode.values, VaapiRcMode.fromWire);
      checkEnum<VkQuality>(VkQuality.values, VkQuality.fromWire);
      checkEnum<DdConfigurationOption>(
          DdConfigurationOption.values, DdConfigurationOption.fromWire);
      checkEnum<DdResolutionOption>(
          DdResolutionOption.values, DdResolutionOption.fromWire);
      checkEnum<DdRefreshRateOption>(
          DdRefreshRateOption.values, DdRefreshRateOption.fromWire);
      checkEnum<DdHdrOption>(DdHdrOption.values, DdHdrOption.fromWire);
      checkEnum<OriginWebUiAllowed>(
          OriginWebUiAllowed.values, OriginWebUiAllowed.fromWire);
      checkEnum<SunshineAddressFamily>(
          SunshineAddressFamily.values, SunshineAddressFamily.fromWire);
      checkEnum<EncryptionMode>(EncryptionMode.values, EncryptionMode.fromWire);
      checkEnum<GamepadDriver>(GamepadDriver.values, GamepadDriver.fromWire);
      checkEnum<MinLogLevel>(MinLogLevel.values, MinLogLevel.fromWire);
      checkEnum<SunshineLocale>(SunshineLocale.values, SunshineLocale.fromWire);
    });

    test('枚举解析容忍 Sunshine 的缩写、别名与大小写', () {
      expect(EntropyCoder.fromWire('AC'), EntropyCoder.cabac);
      expect(EntropyCoder.fromWire('vlc'), EntropyCoder.cavlc);
      expect(DdResolutionOption.fromWire('auto'), DdResolutionOption.automatic);
      expect(
          DdRefreshRateOption.fromWire('auto'), DdRefreshRateOption.automatic);
      expect(DdHdrOption.fromWire('auto'), DdHdrOption.automatic);
      expect(SunshineLocale.fromWire('zh_tw'), SunshineLocale.zhTw);
      expect(SunshineLocale.fromWire('EN_gb'), SunshineLocale.enGb);
      expect(MinLogLevel.fromWire('warning'), MinLogLevel.warning);
      expect(HevcMode.fromWire('3'), HevcMode.main10);
      expect(OriginWebUiAllowed.fromWire('WAN'), OriginWebUiAllowed.wan);
      expect(configEnumFrom<SwPreset>(SwPreset.values, 'nope'), isNull);
      expect(configEnumFrom<SwPreset>(SwPreset.values, null), isNull);
    });
  });

  group('codec', () {
    test('布尔/整数/浮点/列表的解析与写出与 Sunshine 一致', () {
      for (final String word in <String>[
        'enabled',
        'true',
        '1',
        'yes',
        'on',
        ' TRUE ',
      ]) {
        expect(parseConfigBool(word), isTrue, reason: word);
      }
      for (final String word in <String>[
        'disabled',
        'false',
        '0',
        'no',
        'off',
        ' Disabled ',
      ]) {
        expect(parseConfigBool(word), isFalse, reason: word);
      }
      expect(parseConfigBool('maybe'), isNull);
      expect(parseConfigBool(null), isNull);
      expect(parseConfigBool(true), isTrue);
      expect(formatConfigBool(true), 'enabled');
      expect(formatConfigBool(false), 'disabled');

      expect(parseIntValue('0xA0'), 160);
      expect(parseIntValue('0Xa0'), 160);
      expect(parseIntValue('"28"'), 28);
      expect(parseIntValue(' 47989 '), 47989);
      expect(parseIntValue('-1'), -1);
      expect(parseIntValue('abc'), isNull);
      expect(parseIntValue(null), isNull);

      expect(parseDoubleValue('24.9'), 24.9);
      expect(parseDoubleValue('0'), 0.0);
      expect(parseDoubleValue('abc'), isNull);
      expect(parseDoubleValue(null), isNull);

      expect(parseStringList('[1280x720, 1920x1080]'),
          <String>['1280x720', '1920x1080']);
      expect(parseStringList('a,b'), <String>['a', 'b']);
      expect(parseStringList(''), isEmpty);
      expect(parseStringList(null), isEmpty);

      expect(parseIntList('[0x10,0xA0]'), <int>[16, 160]);
      expect(parseIntList('60,90'), <int>[60, 90]);
      expect(parseIntList(''), isEmpty);
      expect(parseIntList('[]'), isEmpty);
      expect(parseIntList('[0x10,oops]'), isNull);
      expect(parseIntList(null), isNull);

      expect(formatStringList(<String>['1280x720', '1920x1080']),
          '[1280x720,1920x1080]');
      expect(formatIntList(<int>[60, 90]), '[60,90]');
      expect(formatHexIntList(<int>[16, 160]), '[0x10,0xA0]');
      expect(formatCommaList(<String>['https://a', 'https://b']),
          'https://a,https://b');
      expect(trimToNull('  x  '), 'x');
      expect(trimToNull('   '), isNull);
      expect(trimToNull(null), isNull);
    });
  });

  group('复合键、未知键与旧版残留键', () {
    test('dd_mode_remapping 与 global_prep_cmd 编解码无损', () {
      const String remap =
          '{"mixed":[{"requested_resolution":"1920x1080","requested_fps":"60","final_resolution":"2560x1440","final_refresh_rate":"120"}],"resolution_only":[],"refresh_rate_only":[]}';
      const String prep = '[{"do":"shutdown /s /t 0","undo":"","elevated":true}]';
      final SunshineConfig c = SunshineConfig.fromSunshineMap(
          <String, dynamic>{'dd_mode_remapping': remap, 'global_prep_cmd': prep});

      final ModeRemapping? mapping = c.ddModeRemapping;
      expect(mapping, isNotNull);
      expect(mapping!.isEmpty, isFalse);
      expect(mapping.mixed, hasLength(1));
      final ModeRemappingEntry entry = mapping.mixed.single;
      expect(entry.requestedResolution, '1920x1080');
      expect(entry.requestedFps, '60');
      expect(entry.finalResolution, '2560x1440');
      expect(entry.finalRefreshRate, '120');
      expect(mapping.resolutionOnly, isEmpty);
      expect(mapping.refreshRateOnly, isEmpty);

      expect(c.globalPrepCmd, hasLength(1));
      expect(c.globalPrepCmd!.single.doCommand, 'shutdown /s /t 0');
      expect(c.globalPrepCmd!.single.undoCommand, '');
      expect(c.globalPrepCmd!.single.elevated, isTrue);

      final Map<String, String> wire = c.toSunshineMap();
      expect(jsonDecode(wire['dd_mode_remapping']!), equals(jsonDecode(remap)));
      expect(jsonDecode(wire['global_prep_cmd']!), equals(jsonDecode(prep)));
      expect(c.validate(), isEmpty);
    });

    test('未知键与旧版残留键完整保留并写回', () {
      final SunshineConfig c = SunshineConfig.fromSunshineMap(<String, dynamic>{
        'resolutions': '[1280x720,1920x1080]',
        'fps': '[60,90]',
        'display_device_prep': 'ensure_only_display',
        'usb_forwarding_enabled': 'enabled',
        'setup_wizard_completed': 'true',
        'widget_token_configured': 'false',
        'something_new': 'keep-me',
      });
      expect(c.resolutions, <String>['1280x720', '1920x1080']);
      expect(c.fps, <int>[60, 90]);
      expect(c.displayDevicePrep, DdConfigurationOption.ensureOnlyDisplay);
      expect(c.usbForwardingEnabled, isTrue);
      expect(c.setupWizardCompleted, isTrue);
      expect(c.widgetTokenConfigured, isFalse);
      expect(c.extra, <String, String>{'something_new': 'keep-me'});
      expect(c.toSunshineMap()['something_new'], 'keep-me');
      expect(c.validate(), isEmpty);
    });

    test('无法解析的已知键退回 extra，不丢配置', () {
      final SunshineConfig c = SunshineConfig.fromSunshineMap(<String, dynamic>{
        'hevc_mode': '9',
        'port': 'abc',
        'keybindings': '[0x10]',
      });
      expect(c.hevcMode, isNull);
      expect(c.port, isNull);
      expect(c.keybindings, isNull);
      expect(c.extra['hevc_mode'], '9');
      expect(c.extra['port'], 'abc');
      expect(c.extra['keybindings'], '[0x10]');

      final Map<String, String> wire = c.toSunshineMap();
      expect(wire['hevc_mode'], '9');
      expect(wire['port'], 'abc');
      expect(wire['keybindings'], '[0x10]');
    });
  });
}
