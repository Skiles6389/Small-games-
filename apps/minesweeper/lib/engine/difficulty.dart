/// The board sizes.
///
/// Every board has an odd number of columns and rows, so the ship sits
/// exactly in the middle. Easy, Medium and Hard are chosen to stay
/// tappable on a phone held upright. Expert and Admiral are far too big
/// for that: they are seas to move around in (see `MinefieldView`).
enum Difficulty {
  easy(label: 'Easy', columns: 9, rows: 9, mines: 10, pairLogic: false),
  medium(label: 'Medium', columns: 11, rows: 15, mines: 24, pairLogic: true),
  hard(label: 'Hard', columns: 13, rows: 17, mines: 40, pairLogic: true),

  /// The classic expert density: about one cell in five is a mine.
  expert(
    label: 'Expert',
    columns: 17,
    rows: 29,
    mines: 99,
    pairLogic: true,
    reworked: true,
  ),
  admiral(
    label: 'Admiral',
    columns: 25,
    rows: 39,
    mines: 200,
    pairLogic: true,
    reworked: true,
  );

  const Difficulty({
    required this.label,
    required this.columns,
    required this.rows,
    required this.mines,
    required this.pairLogic,
    this.reworked = false,
  });

  final String label;
  final int columns;
  final int rows;
  final int mines;

  /// False means the board can be finished by looking at one number at a
  /// time. True means some steps need two neighbouring numbers compared
  /// (see `MineSolver`).
  final bool pairLogic;

  /// How a board that needs no guessing is found. False: by laying the
  /// mines at random, again and again, until a layout needs none. That
  /// stops working on a big, crowded sea, where next to no random layout
  /// passes. True: by moving mines out of the spots where a player would
  /// have to guess (see `MineBoardGenerator`).
  final bool reworked;

  int get cells => columns * rows;

  static Difficulty fromName(String? name) => Difficulty.values.firstWhere(
    (d) => d.name == name,
    orElse: () => Difficulty.easy,
  );
}
