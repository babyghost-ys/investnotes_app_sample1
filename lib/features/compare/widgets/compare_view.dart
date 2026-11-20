import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:investnotes_app_sample1/core/widgets/page_loader.dart';
import 'package:investnotes_app_sample1/domain/models/issued_note.dart';
import 'package:investnotes_app_sample1/domain/repositories/notes_repository.dart';
import 'package:investnotes_app_sample1/features/compare/bloc/compare_bloc.dart';
import 'package:investnotes_app_sample1/features/compare/widgets/compare_table.dart';
import 'package:investnotes_app_sample1/features/issued/bloc/issued_bloc.dart';

/// The notes ticked in Issued, compared: on their own page, or beside the
/// list in a split window. Follows the ticks as they change, so a note
/// ticked or unticked in the list beside it joins or leaves at once.
class CompareView extends StatelessWidget {
  const CompareView({super.key, required this.onOpen});

  /// Opens a note from the head of its column.
  final ValueChanged<IssuedNote> onOpen;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CompareBloc(
      context.read<NotesRepository>(),
      context.read<IssuedBloc>().state.compared,
    ),
    child: BlocListener<IssuedBloc, IssuedState>(
      listenWhen: (before, now) => before.compared != now.compared,
      listener: (context, state) =>
          context.read<CompareBloc>().add(CompareNotesChanged(state.compared)),
      child: BlocBuilder<IssuedBloc, IssuedState>(
        buildWhen: (before, now) =>
            before.compared != now.compared ||
            before.all != now.all ||
            before.differencesOnly != now.differencesOnly,
        builder: (context, issued) {
          final notes = {for (final n in issued.all) n.id: n};
          void remove(IssuedNote note) =>
              context.read<IssuedBloc>().add(IssuedCompareToggled(note.id));
          List<CompareColumn> columns(CompareState? state) => [
            for (final id in issued.compared)
              if (notes[id] case final note?)
                (note: note, product: state?.products[id]),
          ];
          return PageLoader<CompareBloc, CompareState>(
            // The notes' heads show at once; their terms are still to come.
            skeleton: CompareTable(
              columns: columns(null),
              differencesOnly: false,
              onOpen: onOpen,
              onRemove: remove,
            ),
            load: (bloc) => bloc.add(const CompareRequested()),
            child: BlocBuilder<CompareBloc, CompareState>(
              builder: (context, state) => CompareTable(
                columns: columns(state),
                differencesOnly: issued.differencesOnly,
                onOpen: onOpen,
                onRemove: remove,
              ),
            ),
          );
        },
      ),
    ),
  );
}
