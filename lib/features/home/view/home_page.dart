import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:investnotes_app_sample1/app/keel_routes.dart';

import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';
import 'package:investnotes_app_sample1/core/widgets/skeleton_pulse.dart';
import 'package:investnotes_app_sample1/domain/models/loading_phase.dart';
import 'package:investnotes_app_sample1/domain/models/note_enums.dart';
import 'package:investnotes_app_sample1/domain/models/offering.dart';
import 'package:investnotes_app_sample1/features/finder/view/finder_page.dart';
import 'package:investnotes_app_sample1/features/home/widgets/account_banner.dart';
import 'package:investnotes_app_sample1/features/home/widgets/closing_card.dart';
import 'package:investnotes_app_sample1/features/home/widgets/closing_row_skeleton.dart';
import 'package:investnotes_app_sample1/features/home/widgets/finder_banner.dart';
import 'package:investnotes_app_sample1/features/home/widgets/floor_hero.dart';
import 'package:investnotes_app_sample1/features/home/widgets/hero_strip.dart';
import 'package:investnotes_app_sample1/features/home/widgets/type_tile.dart';
import 'package:investnotes_app_sample1/features/offerings/bloc/offerings_bloc.dart';
import 'package:investnotes_app_sample1/features/product/view/product_page.dart';
import 'package:investnotes_app_sample1/features/session/bloc/session_bloc.dart';
import 'package:investnotes_app_sample1/features/shell/bloc/shell_bloc.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, this.onScreen = true});

  /// Whether Home is the tab on screen. Only then is the Duo's strip its
  /// own to draw.
  final bool onScreen;

  @override
  Widget build(BuildContext context) {
    final offerings = context.watch<OfferingsBloc>().state;
    final closing = [...offerings.all]
      ..sort((a, b) => a.closes.compareTo(b.closes));
    final insets = MediaQuery.paddingOf(context);
    // The top half sits behind the hero, so pulling down past it shows
    // more band instead of the page colour.
    // The page runs to the window's side edges, under a camera housing or
    // the Duo's strip: the band and the page colour carry on to the edge,
    // and move there as the page scrolls; everything on them stays clear.
    final sides = EdgeInsets.only(left: insets.left, right: insets.right);
    return HeroStrip(
      enabled: onScreen,
      builder: (context, heroKey) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.5, 0.5],
            colors: [KeelColors.tide.of(context), KeelColors.page.of(context)],
          ),
        ),
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          removeBottom: true,
          removeLeft: true,
          removeRight: true,
          child: _list(context, heroKey, offerings, closing, insets, sides),
        ),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    Key heroKey,
    OfferingsState offerings,
    List<Offering> closing,
    EdgeInsets insets,
    EdgeInsets sides,
  ) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        FloorHero(
          key: heroKey,
          topInset: insets.top,
          sideInsets: sides,
          banner: AccountBanner(
            name: context.select<SessionBloc, String?>((b) => b.state.name),
            onRegister: () async {
              final session = context.read<SessionBloc>();
              final name = await context.push<String>(KeelRoutes.register);
              if (name != null) session.add(SessionSignedIn(name));
            },
          ),
        ),
        ColoredBox(
          color: KeelColors.page.of(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20, 24, 20, 0) + sides,
                child: Column(
                  children: [
                    for (final pair in const [
                      [NoteType.mld, NoteType.ppn],
                      [NoteType.par, NoteType.auto],
                    ]) ...[
                      if (pair.first != NoteType.mld)
                        const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final type in pair) ...[
                              if (type != pair.first) const SizedBox(width: 12),
                              Expanded(
                                child: TypeTile(
                                  type: type,
                                  onTap: () {
                                    context.read<OfferingsBloc>().add(
                                      OfferingsTypeSelected(type),
                                    );
                                    context.read<ShellBloc>().add(
                                      const ShellTabSelected(
                                        ShellTab.offerings,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Offerings closing soon: their shapes while they load.
              if (closing.isEmpty &&
                  offerings.phase == LoadingPhase.loading) ...[
                const SizedBox(height: 28),
                const SkeletonPulse(child: ClosingRowSkeleton()),
              ],
              if (closing.isNotEmpty) ...[
                const SizedBox(height: 28),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20) + sides,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < closing.length && i < 5; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          ClosingCard(
                            offering: closing[i],
                            onTap: () => openOffering(context, closing[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20) + sides,
                child: FinderBanner(onTap: () => startFinder(context)),
              ),
              SizedBox(height: insets.bottom + 32),
            ],
          ),
        ),
      ],
    );
  }
}
