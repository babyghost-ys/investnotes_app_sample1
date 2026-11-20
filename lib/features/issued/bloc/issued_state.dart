part of 'issued_bloc.dart';

final class IssuedState extends Equatable implements Loadable {
  const IssuedState({
    this.all = const [],
    this.phase = LoadingPhase.loading,
    this.filter = const IssuedFilter(),
    this.expanded = const {},
    this.selectedId,
    this.compared = const [],
    this.comparing = false,
    this.differencesOnly = false,
  });

  /// The most notes compared at once: four columns still read side by side.
  static const maxCompared = 4;

  final List<IssuedNote> all;
  @override
  final LoadingPhase phase;
  final IssuedFilter filter;
  final Set<String> expanded;

  /// The note last opened from the list, while it is open.
  final String? selectedId;

  /// The notes ticked to compare, in the order they were ticked: the
  /// comparison's columns.
  final List<String> compared;

  /// The comparison is beside the list in a split window, in place of the
  /// note.
  final bool comparing;

  /// The comparison keeps only the lines where the notes differ.
  final bool differencesOnly;

  List<IssuedNote> get visible => filter.apply(all);

  /// Enough notes are ticked to set side by side.
  bool get canCompare => compared.length >= 2;

  /// Every tick is used.
  bool get compareFull => compared.length >= maxCompared;

  /// The note beside the list in a split window: the one opened, while it
  /// is still in the list, or else the first.
  IssuedNote? get detail {
    final list = visible;
    for (final n in list) {
      if (n.id == selectedId) return n;
    }
    return list.isEmpty ? null : list.first;
  }

  IssuedState copyWith({
    List<IssuedNote>? all,
    LoadingPhase? phase,
    IssuedFilter? filter,
    Set<String>? expanded,
    String? Function()? selectedId,
    List<String>? compared,
    bool? comparing,
    bool? differencesOnly,
  }) => IssuedState(
    all: all ?? this.all,
    phase: phase ?? this.phase,
    filter: filter ?? this.filter,
    expanded: expanded ?? this.expanded,
    selectedId: selectedId != null ? selectedId() : this.selectedId,
    compared: compared ?? this.compared,
    comparing: comparing ?? this.comparing,
    differencesOnly: differencesOnly ?? this.differencesOnly,
  );

  @override
  List<Object?> get props => [
    all,
    phase,
    filter,
    expanded,
    selectedId,
    compared,
    comparing,
    differencesOnly,
  ];
}
