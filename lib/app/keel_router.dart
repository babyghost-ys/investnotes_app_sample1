import 'package:flutter_native_widgets/flutter_native_widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:investnotes_app_sample1/app/keel_page.dart';
import 'package:investnotes_app_sample1/app/keel_routes.dart';
import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/core/l10n/terms.dart';
import 'package:investnotes_app_sample1/core/widgets/page_loader.dart';
import 'package:investnotes_app_sample1/core/widgets/split_detail_page.dart';
import 'package:investnotes_app_sample1/domain/models/article.dart';
import 'package:investnotes_app_sample1/domain/models/explainer.dart';
import 'package:investnotes_app_sample1/domain/models/note_enums.dart';
import 'package:investnotes_app_sample1/features/compare/view/compare_page.dart';
import 'package:investnotes_app_sample1/features/downloads/view/downloads_page.dart';
import 'package:investnotes_app_sample1/features/finder/view/finder_page.dart';
import 'package:investnotes_app_sample1/features/issued/view/issued_page.dart';
import 'package:investnotes_app_sample1/features/finder/view/finder_results_page.dart';
import 'package:investnotes_app_sample1/features/offerings/bloc/offerings_bloc.dart';
import 'package:investnotes_app_sample1/features/finder/widgets/finder_results_skeleton.dart';
import 'package:investnotes_app_sample1/features/education/view/article_page.dart';
import 'package:investnotes_app_sample1/features/education/view/education_search_page.dart';
import 'package:investnotes_app_sample1/features/education/view/explainer_page.dart';
import 'package:investnotes_app_sample1/features/saved/view/saved_page.dart';
import 'package:investnotes_app_sample1/features/saved/widgets/saved_skeleton.dart';
import 'package:investnotes_app_sample1/features/product/view/product_page.dart';
import 'package:investnotes_app_sample1/features/search/view/search_page.dart';
import 'package:investnotes_app_sample1/features/session/bloc/biometric_bloc.dart';
import 'package:investnotes_app_sample1/features/session/view/biometric_settings_page.dart';
import 'package:investnotes_app_sample1/features/session/view/sign_in_route.dart';
import 'package:investnotes_app_sample1/features/settings/view/settings_page.dart';
import 'package:investnotes_app_sample1/features/shell/view/shell_page.dart';

/// Keel's routes. The shell is the root; every other page is pushed over
/// it as an [NativePage], so iOS keeps the native push and swipe-back.
GoRouter keelRouter() => GoRouter(
  routes: [
    GoRoute(
      path: KeelRoutes.home,
      builder: (context, state) => const ShellPage(),
      routes: [
        GoRoute(
          path: 'offering/:id',
          pageBuilder: (context, state) =>
              _productPage(state, isOffering: true),
        ),
        GoRoute(
          path: 'note/:id',
          pageBuilder: (context, state) =>
              _productPage(state, isOffering: false),
        ),
        GoRoute(
          path: 'compare',
          pageBuilder: (context, state) {
            // Pushed on a single pane by Issued, which splits: the page
            // hands over to that split when the window widens.
            final opening = state.extra as CompareOpening?;
            return NativePage<void>(
              key: state.pageKey,
              name: state.matchedLocation,
              animated: !(opening?.inPlace ?? false),
              child: opening == null
                  ? const ComparePage()
                  : SplitDetailPage(
                      onSplit: opening.select,
                      storageKey: IssuedPage.compareKey,
                      child: const ComparePage(),
                    ),
            );
          },
        ),
        GoRoute(
          path: 'article/:id',
          pageBuilder: (context, state) {
            // Handed over whole by the list that opened it: a downloaded
            // article opens with no connection.
            final article = state.extra! as Article;
            return keelPage(
              state,
              namespaces: const [Locales.general],
              title: (_) => article.type.code,
              semanticTitle: (locale) =>
                  article.type.title(locale[0] as GeneralLocale),
              child: ArticlePage(article: article),
            );
          },
        ),
        GoRoute(
          path: 'explainer/:id',
          pageBuilder: (context, state) {
            final explainer = state.extra! as Explainer;
            final type = explainer.payoff.type;
            return keelPage(
              state,
              namespaces: const [Locales.general],
              title: (_) => type.code,
              semanticTitle: (locale) => type.title(locale[0] as GeneralLocale),
              child: ExplainerPage(explainer: explainer),
            );
          },
        ),
        GoRoute(
          path: 'education/search',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.education],
            title: (locale) =>
                (locale[0] as EducationLocale).labels.searchTitle,
            child: const EducationSearchPage(),
          ),
        ),
        GoRoute(
          path: 'search',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.search],
            title: (locale) => (locale[0] as SearchLocale).labels.title,
            // Nothing to load before typing: the field shows at once.
            child: const SearchPage(),
          ),
        ),
        GoRoute(
          path: 'saved',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.saved],
            title: (locale) => (locale[0] as SavedLocale).labels.title,
            child: const PageLoader<OfferingsBloc, OfferingsState>(
              skeleton: SavedSkeleton(),
              load: requestOfferings,
              child: SavedPage(),
            ),
          ),
        ),
        GoRoute(
          path: 'downloads',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.downloads],
            title: (locale) => (locale[0] as DownloadsLocale).labels.title,
            // Kept on the device: nothing to wait for.
            child: const DownloadsPage(),
          ),
        ),
        GoRoute(
          path: 'finder/step/:step',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.finder],
            title: (locale) => (locale[0] as FinderLocale).labels.title,
            child: FinderPage(step: int.parse(state.pathParameters['step']!)),
          ),
        ),
        GoRoute(
          path: 'finder/results',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.finder],
            title: (locale) => (locale[0] as FinderLocale).labels.resultsTitle,
            actions: (locale) => [
              NativeAppBarAction(
                icon: const NativeIcon(
                  sfSymbol: 'checkmark',
                  icon: CupertinoIcons.checkmark,
                ),
                label: (locale[0] as FinderLocale).semantics.done,
                onPressed: () => context.go(KeelRoutes.home),
              ),
            ],
            child: const PageLoader<OfferingsBloc, OfferingsState>(
              skeleton: FinderResultsSkeleton(),
              load: requestOfferings,
              child: FinderResultsPage(),
            ),
          ),
        ),
        GoRoute(
          path: 'settings',
          pageBuilder: (context, state) => keelPage(
            state,
            namespaces: const [Locales.settings],
            title: (locale) => (locale[0] as SettingsLocale).labels.title,
            child: const SettingsPage(),
          ),
        ),
        GoRoute(
          path: 'settings/biometric',
          pageBuilder: (context, state) => keelPage(
            state,
            // Face ID and Touch ID are called so in every language.
            namespaces: const [],
            title: (_) =>
                context.read<BiometricBloc>().state.kind?.title ?? 'Face ID',
            child: const BiometricSettingsPage(),
          ),
        ),
        registerRoute(path: 'register'),
        signInRoute(path: 'sign-in', sheet: false),
        biometricSignInRoute(path: 'sign-in-biometric', sheet: false),
      ],
    ),
  ],
);

/// A note's page, open or issued, fetched as it opens. The page carries its
/// own scaffold for its bookmark.
NativePage<void> _productPage(GoRouterState state, {required bool isOffering}) {
  final extra = state.extra;
  // Pushed on a single pane by a list that splits: the page hands over to
  // that split when the window widens.
  final opening = extra is SplitOpening ? extra : null;
  final id = state.pathParameters['id']!;
  final page = ProductPage(
    id: id,
    isOffering: isOffering,
    type: opening?.type ?? extra as NoteType?,
  );
  return NativePage<void>(
    key: state.pageKey,
    name: state.matchedLocation,
    animated: !(opening?.inPlace ?? false),
    child: opening == null
        ? page
        : SplitDetailPage(
            onSplit: opening.select,
            // As the lists key the note beside them.
            storageKey: ValueKey(id),
            child: page,
          ),
  );
}
