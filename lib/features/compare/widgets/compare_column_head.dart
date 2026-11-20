import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:keel_localisation/keel_localisation.dart';

import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';
import 'package:investnotes_app_sample1/core/widgets/round_icon_button.dart';
import 'package:investnotes_app_sample1/domain/models/issued_note.dart';

/// One note at the head of its column: its name, centred, which opens the
/// note, and in the corner the control that takes it out of the comparison.
class CompareColumnHead extends StatelessWidget
    implements LocalisationConsumer {
  const CompareColumnHead({
    super.key,
    required this.note,
    required this.onOpen,
    required this.onRemove,
  });

  final IssuedNote note;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  List<String> get namespaces => const [Locales.issued, Locales.general];

  @override
  Widget build(BuildContext context) => LocalisedBuilder(
    consumer: this,
    builder: (context, locale) =>
        _build(context, locale[0] as IssuedLocale, locale[1] as GeneralLocale),
  );

  Widget _build(
    BuildContext context,
    IssuedLocale issued,
    GeneralLocale general,
  ) => Stack(
    children: [
      // The name, centred over its column; clear of the corner control.
      Positioned.fill(
        child: Semantics(
          button: true,
          label: general.semantics.openItem(name: note.name),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onOpen();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 24, 4),
              child: Center(
                child: Text(
                  note.name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: KeelColors.azure.of(context),
                    fontSize: 14,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        top: 6,
        right: 0,
        child: RoundIconButton(
          icon: CupertinoIcons.xmark,
          label: issued.semantics.compareRemove(name: note.name),
          foreground: KeelColors.muted.of(context),
          size: 26,
          iconSize: 11,
          onPressed: onRemove,
        ),
      ),
    ],
  );
}
