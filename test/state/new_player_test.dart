import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gridwell_flutter_app/content/puzzle_set.dart';
import 'package:gridwell_flutter_app/engine/model/board.dart';
import 'package:gridwell_flutter_app/engine/model/cell_state.dart';
import 'package:gridwell_flutter_app/engine/rules/rules.dart';
import 'package:gridwell_flutter_app/state/coach.dart';
import 'package:gridwell_flutter_app/state/completion.dart';
import 'package:gridwell_flutter_app/state/monetization.dart';
import 'package:gridwell_flutter_app/state/new_player.dart';
import 'package:gridwell_flutter_app/state/providers.dart';

void main() {
  final set = PuzzleSetCodec.decode(File('assets/puzzles/set.bin').readAsBytesSync());

  PuzzleProgressData solved(String id, DateTime at) => PuzzleProgressData(
        puzzleId: id,
        setVersion: 1,
        isSolved: true,
        bestTimeMs: 1000,
        solvedAt: at,
        lastPlayedAt: at,
        solveCount: 1,
        solvedWithoutHints: true,
        updatedAt: at,
      );
  Map<String, PuzzleProgressData> book(int n, DateTime at) =>
      {for (final p in set.puzzles.take(n)) p.id: solved(p.id, at)};

  test('every starter exists, is 5x5, and comes in order', () {
    final now = DateTime(2026, 12, 25);
    final progress = <String, PuzzleProgressData>{};
    checkStarters(set);
    expect(firstPuzzle(set).id, starterPuzzleIds.first);
    for (var i = 0; i < starterPuzzleIds.length; i++) {
      final p = suggestedPuzzle(set, progress)!;
      expect(p.id, starterPuzzleIds[i]);
      if (i > 0) {
        final before = set.puzzles.firstWhere((x) => x.id == starterPuzzleIds[i - 1]);
        expect(nextPuzzleAfter(set, progress, before)!.id, p.id);
      }
      progress[p.id] = solved(p.id, now);
    }
    final after = suggestedPuzzle(set, progress)!;
    expect(after.width, greaterThan(5));
    expect(progress.containsKey(after.id), isFalse);
  });

  test('next never lands on a solved plate while one is open', () {
    final progress = book(set.puzzles.length - 1, DateTime(2026, 12, 25));
    final last = set.puzzles.last;
    for (final p in set.puzzles.take(40)) {
      expect(nextPuzzleAfter(set, progress, p)!.id, last.id);
    }
    progress[last.id] = solved(last.id, DateTime(2026, 12, 25));
    expect(suggestedPuzzle(set, progress), isNull);
  });

  group('no ads for new players', () {
    final now = DateTime(2026, 12, 25, 12);
    test('needs both the solves and the days', () {
      expect(inAdFreeWindow(const {}, now), isTrue);
      expect(inAdFreeWindow(book(14, now.subtract(const Duration(days: 30))), now), isTrue);
      expect(inAdFreeWindow(book(40, now.subtract(const Duration(days: 2))), now), isTrue);
      expect(inAdFreeWindow(book(15, now.subtract(const Duration(days: 3))), now), isFalse);
    });

    test('the between-puzzle slot stays empty until then', () async {
      Future<BetweenPuzzleAd> decide(Map<String, PuzzleProgressData> progress) async {
        final c = ProviderContainer(overrides: [progressProvider.overrideWith((_) => Stream.value(progress))]);
        addTearDown(c.dispose);
        c.listen(progressProvider, (_, _) {});
        await c.read(progressProvider.future);
        final policy = c.read(interstitialPolicyProvider);
        for (var i = 0; i < 10; i++) {
          policy.recordCompletion();
        }
        return policy.decide();
      }

      final old = DateTime.now().subtract(const Duration(days: 10));
      expect(await decide(const {}), BetweenPuzzleAd.none);
      expect(await decide(book(14, old)), BetweenPuzzleAd.none);
      expect(await decide(book(60, DateTime.now())), BetweenPuzzleAd.none);
      expect(await decide(book(15, old)), BetweenPuzzleAd.interstitial);
    });
  });

  test('bonus hints: third solve, every fifth, the daily; never a replay', () {
    int f(int n, {bool first = true, bool daily = false}) =>
        bonusHintsFor(firstSolve: first, dailyOnDay: daily, solvedTotal: n);
    expect([for (var n = 1; n <= 10; n++) f(n)], [0, 0, 1, 0, 1, 0, 0, 0, 0, 1]);
    expect(f(7, daily: true), 1);
    expect(f(5, first: false), 0);
    expect(f(5, first: false, daily: true), 0);
  });

  test('the coach alone solves the first puzzle, and never points at a wrong square', () {
    for (final id in starterPuzzleIds) {
      final p = set.puzzles.firstWhere((x) => x.id == id);
      var board = Board.empty(p.width, p.height);
      for (var step = 0; step < 25 && !isSolved(board, p.solution); step++) {
        final tip = coachTip(p.clues, board);
        for (final i in tip.cells) {
          expect(p.solution.cells[i], isTrue, reason: '$id: ${tip.title}');
          board = board.withCell(i ~/ p.width, i % p.width, CellState.filled);
        }
        if (tip.cells.isEmpty) break;
        // Finished lines get their dashes, as on the real board.
        for (var r = 0; r < p.height; r++) {
          if (lineMatchesClue(p.clues.rows[r], board.row(r))) {
            for (final c in autoCrossPositions(p.clues.rows[r], board.row(r))) {
              board = board.withCell(r, c, CellState.crossed);
            }
          }
        }
        for (var c = 0; c < p.width; c++) {
          if (lineMatchesClue(p.clues.columns[c], board.column(c))) {
            for (final r in autoCrossPositions(p.clues.columns[c], board.column(c))) {
              board = board.withCell(r, c, CellState.crossed);
            }
          }
        }
      }
      if (id == starterPuzzleIds.first) expect(isSolved(board, p.solution), isTrue);
    }
  });
}

void checkStarters(PuzzleSet set) {
  for (final id in starterPuzzleIds) {
    final p = set.puzzles.where((x) => x.id == id).firstOrNull;
    expect(p, isNotNull, reason: '$id is not in the book');
    expect(p!.width, 5);
  }
}
