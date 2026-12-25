import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../engine/model/puzzle.dart';
import '../../state/daily.dart';
import '../../state/new_player.dart';
import '../../state/online.dart';
import '../../state/providers.dart';
import '../../state/store_prompts.dart';
import '../theme/gridwell_theme.dart';
import '../theme/typography.dart';
import '../widgets/gridwell_mark.dart';
import '../widgets/home/daily_slab.dart';
import '../widgets/home/plate_grid.dart';
import '../widgets/home/play_slab.dart';
import '../widgets/tally.dart';

/// Play: overall percent solved, today's daily, the next puzzle, every
/// collection's progress, and the plates of the collection you're in.
///
/// A new player sees one big Play button where the percent goes: "0%" is no
/// welcome, and the day's puzzle is usually too large for a first go.
class ContentsScreen extends ConsumerWidget {
  const ContentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final set = ref.watch(puzzleSetProvider);
    final progress = ref.watch(progressProvider).value ?? const <String, PuzzleProgressData>{};
    final inProgress = ref.watch(inProgressProvider).value ?? const <BoardSave>[];
    final updateReady = ref.watch(updateReadyProvider);
    final today = ref.watch(todayDailyProvider);
    final todayResult = (ref.watch(dailyResultsProvider).value ?? const {})[localDateString(DateTime.now())];
    bool isSolved(PuzzleRecord x) => progress[x.id]?.isSolved ?? false;
    final solvedTotal = set.puzzles.where(isSolved).length;
    // Floor, so 100% means everything; but any progress at all shows as 1%.
    final percent = set.puzzles.isEmpty
        ? 0
        : math.max(solvedTotal > 0 ? 1 : 0, (100 * solvedTotal / set.puzzles.length).floor());

    // The most recent board in progress, if any (book plates only).
    final bookmark = inProgress
        .map((s) => set.puzzles.where((x) => x.id == s.puzzleId).firstOrNull)
        .nonNulls
        .firstOrNull;

    final newPlayer = solvedCount(progress) < newPlayerSolves;
    final play = bookmark ?? suggestedPuzzle(set, progress);
    final dailyOpen = today != null && !(todayResult?.solved ?? false);

    // The collection you're in: the bookmark's, else the first unfinished.
    final featured = bookmark?.collectionId ??
        set.collections
            .firstWhere((c) => set.inCollection(c.id).any((x) => !isSolved(x)), orElse: () => set.collections.first)
            .id;
    final featuredInfo = set.collections.firstWhere((c) => c.id == featured);
    final featuredPlates = set.inCollection(featured);
    final current = bookmark?.collectionId == featured
        ? bookmark
        : play?.collectionId == featured
        ? play
        : featuredPlates.where((x) => !isSolved(x)).firstOrNull;

    String nameOf(PuzzleRecord x) => set.collections.firstWhere((c) => c.id == x.collectionId).name;

    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth > 560 ? 6 : 4;
      final tile = PlateGrid.tileFor(box.maxWidth, columns);
      final scaler = MediaQuery.textScalerOf(context);
      return TallyFillPage(
        // Measured: the fixed part (header, big stat, daily slab, collection
        // rows, section header) is about 340 + 46 per collection. Below that,
        // one row of plates and the foot gap. Any more and the page scrolls
        // when everything already fits.
        // The Play slab adds its own 82; for a new player it replaces the
        // percent, which is about as tall.
        minHeight: 340 + (newPlayer || play == null ? 0 : 82) + set.collections.length * 46 + tile + 12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(tallyMargin, 12, tallyMargin, 0),
              child: Row(children: [
                // The 5 × 5 G needs about 26 pt for its cells to read as a grid.
                const GridwellMark(size: 26),
                const SizedBox(width: 10),
                const GridwellWordmark(size: 21),
                const Spacer(),
                if (updateReady)
                  Semantics(
                    button: true,
                    label: 'Update ready. Restart',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: ref.read(updateReadyProvider.notifier).install,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Overline('Update ready · Restart', color: p.accent),
                      ),
                    ),
                  ),
              ]),
            ),
            if (newPlayer && play != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: PlaySlab(
                  puzzle: play,
                  collection: nameOf(play),
                  inProgress: bookmark != null,
                  big: true,
                  onTap: () => context.push('/play/${play.id}'),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(tallyMargin, 18, tallyMargin, 26),
                child: BigStat(
                value: '$percent%',
                style: TallyType.displayXl(p.ink),
                label: '$solvedTotal of ${set.puzzles.length}\nsolved',
                gap: 16,
                ),
              ),
            if (newPlayer) const SizedBox(height: tallyDivider),
            DailySlab(
              quiet: newPlayer,
              kicker: 'DAILY',
              puzzle: today,
              solved: todayResult?.solved ?? false,
              solvedTimeMs: todayResult?.timeMs,
              emptyText: 'The Daily begins soon. Until then, every collection is open.',
              onTap: today == null
                  ? null
                  : (todayResult?.solved ?? false)
                      ? () => context.go('/daily')
                      : () => context.push('/play/${today.id}'),
            ),
            if (!newPlayer && play != null) ...[
              const SizedBox(height: tallyDivider),
              PlaySlab(
                puzzle: play,
                collection: nameOf(play),
                inProgress: bookmark != null,
                lime: !dailyOpen,
                onTap: () => context.push('/play/${play.id}'),
              ),
            ],
            const SizedBox(height: 20),
            for (final c in set.collections)
              _CollectionRow(
                name: c.name,
                solved: set.inCollection(c.id).where(isSolved).map((x) => x.plateNumber - 1).toSet(),
                total: set.inCollection(c.id).length,
                current: c.id == featured,
                onTap: () => context.push('/collection/${c.id}'),
              ),
            // As many rows of plates as the page has room for, under their
            // section header. Spare height goes above the header, between the
            // sections, never as a dead band over the tab bar. The plate
            // you're on (and the one after it) always shows.
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final header = scaler.scale(61); // SectionHeader: 22 + 28 + 10, plus 1
                final rows = math.max(1, ((c.maxHeight - header + PlateGrid.gap) / (tile + PlateGrid.gap)).floor());
                final gridHeight = rows * tile + (rows - 1) * PlateGrid.gap;
                final shown = _window(featuredPlates, rows * columns, current);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Spacer(),
                  SectionHeader(
                    featuredInfo.name,
                    action: 'All ${featuredPlates.length}',
                    onAction: () => context.push('/collection/$featured'),
                  ),
                  SizedBox(
                    height: math.min(gridHeight, math.max(0.0, c.maxHeight - header)),
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        maxHeight: double.infinity,
                        child: PlateGrid(
                          plates: shown,
                          columns: columns,
                          progress: progress,
                          inProgress: inProgress,
                          current: current?.id,
                        ),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
            SizedBox(height: scaler.scale(12)),
          ],
        ),
      );
    });
  }

  /// The first [n] plates, unless [current] falls beyond them: then the first
  /// n - 2, the current plate and the one after it.
  static List<PuzzleRecord> _window(List<PuzzleRecord> plates, int n, PuzzleRecord? current) {
    if (plates.length <= n) return plates;
    final at = current == null ? -1 : plates.indexWhere((x) => x.id == current.id);
    if (at < n - 1) return plates.take(n).toList();
    final tail = plates.skip(at).take(2).toList();
    return [...plates.take(n - tail.length), ...tail];
  }
}

class _CollectionRow extends StatelessWidget {
  const _CollectionRow({
    required this.name,
    required this.solved,
    required this.total,
    required this.current,
    required this.onTap,
  });

  final String name;

  /// Plate indices (0-based) solved.
  final Set<int> solved;
  final int total;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = TallyType.bodyS(current ? p.accent : p.ink).copyWith(fontSize: 16);
    return Semantics(
      button: true,
      label: '$name, ${solved.length} of $total solved',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(tallyMargin, 6, tallyMargin, 13),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
              const SizedBox(width: 12),
              Text('${solved.length}/$total', style: TallyType.bodyS(p.ink).copyWith(fontSize: 16)),
            ]),
            const SizedBox(height: 8),
            ProgressTicks(total: total, done: solved, doneColor: current ? p.lime : p.ink),
          ]),
        ),
      ),
    );
  }
}
