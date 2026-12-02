import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:keel_localisation/keel_localisation.dart';

import 'package:investnotes_app_sample1/core/formatting/formats.dart';
import 'package:investnotes_app_sample1/core/formatting/spoken.dart';
import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/core/l10n/terms.dart';
import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';
import 'package:investnotes_app_sample1/core/widgets/bone.dart';
import 'package:investnotes_app_sample1/core/widgets/empty_state.dart';
import 'package:investnotes_app_sample1/core/widgets/payoff_glyph.dart';
import 'package:investnotes_app_sample1/core/widgets/skeleton_pulse.dart';
import 'package:investnotes_app_sample1/domain/models/issued_note.dart';
import 'package:investnotes_app_sample1/domain/models/note_enums.dart';
import 'package:investnotes_app_sample1/domain/models/payoff.dart';
import 'package:investnotes_app_sample1/domain/models/product.dart';
import 'package:investnotes_app_sample1/features/compare/widgets/compare_column_head.dart';

/// One column of the comparison: the note from the list, known at once, and
/// its full terms, null while they are on their way.
typedef CompareColumn = ({IssuedNote note, Product? product});

/// The ticked notes side by side, as a table: the names of the lines in a
/// column fixed at the left, each note in a column of its own, and the
/// notes' names held along the top. The notes' columns move sideways
/// together beneath their names, while the line names stay put; everything
/// below the names moves up and down together.
///
/// Lines take turns on a tint, so a value is easy to follow across. Where
/// the notes differ, the line's name takes the accent and its values full
/// ink; where they agree, the line recedes. With [differencesOnly], only
/// the lines where they differ are kept.
class CompareTable extends StatefulWidget implements LocalisationConsumer {
  const CompareTable({
    super.key,
    required this.columns,
    required this.differencesOnly,
    required this.onOpen,
    required this.onRemove,
  });

  final List<CompareColumn> columns;
  final bool differencesOnly;
  final ValueChanged<IssuedNote> onOpen;
  final ValueChanged<IssuedNote> onRemove;

  @override
  List<String> get namespaces => const [
    Locales.issued,
    Locales.product,
    Locales.general,
  ];

  @override
  State<CompareTable> createState() => _CompareTableState();
}

class _CompareTableState extends State<CompareTable> {
  /// The fixed column of line names.
  static const _labelWidth = 140.0;

  /// Narrower than this, a note's values wrap too often to read across.
  static const _minColumn = 150.0;

  /// Room for a value on two lines.
  static const _lineHeight = 50.0;
  static const _headHeight = 72.0;
  static const _inset = 16.0;
  static const _gapBelowBar = 16.0;

  /// The names along the top and the values below them scroll sideways as
  /// one: either can be dragged, and the other follows.
  final _headAcross = ScrollController();
  final _bodyAcross = ScrollController();
  bool _following = false;

  @override
  void initState() {
    super.initState();
    _headAcross.addListener(() => _follow(_headAcross, _bodyAcross));
    _bodyAcross.addListener(() => _follow(_bodyAcross, _headAcross));
  }

  void _follow(ScrollController leader, ScrollController follower) {
    if (_following || !follower.hasClients) return;
    if (follower.offset == leader.offset) return;
    _following = true;
    follower.jumpTo(leader.offset);
    _following = false;
  }

  @override
  void dispose() {
    _headAcross.dispose();
    _bodyAcross.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LocalisedBuilder(
    consumer: widget,
    builder: (context, locale) => _build(
      context,
      locale[0] as IssuedLocale,
      locale[1] as ProductLocale,
      locale[2] as GeneralLocale,
    ),
  );

  Widget _build(
    BuildContext context,
    IssuedLocale issued,
    ProductLocale product,
    GeneralLocale general,
  ) {
    final insets = MediaQuery.paddingOf(context);
    final columns = widget.columns;
    final all = _lines(issued, product, general);
    final lines = widget.differencesOnly
        ? [
            for (final l in all)
              if (l.differs) l,
          ]
        : all;
    final page = KeelColors.page.of(context);
    final tint = Color.alphaBlend(
      KeelColors.mist.of(context).withValues(alpha: 0.7),
      page,
    );
    Color stripe(int line) => line.isEven ? tint : page;
    return ColoredBox(
      color: page,
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeBottom: true,
        removeLeft: true,
        removeRight: true,
        child: LayoutBuilder(
          builder: (context, box) {
            final label = _labelWidth + insets.left;
            final room = box.maxWidth - label - insets.right;
            final count = math.max(1, columns.length);
            final column = math.max(_minColumn, room / count);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Clear of the bar above, as the list and the note keep.
                SizedBox(height: insets.top + _gapBelowBar),
                SizedBox(
                  height: _headHeight,
                  child: Row(
                    children: [
                      SizedBox(width: label),
                      Expanded(
                        child: _across(
                          _headAcross,
                          insets.right,
                          Row(
                            children: [
                              for (final c in columns)
                                SizedBox(
                                  width: column,
                                  child: CompareColumnHead(
                                    note: c.note,
                                    onOpen: () => widget.onOpen(c.note),
                                    onRemove: () => widget.onRemove(c.note),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: lines.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(top: 56),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: EmptyState(
                              icon: CupertinoIcons.equal_circle,
                              text: issued.semantics.noDifferences,
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          // Kept as the table moves between the pane and
                          // its own page (a Duo folding or unfolding).
                          key: const PageStorageKey('compare'),
                          padding: EdgeInsets.only(bottom: insets.bottom + 24),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: label,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < lines.length; i++)
                                      _labelCell(
                                        context,
                                        lines[i],
                                        stripe(i),
                                        insets.left,
                                      ),
                                  ],
                                ),
                              ),
                              Expanded(
                                // The stripes run on under the strip kept
                                // clear at the right edge.
                                child: ColoredBox(
                                  color: page,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: Column(
                                          children: [
                                            for (
                                              var i = 0;
                                              i < lines.length;
                                              i++
                                            )
                                              Container(
                                                height: _lineHeight,
                                                color: stripe(i),
                                              ),
                                          ],
                                        ),
                                      ),
                                      _across(
                                        _bodyAcross,
                                        insets.right,
                                        Column(
                                          children: [
                                            for (final line in lines)
                                              _valueRow(context, line, column),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// The notes' side of the table, moving sideways. The space kept clear at
  /// the right edge (the Duo's bar strip) is part of what scrolls.
  Widget _across(ScrollController controller, double end, Widget child) =>
      SingleChildScrollView(
        // Its own place in storage, apart from the table's way down.
        key: PageStorageKey(
          identical(controller, _headAcross) ? 'head' : 'body',
        ),
        controller: controller,
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.only(right: end),
        child: child,
      );

  TextStyle _style(BuildContext context, bool differs) => TextStyle(
    color: differs ? KeelColors.ink.of(context) : KeelColors.muted.of(context),
    fontSize: 15,
    height: 1.2,
    fontWeight: differs ? FontWeight.w600 : FontWeight.w400,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  Widget _labelCell(
    BuildContext context,
    _Line line,
    Color background,
    double start,
  ) => Container(
    height: _lineHeight,
    color: background,
    padding: EdgeInsets.only(left: _inset + start, right: 8),
    alignment: Alignment.centerLeft,
    child: Text(
      line.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _style(context, line.differs).copyWith(
        color: line.differs
            ? KeelColors.azure.of(context)
            : KeelColors.muted.of(context),
      ),
    ),
  );

  /// One line's values, on the stripe drawn beneath them.
  Widget _valueRow(BuildContext context, _Line line, double column) {
    final style = _style(context, line.differs);
    return SizedBox(
      height: _lineHeight,
      child: Row(
        children: [
          for (final cell in line.cells)
            SizedBox(
              width: column,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: switch (cell) {
                    null => const SkeletonPulse(
                      child: Bone.text(size: 15, width: 64),
                    ),
                    final c => c.build(context, style),
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<_Line> _lines(
    IssuedLocale issued,
    ProductLocale product,
    GeneralLocale general,
  ) {
    final f = Formats(general);
    final words = issued.labels;
    final na = issued.semantics.notApplicable;

    _Line text(
      String label,
      String? Function(Product p) read, {
      String Function(Product p)? spoken,
    }) => _Line(label, [
      for (final c in widget.columns)
        switch (c.product) {
          null => null,
          final p => _TextCell(read(p), spoken: spoken?.call(p), na: na),
        },
    ]);

    return [
      // From the list, so it shows before the terms arrive.
      _Line(words.rowReturn, [
        for (final c in widget.columns)
          _ReturnCell(
            c.note.change,
            text: f.percent(c.note.change, signed: true),
            spoken: Spoken(general).change(c.note.change),
          ),
      ]),
      _Line(product.labels.payoff, [
        for (final c in widget.columns)
          c.product == null ? null : _PayoffCell(c.product!.payoff),
      ]),
      text(
        words.rowType,
        (p) => p.type.code,
        spoken: (p) => p.type.title(general),
      ),
      text(words.rowUnderlying, (p) => p.underlying),
      text(
        words.rowParticipation,
        (p) => p.type == NoteType.auto ? null : f.times(p.payoff.participation),
      ),
      text(
        words.rowCap,
        (p) => p.type == NoteType.auto
            ? null
            : p.payoff.cap == null
            ? words.none
            : f.percent(p.payoff.cap!),
      ),
      text(words.rowProtection, (p) {
        final o = p.payoff;
        return switch (p.type) {
          NoteType.mld || NoteType.ppn => product.labels.fullPrincipal,
          NoteType.par => product.labels.buffer(value: f.percent(o.buffer)),
          NoteType.auto => product.labels.barrier(value: f.percent(o.barrier)),
        };
      }),
      text(
        words.rowCoupon,
        (p) => p.type == NoteType.auto ? f.percent(p.payoff.coupon) : null,
      ),
      text(
        words.rowPrice,
        (p) => p.price == null ? null : f.fixed(p.price!),
        spoken: (p) => p.price == null
            ? na
            : product.semantics.price(value: f.fixed(p.price!)),
      ),
      text(words.rowStatus, (p) => p.status?.title(general)),
      text(words.rowIssued, (p) => f.shortDate(p.issueDate)),
      text(words.rowMatures, (p) => f.shortDate(p.maturity)),
      text(words.rowTerm, (p) => f.years(p.termYears)),
      text(words.rowCurrency, (p) => p.currency.code),
      text(words.rowRegion, (p) => p.region.title(general)),
      text(words.rowAssetClass, (p) => p.assetClass.title(general)),
      text(words.rowFundserv, (p) => p.fundserv),
    ];
  }
}

/// One of the notes' figures or terms across every column.
class _Line {
  const _Line(this.label, this.cells);

  final String label;

  /// One per column; null while that note's terms are on their way.
  final List<_Cell?> cells;

  /// The notes whose terms have arrived do not all agree here.
  bool get differs =>
      {
        for (final c in cells)
          if (c != null) c.key,
      }.length >
      1;
}

sealed class _Cell {
  const _Cell();

  /// What the cell says, compared across columns.
  Object? get key;

  Widget build(BuildContext context, TextStyle style);
}

class _TextCell extends _Cell {
  const _TextCell(this.text, {required this.na, this.spoken});

  /// Null where the term does not apply to the note.
  final String? text;
  final String na;
  final String? spoken;

  @override
  Object? get key => text;

  @override
  Widget build(BuildContext context, TextStyle style) => Text(
    text ?? '—',
    semanticsLabel: text == null ? na : spoken,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: style,
  );
}

/// How the note has done since issue, coloured as in the list.
class _ReturnCell extends _Cell {
  const _ReturnCell(this.change, {required this.text, required this.spoken});

  final double change;
  final String text;
  final String spoken;

  @override
  Object? get key => text;

  @override
  Widget build(BuildContext context, TextStyle style) => Text(
    text,
    semanticsLabel: spoken,
    maxLines: 1,
    style: style.copyWith(
      color: change < 0
          ? KeelColors.loss.of(context)
          : KeelColors.azure.of(context),
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// The payoff's shape: one note family tells from another at a glance.
class _PayoffCell extends _Cell {
  const _PayoffCell(this.payoff);

  final Payoff payoff;

  @override
  Object? get key => payoff;

  @override
  Widget build(BuildContext context, TextStyle style) => PayoffGlyph(
    payoff: payoff,
    color: KeelColors.azure.of(context),
    baseline: KeelColors.mistDeep.of(context),
    strokeWidth: 2,
    size: 28,
  );
}
