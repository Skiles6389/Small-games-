import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../monetization/ad_service.dart';
import '../theme/calm_theme.dart';

/// Fades an opaque panel in over the board. While it is hidden it is not
/// in the widget tree at all, so it can't be tapped or read out.
class BoardCover extends StatelessWidget {
  const BoardCover({super.key, required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: visible ? child : const SizedBox.shrink(),
    );
  }
}

/// The card a [BoardCover] shows: a title and a few buttons, centered.
class OverlayPanel extends StatelessWidget {
  const OverlayPanel({super.key, required this.children, this.picture});

  final List<Widget> children;

  /// A small picture above everything else. It is a nicety: it is only
  /// shown where the panel has room left over for the whole of it, so it
  /// never pushes a button out of view.
  final Widget? picture;

  /// Marks the place of the [picture] (which has no height when there is
  /// no room for it).
  static const pictureKey = ValueKey('overlay-picture');

  static const _verticalPadding = 16.0;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final picture = this.picture;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.boxLine, width: 2),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: picture == null
          ? SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: _verticalPadding),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            )
          : LayoutBuilder(
              // The column is as tall as the panel (or as its own
              // contents, if those are taller and have to scroll), and
              // the picture gets whatever height the rest leaves over.
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: _verticalPadding),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: box.maxHeight.isFinite
                        ? (box.maxHeight - 2 * _verticalPadding).clamp(
                            0.0,
                            double.infinity,
                          )
                        : 0,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: _OnlyIfRoom(
                            key: pictureKey,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: picture,
                            ),
                          ),
                        ),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Shows its child at its natural height if that fits in the height it is
/// offered, and not at all otherwise. It asks for no height of its own.
class _OnlyIfRoom extends SingleChildRenderObjectWidget {
  const _OnlyIfRoom({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOnlyIfRoom();
}

class _RenderOnlyIfRoom extends RenderProxyBox {
  bool _shown = false;

  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  Size _sizeFor(Size natural, BoxConstraints constraints) =>
      constraints.constrain(
        _fits(natural, constraints) ? natural : Size(natural.width, 0),
      );

  bool _fits(Size natural, BoxConstraints constraints) =>
      natural.height <= constraints.maxHeight + 0.001;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final natural = child.getDryLayout(
      BoxConstraints(maxWidth: constraints.maxWidth),
    );
    return _sizeFor(natural, constraints);
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      _shown = false;
      size = constraints.smallest;
      return;
    }
    child.layout(
      BoxConstraints(maxWidth: constraints.maxWidth),
      parentUsesSize: true,
    );
    _shown = _fits(child.size, constraints);
    size = _sizeFor(child.size, constraints);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shown) super.paint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shown && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shown) super.visitChildrenForSemantics(visitor);
  }
}

/// Covers the whole board while the game is paused, so it can't be studied
/// with the clock stopped.
class PausedOverlay extends StatelessWidget {
  const PausedOverlay({super.key, required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return OverlayPanel(
      children: [
        Text(
          'Paused',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 160,
          child: FilledButton(onPressed: onResume, child: const Text('Resume')),
        ),
      ],
    );
  }
}

/// The words on a [GameOverPanel]. Each game writes its own.
@immutable
class GameOverTexts {
  const GameOverTexts({
    required this.title,
    required this.offerWithVideo,
    required this.offerWithoutVideo,
    required this.limit,
    required this.used,
    required this.usedNoNewGame,
    required this.restart,
    this.newGame = 'New game',
    this.videoButton = 'Watch a video for an extra life',
    this.freeButton = 'Use your extra life',
  });

  /// "Out of mistakes"
  final String title;

  /// What the video buys, for players who see ads.
  final String offerWithVideo;

  /// The same offer for players who removed ads (no video needed).
  final String offerWithoutVideo;

  /// "One extra life per puzzle"
  final String limit;

  /// Shown once the extra life is gone, when "New game" is offered.
  final String used;

  /// The same, when there is no "New game" (daily puzzles).
  final String usedNoNewGame;

  /// "Restart puzzle"
  final String restart;
  final String newGame;
  final String videoButton;
  final String freeButton;
}

/// Shown over the board when a game is lost: the main button offers a
/// rewarded video for an extra life (one per game), with "restart" and
/// "new game" beside it.
class GameOverPanel extends StatelessWidget {
  const GameOverPanel({
    super.key,
    required this.texts,
    required this.canUseExtraLife,
    required this.needsVideo,
    required this.note,
    required this.onExtraLife,
    required this.onRestart,
    required this.onNewGame,
    this.illustration,
  });

  final GameOverTexts texts;

  /// A small picture above the title (for example the wrecked ship). It
  /// is left out where the panel has no room to spare for it, because the
  /// buttons matter more (see [OverlayPanel.picture]).
  final Widget? illustration;

  /// False once this game's one extra life has been used.
  final bool canUseExtraLife;

  /// False for players who removed ads: they get the life without a video.
  final bool needsVideo;

  /// Why the last try for an extra life gave none, if it did (see
  /// [extraLifeRefusal]).
  final String? note;
  final VoidCallback onExtraLife;
  final VoidCallback onRestart;

  /// Null hides the button (daily puzzles).
  final VoidCallback? onNewGame;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final muted = TextStyle(color: colors.textMuted, height: 1.4);
    // Two buttons share a row here, so they get slimmer padding and their
    // labels shrink a little rather than wrap.
    final slim = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    Widget label(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
    return OverlayPanel(
      picture: illustration,
      children: [
        Text(
          texts.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 8),
        if (canUseExtraLife) ...[
          Text(
            needsVideo ? texts.offerWithVideo : texts.offerWithoutVideo,
            textAlign: TextAlign.center,
            style: muted,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('extra-life'),
            onPressed: onExtraLife,
            child: Text(
              needsVideo ? texts.videoButton : texts.freeButton,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            texts.limit,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted, fontSize: 12),
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(
              note!,
              key: const ValueKey('extra-life-note'),
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.text, fontSize: 13, height: 1.35),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('restart-puzzle'),
                  style: slim,
                  onPressed: onRestart,
                  child: label(texts.restart),
                ),
              ),
              if (onNewGame != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('new-game'),
                    style: slim,
                    onPressed: onNewGame,
                    child: label(texts.newGame),
                  ),
                ),
              ],
            ],
          ),
        ] else ...[
          Text(
            onNewGame == null ? texts.usedNoNewGame : texts.used,
            key: const ValueKey('extra-life-used'),
            textAlign: TextAlign.center,
            style: muted,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('restart-puzzle'),
            onPressed: onRestart,
            child: Text(texts.restart),
          ),
          if (onNewGame != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey('new-game'),
              onPressed: onNewGame,
              child: Text(texts.newGame),
            ),
          ],
        ],
      ],
    );
  }
}

/// The kind words for when a video gave no extra life: none was available,
/// or it was closed before the end.
String extraLifeRefusal(RewardedAdResult result) =>
    result == RewardedAdResult.unavailable
    ? 'No video is available right now. Check your connection and '
          'try again in a moment.'
    : 'No extra life this time. The video has to play to the end.';

/// The clock in a game's status row: a small icon and "4:12".
class ElapsedTimeLabel extends StatelessWidget {
  const ElapsedTimeLabel({super.key, required this.text});

  /// Already formatted (see `formatDuration`).
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule_rounded, size: 16, color: colors.textMuted),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: colors.textMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
