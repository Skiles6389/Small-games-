/// Classic 4×4, or the optional larger 5×5 board.
enum BoardSize {
  classic(4, 'Classic 4×4', 'The familiar jewel box'),
  large(5, 'Large 5×5', 'More room to grow rare gems');

  const BoardSize(this.side, this.label, this.blurb);

  final int side;
  final String label;
  final String blurb;

  String get id => name;
}
