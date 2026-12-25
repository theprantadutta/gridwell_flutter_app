import '../content/puzzle_set.dart';
import '../data/local/app_database.dart';
import '../engine/model/puzzle.dart';

/// The first puzzles a new player is walked through, in order: small, quick
/// to finish, and each a clear picture. They come from different collections,
/// so the first minutes show a bit of the whole book. Every plate stays open
/// from the start; this only decides what is suggested next.
///
/// The first one teaches everything the game needs: a full line, a clue with
/// gaps that fits one way only, and lines settled by the squares around them.
const starterPuzzleIds = [
  'coastline-sun',
  'botanica-toadstool',
  'small-hours-teacup-small',
  'bestiary-snail',
  'coastline-sailboat',
];

/// Until this many solves, Home leads with one Play button and no percent.
const newPlayerSolves = 5;

int solvedCount(Map<String, PuzzleProgressData> progress) => progress.values.where((p) => p.isSolved).length;

/// When the player solved their first puzzle, or null before that.
DateTime? firstSolvedAt(Map<String, PuzzleProgressData> progress) {
  DateTime? first;
  for (final p in progress.values) {
    final t = p.solvedAt;
    if (t != null && (first == null || t.isBefore(first))) first = t;
  }
  return first;
}

/// Solves and time before any between-puzzle ad may appear. Both must pass:
/// someone who solves fifteen puzzles on the first evening is still new.
const adFreeSolves = 15;
const adFreePeriod = Duration(days: 3);

/// True while a player is new enough that no ad may be put in front of them.
/// Rewarded videos they ask for themselves are not affected.
bool inAdFreeWindow(Map<String, PuzzleProgressData> progress, DateTime now) {
  final first = firstSolvedAt(progress);
  if (first == null || solvedCount(progress) < adFreeSolves) return true;
  return now.difference(first) < adFreePeriod;
}

/// The very first puzzle.
PuzzleRecord firstPuzzle(PuzzleSet set) =>
    set.puzzles.where((p) => p.id == starterPuzzleIds.first).firstOrNull ?? set.puzzles.first;

/// What to play next when nothing is in progress: the remaining starters for
/// a new player, then the first unsolved plate in the book. Null when every
/// plate is solved.
PuzzleRecord? suggestedPuzzle(PuzzleSet set, Map<String, PuzzleProgressData> progress, {String? except}) {
  bool open(PuzzleRecord p) => p.id != except && !(progress[p.id]?.isSolved ?? false);
  if (solvedCount(progress) < starterPuzzleIds.length + 1) {
    for (final id in starterPuzzleIds) {
      final p = set.puzzles.where((x) => x.id == id).firstOrNull;
      if (p != null && open(p)) return p;
    }
  }
  // Past the starters a 5×5 is a step back, so those wait for the book order.
  return set.puzzles.where((p) => open(p) && p.width > 5).firstOrNull ?? set.puzzles.where(open).firstOrNull;
}

/// Bonus hints earned by a solve: one for the day's puzzle on its day, one at
/// the third solve and at every fifth. Replays earn nothing.
int bonusHintsFor({required bool firstSolve, required bool dailyOnDay, required int solvedTotal}) {
  if (!firstSolve) return 0;
  return dailyOnDay || solvedTotal == 3 || solvedTotal % 5 == 0 ? 1 : 0;
}
