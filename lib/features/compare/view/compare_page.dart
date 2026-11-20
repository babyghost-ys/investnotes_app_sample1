import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_native_widgets/flutter_native_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:keel_localisation/keel_localisation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';
import 'package:investnotes_app_sample1/features/compare/widgets/compare_view.dart';
import 'package:investnotes_app_sample1/features/issued/bloc/issued_bloc.dart';
import 'package:investnotes_app_sample1/features/product/view/product_page.dart';

/// What Issued hands the comparison it pushes on a single pane: how to show
/// the comparison beside the list instead, so the page can hand over to the
/// split when the window widens (a Duo unfolding); and whether the page
/// appears in place, taking over from a split that collapsed (a Duo
/// folding), rather than sliding in.
typedef CompareOpening = ({VoidCallback select, bool inPlace});

/// The ticked notes compared on a page of their own: on an iPhone, or a
/// folded Duo. Goes back to the list once fewer than two are left.
class ComparePage extends StatelessWidget implements LocalisationConsumer {
  const ComparePage({super.key});

  @override
  List<String> get namespaces => const [Locales.issued];

  @override
  Widget build(BuildContext context) => BlocListener<IssuedBloc, IssuedState>(
    listenWhen: (before, now) => before.canCompare && !now.canCompare,
    listener: (context, _) {
      if (ModalRoute.of(context)?.isCurrent == true && context.canPop()) {
        context.pop();
      }
    },
    child: LocalisedBuilder(
      consumer: this,
      builder: (context, locale) => _build(context, locale[0] as IssuedLocale),
    ),
  );

  Widget _build(BuildContext context, IssuedLocale issued) {
    final differencesOnly = context.select<IssuedBloc, bool>(
      (b) => b.state.differencesOnly,
    );
    return NativeScaffold(
      extendBody: true,
      backgroundColor: KeelColors.page.of(context),
      appBar: NativeAppBar(
        title: issued.labels.compare,
        actions: [
          differencesAction(context, on: differencesOnly, issued: issued),
        ],
      ),
      body: CompareView(onOpen: (note) => openNote(context, note)),
    );
  }
}

/// The bar button that keeps only the lines where the notes differ, or
/// brings every line back.
NativeAppBarAction differencesAction(
  BuildContext context, {
  required bool on,
  required IssuedLocale issued,
}) => NativeAppBarAction(
  icon: NativeIcon(
    sfSymbol: on ? 'notequal.circle.fill' : 'notequal.circle',
    icon: on ? Icons.difference : Icons.difference_outlined,
  ),
  label: on ? issued.semantics.showAllLines : issued.semantics.differencesOnly,
  onPressed: () =>
      context.read<IssuedBloc>().add(const IssuedDifferencesToggled()),
);

/// The bar button that puts away the comparison beside the list, bringing
/// back the note it took the place of.
NativeAppBarAction compareCloseAction(
  BuildContext context, {
  required IssuedLocale issued,
}) => NativeAppBarAction(
  icon: const NativeIcon(sfSymbol: 'xmark', icon: Icons.close),
  label: issued.semantics.compareClose,
  onPressed: () =>
      context.read<IssuedBloc>().add(const IssuedComparingShown(false)),
);
