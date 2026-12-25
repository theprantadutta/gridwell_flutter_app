import '../engine/model/board.dart';
import '../engine/model/cell_state.dart';
import '../engine/model/clues.dart';
import '../engine/solver/line_solver.dart';

/// One thing to do next on the first board: which line, which squares, why.
class CoachTip {
  const CoachTip({required this.title, required this.body, this.isRow = true, this.index, this.cells = const []});

  final String title;
  final String body;
  final bool isRow;

  /// The line to look at, or null when there is nothing to point at.
  final int? index;

  /// Squares to fill (row-major), ringed on the board.
  final List<int> cells;
}

/// Works out the next tip from the board alone, so the player can do things
/// in any order: finish a line early and the coach simply moves on. It only
/// ever points at squares the clues prove, easiest kind of line first.
CoachTip coachTip(Clues clues, Board board, {LineSolver? solver}) {
  final s = solver ?? LineSolver();
  final fresh = board.cells.every((c) => c == CellState.empty);
  _Line? best;
  for (final isRow in const [true, false]) {
    final all = isRow ? clues.rows : clues.columns;
    for (var i = 0; i < all.length; i++) {
      final line = _read(all[i], isRow ? board.row(i) : board.column(i), isRow, i, board.width, s);
      if (line != null && (best == null || line.rank < best.rank)) best = line;
    }
  }
  if (best == null) {
    return const CoachTip(
      title: 'Keep going',
      body: 'Compare rows with columns. Stuck? Hint shows the next square and why.',
    );
  }
  final b = best;
  final name = '${b.isRow ? 'Row' : 'Column'} ${b.index + 1}';
  final numbers = b.blocks.join(', ');
  final n = b.length;
  final body = switch (b.kind) {
    _Kind.full => fresh
        ? 'A clue counts filled squares. $numbers means all $n. Drag across the ${b.isRow ? 'row' : 'column'}.'
        : 'All $n again, so fill the whole ${b.isRow ? 'row' : 'column'}.',
    _Kind.exact => '${_count(b.blocks.length)} separate runs, with a gap between each. They fit only one way.',
    _Kind.settled => 'Dashes are empty squares. Only the ringed squares are left for $numbers.',
    _Kind.overlap => 'Wherever $numbers sits, it always covers the ringed '
        '${b.cells.length == 1 ? 'square' : 'squares'}. Fill ${b.cells.length == 1 ? 'it' : 'them'}.',
  };
  return CoachTip(title: '$name says $numbers', body: body, isRow: b.isRow, index: b.index, cells: b.cells);
}

String _count(int n) => const ['No', 'One', 'Two', 'Three', 'Four', 'Five'].elementAtOrNull(n) ?? '$n';

enum _Kind { full, exact, settled, overlap }

class _Line {
  const _Line(this.kind, this.blocks, this.length, this.isRow, this.index, this.cells);

  final _Kind kind;
  final List<int> blocks;
  final int length;
  final bool isRow;
  final int index;
  final List<int> cells;

  /// Kind first, then the line with the most to fill.
  int get rank => kind.index * 100 - cells.length;
}

_Line? _read(List<int> clue, List<CellState> line, bool isRow, int index, int width, LineSolver solver) {
  final blocks = Clues.blocksOf(clue);
  if (blocks.isEmpty) return null;
  final known = [
    for (final c in line)
      switch (c) {
        CellState.filled => Knowledge.filled,
        CellState.crossed => Knowledge.empty,
        CellState.empty => Knowledge.unknown,
      },
  ];
  final solved = solver.solve(clue, known);
  if (solved == null) return null; // a wrong mark in it: the mistake note speaks
  final cells = [
    for (var i = 0; i < line.length; i++)
      if (solved[i] == Knowledge.filled && line[i] != CellState.filled) isRow ? index * width + i : i * width + index,
  ];
  if (cells.isEmpty) return null;
  final total = blocks.fold(0, (a, b) => a + b);
  final _Kind kind;
  if (total == line.length) {
    kind = _Kind.full;
  } else if (total + blocks.length - 1 == line.length) {
    kind = _Kind.exact;
  } else if (solved.where((k) => k == Knowledge.filled).length == total && line.contains(CellState.crossed)) {
    kind = _Kind.settled;
  } else {
    kind = _Kind.overlap;
  }
  return _Line(kind, blocks, line.length, isRow, index, cells);
}
