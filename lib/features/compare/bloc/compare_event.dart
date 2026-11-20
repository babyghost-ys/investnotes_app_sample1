part of 'compare_bloc.dart';

sealed class CompareEvent extends Equatable {
  const CompareEvent();

  @override
  List<Object?> get props => [];
}

/// Fetches the terms still missing: on opening, and on trying again.
final class CompareRequested extends CompareEvent {
  const CompareRequested();
}

/// Notes were ticked or taken out: the columns, in order.
final class CompareNotesChanged extends CompareEvent {
  const CompareNotesChanged(this.ids);

  final List<String> ids;

  @override
  List<Object?> get props => [ids];
}
