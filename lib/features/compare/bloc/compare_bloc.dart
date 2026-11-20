import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import 'package:investnotes_app_sample1/core/loading/loadable.dart';
import 'package:investnotes_app_sample1/domain/models/loading_phase.dart';
import 'package:investnotes_app_sample1/domain/models/product.dart';
import 'package:investnotes_app_sample1/domain/repositories/notes_repository.dart';

part 'compare_event.dart';
part 'compare_state.dart';

/// The full terms of the notes set side by side, fetched by id. A note
/// fetched before in this session shows at once; one ticked while the
/// comparison is open joins it as it arrives.
class CompareBloc extends Bloc<CompareEvent, CompareState> {
  CompareBloc(this._repository, List<String> ids)
    : super(_known(_repository, ids)) {
    on<CompareNotesChanged>((event, emit) {
      emit(state.copyWith(ids: event.ids));
      add(const CompareRequested());
    });
    // A new set of notes restarts the fetch; what has arrived stays.
    on<CompareRequested>(transformer: restartable(), (event, emit) async {
      final ids = state.ids;
      final products = {...state.products};
      for (final id in ids) {
        final known = _repository.fetchedProduct(id);
        if (known != null) products[id] = known;
      }
      final missing = [
        for (final id in ids)
          if (!products.containsKey(id)) id,
      ];
      if (missing.isEmpty) {
        emit(state.copyWith(products: products, phase: LoadingPhase.loaded));
        return;
      }
      emit(
        state.copyWith(
          products: products,
          // Columns already here keep showing while the rest arrive.
          phase: ids.any(products.containsKey)
              ? LoadingPhase.loaded
              : LoadingPhase.loading,
        ),
      );
      try {
        final fetched = await Future.wait(
          missing.map(_repository.fetchProduct),
        );
        emit(
          state.copyWith(
            products: {...products, for (final p in fetched) p.id: p},
            phase: LoadingPhase.loaded,
          ),
        );
      } on NotesUnavailable {
        emit(state.copyWith(products: products, phase: LoadingPhase.failed));
      }
    });
  }

  final NotesRepository _repository;

  /// Starts loaded when every note was fetched before in this session.
  static CompareState _known(NotesRepository repository, List<String> ids) {
    final products = <String, Product>{
      for (final id in ids) id: ?repository.fetchedProduct(id),
    };
    return CompareState(
      ids: ids,
      products: products,
      phase: products.length == ids.length
          ? LoadingPhase.loaded
          : LoadingPhase.loading,
    );
  }
}
