import 'package:material_ui/material_ui.dart';

import '../../../engine/model/puzzle.dart';
import '../../theme/gridwell_theme.dart';
import '../../theme/typography.dart';
import '../tally.dart';

/// The one obvious way back into the game: "CONTINUE" for a board in
/// progress, else "PLAY" for the next puzzle. Lime when it is the thing to
/// press on the page, `--surface` when the day's puzzle is.
class PlaySlab extends StatelessWidget {
  const PlaySlab({
    super.key,
    required this.puzzle,
    required this.collection,
    required this.inProgress,
    required this.onTap,
    this.lime = true,
    this.big = false,
  });

  final PuzzleRecord puzzle;
  final String collection;
  final bool inProgress;
  final VoidCallback onTap;
  final bool lime;

  /// A new player's Home: this slab stands in for the big percent.
  final bool big;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = lime ? p.onLime : p.ink;
    final verb = inProgress ? 'Continue' : 'Play';
    final size = '${puzzle.width}×${puzzle.height}';
    return Pressable(
      color: lime ? p.lime : p.surface,
      onTap: onTap,
      semanticLabel: '$verb, $collection ${puzzle.plateNumber}, $size',
      child: Padding(
        padding: EdgeInsets.fromLTRB(tallyMargin, big ? 26 : 18, tallyMargin, big ? 26 : 18),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Overline('$collection ${puzzle.plateNumber} · $size', color: lime ? p.onLime : p.accent),
              SizedBox(height: big ? 12 : 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  verb.toUpperCase(),
                  maxLines: 1,
                  style: big ? TallyType.displayM(fg).copyWith(fontSize: 52) : TallyType.titleM(fg),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 14),
          lime ? RoundArrow(size: big ? 56 : 44) : TallyArrow(color: p.ink2, size: 18),
        ]),
      ),
    );
  }
}
