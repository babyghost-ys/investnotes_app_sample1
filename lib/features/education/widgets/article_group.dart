import 'package:cupertino_ui/cupertino_ui.dart';

import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/core/l10n/terms.dart';
import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';
import 'package:investnotes_app_sample1/core/widgets/payoff_glyph.dart';
import 'package:investnotes_app_sample1/domain/models/article.dart';
import 'package:investnotes_app_sample1/domain/models/note_enums.dart';
import 'package:investnotes_app_sample1/features/education/widgets/article_card.dart';
import 'package:investnotes_app_sample1/features/education/widgets/article_strip.dart';
import 'package:investnotes_app_sample1/features/home/widgets/type_tile.dart';

/// One family's articles: its payoff and code, then its articles in a grid
/// whose cards in a row share one height. A family with more articles than
/// one row holds shows them in a row that scrolls sideways instead.
class ArticleGroup extends StatelessWidget {
  const ArticleGroup({
    super.key,
    required this.type,
    required this.articles,
    required this.words,
    required this.general,
    required this.onOpen,
    this.margin = EdgeInsets.zero,
  });

  final NoteType type;
  final List<Article> articles;
  final EducationSemantics words;
  final GeneralLocale general;
  final void Function(Article) onOpen;

  /// The page's side margins. The heading and the grid keep inside them; a
  /// sideways row scrolls under them, to the window's edges.
  final EdgeInsets margin;

  static const _gap = 12.0;

  /// Two columns on a phone, three once the content is wide.
  static int _columns(double content) => content >= 900 ? 3 : 2;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        label: type.title(general),
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12) + margin,
          child: Row(
            children: [
              PayoffGlyph(
                payoff: TypeTile.shapeOf(type),
                color: KeelColors.azure.of(context),
                baseline: KeelColors.hairline.of(context),
                size: 30,
                strokeWidth: 2.5,
              ),
              const SizedBox(width: 10),
              Text(
                type.code,
                style: TextStyle(
                  color: KeelColors.ink.of(context),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
      ),
      LayoutBuilder(
        builder: (context, box) {
          final content = box.maxWidth - margin.horizontal;
          final columns = _columns(content);
          if (articles.length > columns) {
            return ArticleStrip(
              // Each family's row keeps its own place.
              key: PageStorageKey('articles-${type.name}'),
              articles: articles,
              words: words,
              onOpen: onOpen,
              columns: columns,
              margin: margin,
              gap: _gap,
            );
          }
          final column = (content - _gap * (columns - 1)) / columns;
          return _grid(columns, column);
        },
      ),
    ],
  );

  Widget _grid(int columns, double column) {
    return Padding(
      padding: margin,
      child: Column(
        children: [
          for (var i = 0; i < articles.length; i += columns)
            () {
              final row = articles.skip(i).take(columns).toList();
              // A short row's cards widen to fill it; their controls
              // keep one column's width, aligned with the rows above.
              final pill = row.length < columns
                  ? column - ArticleCard.padding * 2
                  : null;
              return Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : _gap),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (j, a) in row.indexed) ...[
                        if (j > 0) const SizedBox(width: _gap),
                        Expanded(
                          child: ArticleCard(
                            article: a,
                            words: words,
                            pillWidth: pill,
                            onOpen: () => onOpen(a),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}
