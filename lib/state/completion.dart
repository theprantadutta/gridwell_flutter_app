import '../content/puzzle_set.dart';
import '../data/local/app_database.dart';
import '../engine/model/puzzle.dart';
import 'new_player.dart';

/// The plate after [current]: a starter for a new player, else the next
/// unsolved one in its collection, else the first unsolved plate of a later
/// collection. With everything solved, simply the next in the collection, or
/// null at its end.
PuzzleRecord? nextPuzzleAfter(
  PuzzleSet set,
  Map<String, PuzzleProgressData> progress,
  PuzzleRecord current,
) {
  bool open(PuzzleRecord p) => p.id != current.id && !(progress[p.id]?.isSolved ?? false);
  // From a starter (or a daily, which has no place in the book) the next one
  // is whatever Home would suggest.
  final ci = set.collections.indexWhere((c) => c.id == current.collectionId);
  if (ci < 0 || starterPuzzleIds.contains(current.id)) {
    return suggestedPuzzle(set, progress, except: current.id);
  }
  final inCollection = set.inCollection(current.collectionId);
  final i = inCollection.indexWhere((p) => p.id == current.id);
  final after = inCollection.skip(i + 1).where(open).firstOrNull ?? inCollection.where(open).firstOrNull;
  if (after != null) return after;
  for (var k = 1; k < set.collections.length; k++) {
    final c = set.collections[(ci + k) % set.collections.length];
    final unsolved = set.inCollection(c.id).where(open).firstOrNull;
    if (unsolved != null) return unsolved;
  }
  return i >= 0 && i + 1 < inCollection.length ? inCollection[i + 1] : null;
}
