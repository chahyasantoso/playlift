/// Moko's four forms, each a new body rather than a bigger one, and the level each starts at. The
/// boundaries live here alone, so they're easy to tune.
enum MokoStage {
  hatchling('Hatchling', 1, 0.82),
  young('Young', 5, 0.92),
  adult('Adult', 10, 1.04),
  ascended('Ascended', 20, 1.16);

  /// The form's name, as Done shows it when Moko grows into it.
  final String label;

  /// The first level of this form.
  final int fromLevel;

  /// How big this form is drawn, against the Moko box the screens lay out.
  final double scale;

  const MokoStage(this.label, this.fromLevel, this.scale);

  /// 1 to 4, as the assets number the forms.
  int get number => index + 1;

  /// The form Moko has at [level].
  static MokoStage at(int level) {
    var stage = MokoStage.hatchling;
    for (final s in MokoStage.values) {
      if (level >= s.fromLevel) stage = s;
    }
    return stage;
  }
}
