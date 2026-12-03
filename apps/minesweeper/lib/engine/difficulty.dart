/// The three board sizes.
///
/// Every board has an odd number of columns and rows, so the ship sits
/// exactly in the middle. The sizes are chosen to stay tappable on a phone
/// held upright.
enum Difficulty {
  easy(label: 'Easy', columns: 9, rows: 9, mines: 10, pairLogic: false),
  medium(label: 'Medium', columns: 11, rows: 15, mines: 24, pairLogic: true),
  hard(label: 'Hard', columns: 13, rows: 17, mines: 40, pairLogic: true);

  const Difficulty({
    required this.label,
    required this.columns,
    required this.rows,
    required this.mines,
    required this.pairLogic,
  });

  final String label;
  final int columns;
  final int rows;
  final int mines;

  /// False means the board can be finished by looking at one number at a
  /// time. True means some steps need two neighbouring numbers compared
  /// (see `MineSolver`).
  final bool pairLogic;

  int get cells => columns * rows;

  static Difficulty fromName(String? name) => Difficulty.values.firstWhere(
    (d) => d.name == name,
    orElse: () => Difficulty.easy,
  );
}
