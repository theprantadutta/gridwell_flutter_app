// The real app screens behind the store screenshots, at phone and tablet
// size. Writes PNGs only when STORE_SHOTS=<dir> is set; otherwise it checks
// that each scene still builds. `tool/store/make_store_graphics.py` puts them
// into the captioned store images.
//
// Run: STORE_SHOTS=<dir> flutter test test/store

import '../support/fonts.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gridwell_flutter_app/content/puzzle_set.dart';
import 'package:gridwell_flutter_app/data/local/app_database.dart';
import 'package:gridwell_flutter_app/data/local/repositories.dart';
import 'package:gridwell_flutter_app/data/remote/api_client.dart';
import 'package:gridwell_flutter_app/state/online.dart';
import 'package:gridwell_flutter_app/state/providers.dart';
import 'package:gridwell_flutter_app/state/settings.dart';
import 'package:gridwell_flutter_app/ui/router.dart';
import 'package:gridwell_flutter_app/ui/theme/gridwell_theme.dart';
import 'package:gridwell_flutter_app/ui/theme/palette.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gridwell_flutter_app/data/local/daily_repository.dart';
import 'package:gridwell_flutter_app/engine/model/board.dart';
import 'package:gridwell_flutter_app/engine/model/cell_state.dart';
import 'package:gridwell_flutter_app/engine/model/puzzle.dart';
import 'package:gridwell_flutter_app/state/account.dart';
import 'package:gridwell_flutter_app/state/board_controller.dart';
import 'package:gridwell_flutter_app/state/new_player.dart';

final _shotKey = GlobalKey();

const _sizes = <String, (Size, double)>{'phone': (Size(390, 844), 3), 'tablet': (Size(834, 1112), 2)};

/// name -> (route, theme, dark, how much of the board is done, tap Hint)
class _Scene {
  const _Scene(this.route, {this.theme = 'standard', this.dark = false, this.board, this.done = 0, this.hint = false, this.coach = false, this.complete = false});

  final String route;
  final String theme;
  final bool dark;
  final String? board;

  /// Rows solved from the top.
  final int done;
  final bool hint;
  final bool coach;
  final bool complete;
}

const _scenes = <String, _Scene>{
  'board': _Scene('/play/bestiary-parrot', board: 'bestiary-parrot', done: 8),
  'coach': _Scene('/play/coastline-sun', coach: true),
  'hint': _Scene('/play/coastline-lighthouse', board: 'coastline-lighthouse', done: 6, hint: true),
  'gallery': _Scene('/gallery'),
  'daily': _Scene('/daily'),
  'home': _Scene('/contents', dark: true),
  'complete': _Scene('/complete', board: 'bestiary-lion', complete: true),
  'board-dark': _Scene('/play/coastline-ship', dark: true, board: 'coastline-ship', done: 8),
  'theme-midnight': _Scene('/play/bestiary-peacock', theme: 'midnight', board: 'bestiary-peacock', done: 8),
  'theme-ember': _Scene('/play/bestiary-peacock', theme: 'ember', board: 'bestiary-peacock', done: 8),
  'theme-blossom': _Scene('/play/bestiary-peacock', theme: 'blossom', board: 'bestiary-peacock', done: 8),
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late PuzzleSet set;
  setUpAll(() async {
    await loadTallyFonts();
    set = PuzzleSetCodec.decode(File('assets/puzzles/set.bin').readAsBytesSync());
  });
  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final MapEntry(key: sizeName, value: (size, ratio)) in _sizes.entries) {
      testWidgets('$name @ $sizeName', (tester) => _shoot(tester, set, name, scene, sizeName, size, ratio));
    }
  }
}

Future<void> _shoot(
    WidgetTester tester, PuzzleSet set, String name, _Scene scene, String sizeName, Size size, double ratio) async {
  tester.view.physicalSize = size * ratio;
  tester.view.devicePixelRatio = ratio;
  // Room for the status bar the graphics draw on top.
  tester.view.padding = FakeViewPadding(top: 50 * ratio, bottom: 20 * ratio);
  tester.view.viewPadding = FakeViewPadding(top: 50 * ratio, bottom: 20 * ratio);
  addTearDown(tester.view.reset);

  final now = DateTime.now();
  final db = AppDatabase(NativeDatabase.memory());
  final puzzle = scene.board == null ? null : set.puzzles.where((p) => p.id == scene.board).firstOrNull;
  if (scene.board != null) expect(puzzle, isNotNull, reason: '${scene.board} is not in the book');
  await tester.runAsync(() async {
    if (scene.coach) return;
    final progress = ProgressRepository(db);
    final daily = DailyRepository(db);
    for (final (i, c) in set.collections.indexed) {
      for (final p in set.inCollection(c.id).take([24, 26, 22, 19][i % 4])) {
        if (p.id == scene.board) continue;
        await progress.recordSolve(
            puzzleId: p.id, setVersion: set.puzzleSetVersion, timeMs: 20000 + p.width * p.height * 1700, hintsUsed: 0, now: now);
      }
    }
    for (var d = 1; d <= 12; d++) {
      final date = localDateString(DateTime(now.year, now.month, now.day - d));
      await daily.recordSolve(date: date, puzzleId: 'daily-$date', timeMs: 190000, onDay: true);
    }
    if (puzzle != null && !scene.complete) {
      await BoardRepository(db).save(
        puzzle.id,
        set.puzzleSetVersion,
        SavedBoard(board: _partly(puzzle, scene.done), elapsedMs: 154000, hintsUsed: 0, moves: 30, setVersion: set.puzzleSetVersion),
        now,
      );
    }
  });

  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    puzzleSetProvider.overrideWithValue(set),
    initialSettingsProvider.overrideWithValue(Settings(
      onboardingDone: true,
      boardTourDone: !scene.coach,
      notificationsAsked: true,
      themeId: scene.theme,
      themeMode: scene.dark ? ThemeMode.dark : ThemeMode.light,
    )),
    initialAccountOfferDoneProvider.overrideWithValue(true),
    apiClientProvider.overrideWithValue(ApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient((_) async => http.Response('{"error":"offline"}', 503)),
    )),
  ]);
  if (scene.complete) {
    container.read(lastCompletionProvider.notifier).set(CompletionResult(
          puzzle: puzzle!,
          timeMs: 252000,
          outcome: const SolveOutcome(isFirstSolve: true, isPersonalBest: true, previousBestMs: null),
          hintsUsed: 0,
          sizeBestMs: 291000,
          beatSizeBest: true,
          collectionSolved: 23,
          collectionTotal: 40,
          completedCollection: false,
          solvedTotal: 92,
        ));
  }

  final route = scene.board != null && !scene.complete
      ? '/play/${scene.board}'
      : (scene.coach ? '/play/${starterPuzzleIds.first}' : scene.route);
  final router = buildRouter(onboardingDone: true)..go(route);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => RepaintBoundary(key: _shotKey, child: child),
      routerConfig: router,
      theme: GridwellTheme.themeData(
          GridwellPalette.forTheme(scene.theme, scene.dark ? Brightness.dark : Brightness.light)),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  await settle();
  if (scene.hint) {
    await tester.tap(find.text('Hint'));
    await settle();
  }

  final shots = Platform.environment['STORE_SHOTS'];
  if (shots != null) {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$sizeName-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  await tester.pumpWidget(const SizedBox());
  router.dispose();
  container.dispose();
  await tester.pump(const Duration(seconds: 1));
  unawaited(db.close());
  await tester.pump(const Duration(seconds: 1));
}

/// The first [rows] rows solved, their empty squares dashed.
Board _partly(PuzzleRecord p, int rows) => Board(p.width, p.height, [
      for (var i = 0; i < p.solution.cells.length; i++)
        i ~/ p.width >= rows
            ? CellState.empty
            : (p.solution.cells[i] ? CellState.filled : CellState.crossed),
    ]);
