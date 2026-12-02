import 'package:cupertino_ui/cupertino_ui.dart';

import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/domain/models/article.dart';
import 'package:investnotes_app_sample1/features/education/widgets/article_card.dart';
import 'package:investnotes_app_sample1/features/education/widgets/article_strip_dots.dart';
import 'package:investnotes_app_sample1/features/education/widgets/article_strip_physics.dart';

/// A family's articles in one row that scrolls sideways, for a family with
/// more of them than one row of its grid holds. Cards keep the grid's
/// column width and share one height; the row comes to rest with a card at
/// its leading edge, and the dots below say where in the row it is.
///
/// The row runs to the window's side edges, under whatever the page keeps
/// its content clear of ([margin]): a camera housing, the iPhone Duo's
/// strip. Its first card starts and its last card ends inside the margin,
/// so nothing rests under them.
class ArticleStrip extends StatefulWidget {
  const ArticleStrip({
    super.key,
    required this.articles,
    required this.words,
    required this.onOpen,
    required this.columns,
    required this.margin,
    required this.gap,
  });

  final List<Article> articles;
  final EducationSemantics words;
  final void Function(Article) onOpen;

  /// How many cards show side by side, as in the family grids.
  final int columns;

  /// The page's side margins, which the row scrolls under.
  final EdgeInsets margin;
  final double gap;

  @override
  State<ArticleStrip> createState() => _ArticleStripState();
}

class _ArticleStripState extends State<ArticleStrip> {
  final ArticleStripGeometry _geometry = ArticleStripGeometry();

  /// Tells the dots the row was laid out anew; a width change moves the
  /// row's offset without the scroll saying so.
  final ValueNotifier<int> _laidOut = ValueNotifier(0);

  /// Made at the first layout, when the card width is known: the row opens
  /// on the card that last led it.
  ScrollController? _scroll;

  /// The card at the row's leading edge, as the person last left it. Only
  /// their own swipes move it: when the window changes width (a Duo folds
  /// or unfolds) the scroll view starts over at an offset that falls on no
  /// card's edge, and comes to rest wherever that happens to be nearest.
  int? _leading;
  bool _swiping = false;

  @override
  void dispose() {
    _scroll?.dispose();
    _laidOut.dispose();
    super.dispose();
  }

  /// Kept with the page as well, for when the row itself is built anew.
  int _kept(int stops) {
    final kept = PageStorage.maybeOf(context)?.readState(context);
    return (kept is int ? kept : 0).clamp(0, stops - 1);
  }

  bool _scrolled(ScrollNotification scroll, double step) {
    if (scroll.metrics.axis != Axis.horizontal || step <= 0) return false;
    if (scroll is ScrollStartNotification && scroll.dragDetails != null) {
      _swiping = true;
    } else if (scroll is ScrollEndNotification && _swiping) {
      _swiping = false;
      final leading = (scroll.metrics.pixels / step).round();
      _leading = leading;
      PageStorage.maybeOf(context)?.writeState(context, leading);
    }
    return false;
  }

  /// Puts the leading card back at the row's leading edge, once the row
  /// has been laid out at its new width.
  void _settle(int leading, double step) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final scroll = _scroll;
      if (!mounted || scroll == null || !scroll.hasClients) return;
      final position = scroll.position;
      final rest = (leading * step).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((rest - position.pixels).abs() > 0.5) scroll.jumpTo(rest);
      _laidOut.value++;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final gap = widget.gap;
      final content = box.maxWidth - widget.margin.horizontal;
      final card = (content - gap * (widget.columns - 1)) / widget.columns;
      final step = card + gap;
      // The places the row rests: one for each card that can lead it.
      final stops = widget.articles.length - widget.columns + 1;
      final leading = (_leading ??= _kept(stops)).clamp(0, stops - 1);
      if (_geometry.step != step) {
        _geometry.step = step;
        _settle(leading, step);
      }
      final scroll = _scroll ??= ScrollController(
        initialScrollOffset: leading * step,
        keepScrollOffset: false,
      );
      return Column(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (scroll) => _scrolled(scroll, step),
            child: SingleChildScrollView(
              controller: scroll,
              scrollDirection: Axis.horizontal,
              padding: widget.margin,
              physics: ArticleStripPhysics(
                geometry: _geometry,
                parent: const BouncingScrollPhysics(),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, a) in widget.articles.indexed) ...[
                      if (i > 0) SizedBox(width: gap),
                      SizedBox(
                        width: card,
                        child: ArticleCard(
                          article: a,
                          words: widget.words,
                          onOpen: () => widget.onOpen(a),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ArticleStripDots(
            scroll: scroll,
            laidOut: _laidOut,
            step: step,
            count: stops,
          ),
        ],
      );
    },
  );
}
