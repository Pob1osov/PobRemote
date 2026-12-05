import 'package:material_ui/material_ui.dart';

import 'lens_kit_glass.dart';
import 'lens_kit_icons.dart';
import 'lens_kit_tokens.dart';
import 'lens_search.dart';

/// 光学记录表里的一行记录。
class LensRecord {
  const LensRecord({
    required this.id,
    required this.title,
    required this.category,
    required this.date,
    required this.duration,
    this.progress = 1,
    this.color,
    this.icon,
    this.symbol,
  });

  final String id;
  final String title;
  final String category;
  final String date;
  final String duration;

  /// 0..1 的完成度。
  final double progress;
  final Color? color;
  final String? icon;
  final String? symbol;
}

/// 光学记录表：搜索 + 表头 + 玻璃行 + 内嵌进度 + 分页 + 细节提示。
class LensRecordsTable extends StatefulWidget {
  const LensRecordsTable({
    super.key,
    required this.label,
    required this.records,
    this.searchPlaceholder = '搜索记录',
    this.emptyLabel = '没有匹配记录',
    this.insight = '选择一条记录，查看它的细节。',
    this.pageSize = 8,
    this.onSelect,
    this.tokens,
  });

  final String label;
  final List<LensRecord> records;
  final String searchPlaceholder;
  final String emptyLabel;
  final String insight;
  final int pageSize;
  final ValueChanged<LensRecord>? onSelect;
  final LensKitTokens? tokens;

  @override
  State<LensRecordsTable> createState() => _LensRecordsTableState();
}

class _LensRecordsTableState extends State<LensRecordsTable> {
  static const List<int> _flex = <int>[30, 17, 15, 24, 14];

  String _query = '';
  int _page = 0;
  String? _selectedId;
  String? _hoverId;

  List<LensRecord> get _filtered {
    if (_query.trim().isEmpty) {
      return widget.records;
    }
    final String needle = _query.trim().toLowerCase();
    return widget.records
        .where(
          (LensRecord r) =>
              r.title.toLowerCase().contains(needle) ||
              r.category.toLowerCase().contains(needle) ||
              r.date.toLowerCase().contains(needle),
        )
        .toList();
  }

  void _selectRecord(LensRecord record) {
    setState(() => _selectedId = record.id);
    widget.onSelect?.call(record);
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final List<LensRecord> rows = _filtered;
    final int pages =
        rows.isEmpty ? 1 : ((rows.length - 1) ~/ widget.pageSize + 1);
    final int page = _page.clamp(0, pages - 1);
    final int start = page * widget.pageSize;
    final int end = (start + widget.pageSize).clamp(0, rows.length);
    final List<LensRecord> pageRows =
        rows.isEmpty ? const <LensRecord>[] : rows.sublist(start, end);
    final LensRecord? selectedRecord = widget.records
        .where((LensRecord r) => r.id == _selectedId)
        .cast<LensRecord?>()
        .firstWhere((LensRecord? r) => true, orElse: () => null);

    return Semantics(
      container: true,
      label: widget.label,
      child: Container(
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: _boardGradient(t),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: t.highlight.withValues(alpha: 0.6),
              blurRadius: 1,
              offset: const Offset(0, 1),
            ),
            BoxShadow(
              color: t.shadowColor.withValues(alpha: 0.28),
              blurRadius: 34,
              spreadRadius: -28,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                SizedBox(
                  width: 320,
                  child: LensSearch(
                    label: widget.searchPlaceholder,
                    placeholder: widget.searchPlaceholder,
                    tokens: t,
                    onChange: (String value) =>
                        setState(() {
                          _query = value;
                          _page = 0;
                        }),
                  ),
                ),
                const SizedBox(width: 20),
                Text(
                  '共 ${widget.records.length} 条',
                  style: t.captionStyle.copyWith(
                    color: t.muted,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < _flex.length; i++)
                    Expanded(
                      flex: _flex[i],
                      child: Text(
                        const <String>['记录', '分类', '日期', '时长', '进度'][i],
                        style: t.captionStyle.copyWith(
                          color: t.muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (pageRows.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 46),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.highlight.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  widget.emptyLabel,
                  style: t.controlStyle.copyWith(color: t.muted),
                ),
              )
            else
              for (final LensRecord record in pageRows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _RecordRow(
                    record: record,
                    tokens: t,
                    flex: _flex,
                    selected: record.id == _selectedId,
                    hovered: record.id == _hoverId,
                    onEnter: () => setState(() => _hoverId = record.id),
                    onExit: () => setState(() => _hoverId = null),
                    onSelect: () => _selectRecord(record),
                  ),
                ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    selectedRecord == null
                        ? widget.insight
                        : '${selectedRecord.title} · ${selectedRecord.date} · ${selectedRecord.duration}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.captionStyle.copyWith(
                      color: t.muted,
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  rows.isEmpty ? '0 / 0' : '${start + 1}–$end / ${rows.length}',
                  style: t.captionStyle.copyWith(
                    color: t.muted,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _PagerButton(
                  tokens: t,
                  label: '上一页',
                  icon: LensGlyph.arrowRight,
                  flip: true,
                  enabled: page > 0,
                  onPress: () => setState(() => _page = page - 1),
                ),
                const SizedBox(width: 8),
                _PagerButton(
                  tokens: t,
                  label: '下一页',
                  icon: LensGlyph.arrowRight,
                  enabled: page < pages - 1,
                  onPress: () => setState(() => _page = page + 1),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  LinearGradient _boardGradient(LensKitTokens t) {
    if (t.brightness == Brightness.light) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFFDFEDE5),
          Color(0xFFE0E8EE),
          Color(0xFFE9E3ED),
          Color(0xFFECE9DC),
        ],
        stops: <double>[0, 0.44, 0.78, 1],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        t.surfaceSolid,
        Color.lerp(t.surfaceSolid, t.stageBg, 0.55)!,
        t.stageBg,
        Color.lerp(t.stageBg, t.accent, 0.08)!,
      ],
      stops: const <double>[0, 0.44, 0.78, 1],
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.record,
    required this.tokens,
    required this.flex,
    required this.selected,
    required this.hovered,
    required this.onEnter,
    required this.onExit,
    required this.onSelect,
  });

  final LensRecord record;
  final LensKitTokens tokens;
  final List<int> flex;
  final bool selected;
  final bool hovered;
  final VoidCallback onEnter;
  final VoidCallback onExit;
  final VoidCallback onSelect;

  Color get _color {
    if (record.color != null) {
      return record.color!;
    }
    switch (record.category) {
      case '阅读':
        return LensKitTokens.categoryReading;
      case '制作':
        return LensKitTokens.categoryBuilding;
      case '整理':
        return LensKitTokens.categoryPlanning;
      default:
        return LensKitTokens.categoryDesign;
    }
  }

  String get _icon {
    if (record.icon != null) {
      return record.icon!;
    }
    switch (record.category) {
      case '阅读':
        return LensGlyph.book;
      case '制作':
        return LensGlyph.cube;
      case '整理':
        return LensGlyph.list;
      default:
        return LensGlyph.pen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = tokens;
    final Color color = _color;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onEnter(),
      onExit: (_) => onExit(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelect,
        child: LensGlass(
          tokens: t,
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          tint: selected
              ? t.success.withValues(alpha: 0.16)
              : hovered
                  ? t.highlight.withValues(alpha: 0.35)
                  : null,
          borderColor: selected
              ? t.success.withValues(alpha: 0.45)
              : null,
          child: Row(
            children: <Widget>[
              Expanded(
                flex: flex[0],
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 32,
                      height: 34,
                      margin: const EdgeInsets.only(right: 11),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            Colors.white.withValues(alpha: 0.64),
                            color.withValues(alpha: 0.42),
                            Colors.white.withValues(alpha: 0.2),
                          ],
                          stops: const <double>[0, 0.6, 1],
                        ),
                        border: Border.all(
                          color: color.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Center(
                        child: LensIcon(
                          _icon,
                          size: 19,
                          color: Color.lerp(color, t.text, 0.55),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.controlStyle.copyWith(
                              color: t.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            record.symbol ?? record.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.captionStyle.copyWith(
                              color: t.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: flex[1],
                child: Text(
                  record.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.captionStyle.copyWith(color: t.muted),
                ),
              ),
              Expanded(
                flex: flex[2],
                child: Text(
                  record.date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.captionStyle.copyWith(color: t.muted),
                ),
              ),
              Expanded(
                flex: flex[3],
                child: Text(
                  record.duration,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.captionStyle.copyWith(
                    color: t.text,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: flex[4],
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _MiniProgress(
                        value: record.progress,
                        color: color,
                        tokens: t,
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 84,
                      height: 36,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Semantics(
                          button: true,
                          label: '查看 ${record.title}',
                          child: GestureDetector(
                            onTap: onSelect,
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: t.surfaceSolid.withValues(alpha: 0.82),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    '查看',
                                    style: t.captionStyle.copyWith(
                                      color: t.success,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  LensIcon(
                                    LensGlyph.arrowRight,
                                    size: 15,
                                    color: t.success,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniProgress extends StatelessWidget {
  const _MiniProgress({
    required this.value,
    required this.color,
    required this.tokens,
  });

  final double value;
  final Color color;
  final LensKitTokens tokens;

  @override
  Widget build(BuildContext context) {
    final double fraction = value.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          height: 16,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: tokens.glassBorder.withValues(alpha: 0.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: tokens.shadowColor.withValues(alpha: 0.12),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction == 0 ? 0.01 : fraction,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.72),
                      Color.lerp(color, Colors.white, 0.45)!,
                      color,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${(fraction * 100).round()}%',
          style: tokens.captionStyle.copyWith(
            fontSize: 11,
            color: Color.lerp(tokens.success, tokens.text, 0.35),
          ),
        ),
      ],
    );
  }
}

class _PagerButton extends StatelessWidget {
  const _PagerButton({
    required this.tokens,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onPress,
    this.flip = false,
  });

  final LensKitTokens tokens;
  final String label;
  final String icon;
  final bool enabled;
  final VoidCallback onPress;
  final bool flip;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTap: enabled ? onPress : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tokens.surfaceSolid.withValues(alpha: 0.7),
              border: Border.all(color: tokens.glassBorder),
            ),
            child: RotatedBox(
              quarterTurns: flip ? 2 : 0,
              child: LensIcon(icon, size: 17, color: tokens.text),
            ),
          ),
        ),
      ),
    );
  }
}
