import 'package:material_ui/material_ui.dart';

import 'lens_bar_chart.dart';
import 'lens_button.dart';
import 'lens_card_list.dart';
import 'lens_choices.dart';
import 'lens_dock.dart';
import 'lens_drop_select.dart';
import 'lens_icon_button.dart';
import 'lens_kit_tokens.dart';
import 'lens_lens.dart';
import 'lens_line_chart.dart';
import 'lens_menu.dart';
import 'lens_notification.dart';
import 'lens_panel.dart';
import 'lens_progress.dart';
import 'lens_records_table.dart';
import 'lens_ring_chart.dart';
import 'lens_search.dart';
import 'lens_slider.dart';
import 'lens_stepper.dart';
import 'lens_switch.dart';
import 'lens_tabs.dart';
import 'lens_toggle_tile.dart';
import 'lens_xy_slider.dart';

/// 组件索引：一屏滚动展示 18 个可复用组件与 4 个数据展示。
class LensKitGallery extends StatefulWidget {
  const LensKitGallery({super.key, this.tokens});

  final LensKitTokens? tokens;

  @override
  State<LensKitGallery> createState() => _LensKitGalleryState();
}

class _LensKitGalleryState extends State<LensKitGallery> {
  bool _iconPressed = true;
  bool _switchOn = true;
  bool _tileOn = true;
  Set<String> _choices = <String>{'focus'};
  String _tab = 'rhythm';
  String _dock = 'home';
  double _slider = 42;
  double _stepper = 25;
  bool _notificationVisible = true;
  String _menuAction = '尚未选择操作';
  String _searchText = '';
  String _drop = 'green';
  Offset _xy = const Offset(12, -5);
  int _lineIndex = 3;
  int _barIndex = 0;
  int _ringIndex = -1;
  String? _recordId;
  double _progress = 0.68;

  static const List<double> _lineValues = <double>[
    85, 115, 70, 125, 140, 65, 90, 110, 145, 95, 160, 125, 80, 135,
  ];

  static const List<String> _barLabels = <String>['设计', '阅读', '制作', '整理'];

  static const List<double> _barValues = <double>[1425, 760, 1065, 420];

  static const List<String> _days = <String>[
    '9 月 5 日',
    '9 月 6 日',
    '9 月 7 日',
    '9 月 8 日',
    '9 月 9 日',
    '9 月 10 日',
    '9 月 11 日',
    '9 月 12 日',
    '9 月 13 日',
    '9 月 14 日',
    '9 月 15 日',
    '9 月 16 日',
    '9 月 17 日',
    '9 月 18 日',
  ];

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final List<LensLinePoint> points = <LensLinePoint>[
      for (int i = 0; i < _lineValues.length; i++)
        LensLinePoint(label: _days[i], value: _lineValues[i]),
    ];
    return Semantics(
      label: '组件索引 / 18 个可复用组件与 4 个数据展示',
      child: Container(
        color: t.page,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 44),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '组件索引 / 18 个可复用组件与 4 个数据展示',
                    style: t.bodyStyle.copyWith(
                      fontSize: 34,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1,
                      color: t.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Lens Design System · Flutter 移植 · 玻璃、光导与弹性材质',
                    style: t.controlStyle.copyWith(color: t.muted),
                  ),
                  const SizedBox(height: 36),
                  _GallerySection(
                    tokens: t,
                    title: '基础操作',
                    subtitle: '按钮、开关与连接磁贴',
                    children: <Widget>[
                      _GalleryCard(
                        tokens: t,
                        name: '玻璃按钮',
                        tag: 'button',
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: <Widget>[
                            LensButton(
                              label: '开始串流',
                              tokens: t,
                              onPress: () {},
                            ),
                            LensButton(
                              label: '复制配对码',
                              icon: 'check',
                              tokens: t,
                              onPress: () {},
                            ),
                            LensButton(
                              label: '已连接',
                              icon: 'wifi',
                              variant: LensButtonVariant.success,
                              tokens: t,
                              onPress: () {},
                            ),
                          ],
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '图标按钮',
                        tag: 'icon-button',
                        child: Row(
                          children: <Widget>[
                            LensIconButton(
                              label: '收藏',
                              icon: 'heart',
                              pressed: _iconPressed,
                              tokens: t,
                              onChange: (bool value) =>
                                  setState(() => _iconPressed = value),
                            ),
                            const SizedBox(width: 16),
                            LensIconButton(
                              label: '更多',
                              icon: 'more',
                              tokens: t,
                              onPress: () {},
                            ),
                          ],
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '滑动开关',
                        tag: 'switch',
                        child: LensSwitch(
                          label: '自动重连',
                          checked: _switchOn,
                          tokens: t,
                          onChange: (bool value) =>
                              setState(() => _switchOn = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '连接开关',
                        tag: 'toggle-tile',
                        child: LensToggleTile(
                          label: '局域网直连',
                          icon: 'wifi',
                          checked: _tileOn,
                          onLabel: '已连接',
                          offLabel: '未连接',
                          tokens: t,
                          onChange: (bool value) =>
                              setState(() => _tileOn = value),
                        ),
                      ),
                    ],
                  ),
                  _GallerySection(
                    tokens: t,
                    title: '选择与导航',
                    subtitle: '胶囊、分段、浮动导航与光学滑杆',
                    children: <Widget>[
                      _GalleryCard(
                        tokens: t,
                        name: '选项胶囊',
                        tag: 'choices',
                        child: LensChoices(
                          label: '画质偏好',
                          tokens: t,
                          value: _choices,
                          options: const <LensChoiceOption>[
                            LensChoiceOption(value: 'focus', label: '清晰优先'),
                            LensChoiceOption(value: 'flow', label: '流畅优先'),
                            LensChoiceOption(value: 'hdr', label: 'HDR'),
                          ],
                          onChange: (Set<String> value) =>
                              setState(() => _choices = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '分段标签',
                        tag: 'tabs',
                        child: LensTabs(
                          label: '串流参数',
                          tokens: t,
                          value: _tab,
                          options: const <LensTabOption>[
                            LensTabOption(value: 'rhythm', label: '节奏'),
                            LensTabOption(value: 'quality', label: '画质'),
                            LensTabOption(
                              value: 'stats',
                              label: '统计',
                              disabled: true,
                            ),
                          ],
                          onChange: (String value) =>
                              setState(() => _tab = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '浮动导航',
                        tag: 'dock',
                        child: LensDock(
                          label: '主导航',
                          tokens: t,
                          value: _dock,
                          options: const <LensDockOption>[
                            LensDockOption(
                              value: 'home',
                              label: '首页',
                              icon: 'home',
                            ),
                            LensDockOption(
                              value: 'devices',
                              label: '设备',
                              icon: 'layers',
                            ),
                            LensDockOption(
                              value: 'settings',
                              label: '设置',
                              icon: 'adjust',
                            ),
                          ],
                          onChange: (String value) =>
                              setState(() => _dock = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '光学滑杆',
                        tag: 'slider',
                        child: LensSlider(
                          label: '亮度',
                          min: 0,
                          max: 100,
                          value: _slider,
                          unit: '%',
                          tokens: t,
                          onChange: (double value) =>
                              setState(() => _slider = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '数值步进器',
                        tag: 'stepper',
                        child: LensStepper(
                          label: '帧率上限',
                          min: 5,
                          max: 60,
                          step: 5,
                          value: _stepper,
                          unit: 'fps',
                          tokens: t,
                          onChange: (double value) =>
                              setState(() => _stepper = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '凹槽吸附选择',
                        tag: 'drop-select',
                        child: LensDropSelect(
                          label: '光学校色',
                          tokens: t,
                          value: _drop,
                          options: const <LensDropOption>[
                            LensDropOption(
                              value: 'green',
                              label: '青绿',
                              icon: 'leaf',
                            ),
                            LensDropOption(
                              value: 'gold',
                              label: '暖金',
                              icon: 'sun',
                            ),
                            LensDropOption(
                              value: 'light',
                              label: '冷光',
                              icon: 'moon',
                            ),
                          ],
                          onChange: (String value) =>
                              setState(() => _drop = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '二维滤镜滑块',
                        tag: 'xy-slider',
                        child: LensXySlider(
                          label: '画面滤镜',
                          tokens: t,
                          value: _xy,
                          onChange: (Offset value) =>
                              setState(() => _xy = value),
                        ),
                      ),
                    ],
                  ),
                  _GallerySection(
                    tokens: t,
                    title: '输入与反馈',
                    subtitle: '折射搜索、玻璃通知与操作菜单',
                    children: <Widget>[
                      _GalleryCard(
                        tokens: t,
                        name: '折射搜索框',
                        tag: 'search',
                        child: LensSearch(
                          label: '搜索设备',
                          placeholder: '搜索设备或配对码',
                          tokens: t,
                          onChange: (String value) =>
                              setState(() => _searchText = value),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '玻璃通知',
                        tag: 'notification',
                        child: _notificationVisible
                            ? LensNotification(
                                title: '已连接到客厅主机',
                                description:
                                    '延迟 18 ms，码率 20 Mbps，输入通道已就绪。',
                                tokens: t,
                                onDismiss: () =>
                                    setState(() => _notificationVisible = false),
                              )
                            : Align(
                                alignment: Alignment.centerLeft,
                                child: LensButton(
                                  label: '恢复通知',
                                  tokens: t,
                                  onPress: () => setState(
                                    () => _notificationVisible = true,
                                  ),
                                ),
                              ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '操作菜单',
                        tag: 'menu',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            LensMenu(
                              label: '更多操作',
                              tokens: t,
                              onAction: (String value) =>
                                  setState(() => _menuAction = value),
                              options: const <LensMenuOption>[
                                LensMenuOption(
                                  value: 'rename',
                                  label: '重命名设备',
                                  icon: 'pen',
                                ),
                                LensMenuOption(
                                  value: 'reset',
                                  label: '重置连接',
                                  icon: 'reset',
                                ),
                                LensMenuOption(
                                  value: 'remove',
                                  label: '移除此设备',
                                  icon: 'close',
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '当前选择：$_menuAction',
                              style: t.captionStyle.copyWith(color: t.muted),
                            ),
                            if (_searchText.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '搜索中：$_searchText',
                                  style:
                                      t.captionStyle.copyWith(color: t.muted),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  _GallerySection(
                    tokens: t,
                    title: '容器与光导',
                    subtitle: '弹性面板、自由透镜、卡片列表与进度',
                    children: <Widget>[
                      _GalleryCard(
                        tokens: t,
                        name: '弹性面板',
                        tag: 'panel',
                        child: LensPanel(
                          label: '连接状态',
                          tokens: t,
                          minHeight: 132,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                '客厅主机 · Windows',
                                style: t.controlStyle.copyWith(
                                  color: t.text,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '2560 × 1440 · 240 Hz · HDR 关闭',
                                style: t.captionStyle
                                    .copyWith(color: t.muted),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: LensProgress(
                                      label: '握手进度',
                                      value: _progress * 100,
                                      tokens: t,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '自由透镜',
                        tag: 'lens',
                        child: Center(
                          child: LensLens(
                            label: '自由透镜',
                            caption: '拖动观察',
                            tokens: t,
                          ),
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '光导进度条',
                        tag: 'progress',
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            LensProgress(
                              label: '配对进度',
                              value: _progress * 100,
                              tokens: t,
                            ),
                            const SizedBox(height: 18),
                            LensProgress(
                              label: '传输完成',
                              value: 100,
                              completionColor: LensKitTokens.opticalGreen,
                              tokens: t,
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: LensButton(
                                label: '推进一格',
                                tokens: t,
                                onPress: () => setState(() {
                                  _progress = (_progress + 0.1).clamp(0.0, 1.0);
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _GalleryCard(
                        tokens: t,
                        name: '透镜卡片列表',
                        tag: 'card-list',
                        wide: true,
                        child: LensCardList(
                          label: '最近设备',
                          tokens: t,
                          items: const <LensCardItem>[
                            LensCardItem(
                              id: 'living',
                              label: '客厅主机',
                              title: '客厅主机',
                              description: 'Windows 11 · 有线千兆 · 平均延迟 18 ms',
                              icon: 'home',
                              children: <Widget>[
                                LensButton(
                                  label: '连接',
                                  expand: true,
                                  onPress: null,
                                ),
                              ],
                            ),
                            LensCardItem(
                              id: 'study',
                              label: '书房工作站',
                              title: '书房工作站',
                              description: 'RTX 4080 · 2560 × 1440 · 240 Hz',
                              icon: 'cube',
                              children: <Widget>[
                                LensButton(
                                  label: '连接',
                                  expand: true,
                                  onPress: null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '数据展示',
                    style: t.bodyStyle.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: t.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '折线、柱状、环图与记录表',
                    style: t.controlStyle.copyWith(color: t.muted),
                  ),
                  const SizedBox(height: 20),
                  _GalleryCard(
                    tokens: t,
                    name: '玻璃光导折线',
                    tag: 'line-chart',
                    wide: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        LensLineChart(
                          label: '每日专注时长',
                          title: '一天里的专注节律。',
                          points: points,
                          hint: '沿曲线移动，或使用滑杆查看每一天。',
                          tokens: t,
                          onSelect: (int index) =>
                              setState(() => _lineIndex = index),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '当前点：${_days[_lineIndex]} · '
                          '${_lineValues[_lineIndex].round()} 分钟',
                          style: t.captionStyle.copyWith(color: t.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _GalleryCard(
                    tokens: t,
                    name: '液体柱状图',
                    tag: 'bar-chart',
                    wide: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        LensBarChart(
                      label: '分类时长',
                      title: '时间，落在了哪里。',
                      hint: '选择一个分类，联动查看曲线与下方记录。',
                      tokens: t,
                      onSelect: (int index) =>
                          setState(() => _barIndex = index),
                          items: const <LensBarItem>[
                            LensBarItem(
                              label: '设计',
                              value: 1425,
                              color: LensKitTokens.categoryDesign,
                            ),
                            LensBarItem(
                              label: '阅读',
                              value: 760,
                              color: LensKitTokens.categoryReading,
                            ),
                            LensBarItem(
                              label: '制作',
                              value: 1065,
                              color: LensKitTokens.categoryBuilding,
                            ),
                            LensBarItem(
                              label: '整理',
                              value: 420,
                              color: LensKitTokens.categoryPlanning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '当前分类：${_barLabels[_barIndex]} · '
                          '${_barValues[_barIndex]} 分钟',
                          style: t.captionStyle.copyWith(color: t.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _GalleryCard(
                    tokens: t,
                    name: '彩色玻璃环图',
                    tag: 'ring-chart',
                    wide: true,
                    child: LensRingChart(
                      label: '时间分布',
                      title: '把时间，轻轻展开。',
                      hint: '全貌始终可见，所选部分浮现于光中。',
                      selected: _ringIndex,
                      tokens: t,
                      onSelect: (int index) =>
                          setState(() => _ringIndex = index),
                      segments: const <LensRingSegment>[
                        LensRingSegment(
                          label: '设计',
                          value: 1425,
                          color: LensKitTokens.categoryDesign,
                        ),
                        LensRingSegment(
                          label: '阅读',
                          value: 760,
                          color: LensKitTokens.categoryReading,
                        ),
                        LensRingSegment(
                          label: '制作',
                          value: 1065,
                          color: LensKitTokens.categoryBuilding,
                        ),
                        LensRingSegment(
                          label: '整理',
                          value: 420,
                          color: LensKitTokens.categoryPlanning,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _GalleryCard(
                    tokens: t,
                    name: '光学记录表',
                    tag: 'records-table',
                    wide: true,
                    child: LensRecordsTable(
                      label: '专注记录',
                      tokens: t,
                      onSelect: (LensRecord record) =>
                          setState(() => _recordId = record.id),
                      records: const <LensRecord>[
                        LensRecord(
                          id: 'r1',
                          title: '远程串流链路复盘',
                          category: '设计',
                          date: '9 月 18 日',
                          duration: '2 小时 15 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r2',
                          title: '输入通道延迟测量',
                          category: '制作',
                          date: '9 月 17 日',
                          duration: '1 小时 40 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r3',
                          title: 'Lens 组件资料整理',
                          category: '整理',
                          date: '9 月 16 日',
                          duration: '55 分',
                          progress: 0.72,
                        ),
                        LensRecord(
                          id: 'r4',
                          title: '玻璃材质光学笔记',
                          category: '阅读',
                          date: '9 月 16 日',
                          duration: '1 小时 05 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r5',
                          title: '配对流程时序梳理',
                          category: '设计',
                          date: '9 月 15 日',
                          duration: '2 小时 40 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r6',
                          title: 'FFmpeg 参数对照',
                          category: '制作',
                          date: '9 月 14 日',
                          duration: '1 小时 20 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r7',
                          title: 'SmoothRRect 曲线验证',
                          category: '制作',
                          date: '9 月 13 日',
                          duration: '2 小时 10 分',
                          progress: 0.9,
                        ),
                        LensRecord(
                          id: 'r8',
                          title: '色彩管理摘录',
                          category: '阅读',
                          date: '9 月 12 日',
                          duration: '45 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r9',
                          title: '组件索引结构设计',
                          category: '整理',
                          date: '9 月 11 日',
                          duration: '1 小时 30 分',
                          progress: 1,
                        ),
                        LensRecord(
                          id: 'r10',
                          title: '移动端布局检查',
                          category: '设计',
                          date: '9 月 10 日',
                          duration: '2 小时 05 分',
                          progress: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Lens 组件索引 · 22 项 · Flutter 3.50.1',
                    style: t.captionStyle.copyWith(color: t.muted),
                  ),
                  if (_recordId != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '已选记录：$_recordId',
                        style: t.captionStyle.copyWith(color: t.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GallerySection extends StatelessWidget {
  const _GallerySection({
    required this.tokens,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final LensKitTokens tokens;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: tokens.bodyStyle.copyWith(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: tokens.text,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: tokens.captionStyle.copyWith(color: tokens.muted),
        ),
        const SizedBox(height: 16),
        Wrap(spacing: 22, runSpacing: 22, children: children),
        const SizedBox(height: 36),
      ],
    );
  }
}

class _GalleryCard extends StatelessWidget {
  const _GalleryCard({
    required this.tokens,
    required this.name,
    required this.tag,
    required this.child,
    this.wide = false,
  });

  final LensKitTokens tokens;
  final String name;
  final String tag;
  final Widget child;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: wide ? 1180 : 420,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        color: tokens.surfaceSolid.withValues(
          alpha: tokens.brightness == Brightness.light ? 0.5 : 0.28,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: tokens.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                name,
                style: tokens.controlStyle.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                tag,
                style: tokens.captionStyle.copyWith(
                  color: tokens.muted,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
