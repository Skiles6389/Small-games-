import 'package:material_ui/material_ui.dart';

import '../daily/streak_calendar.dart';
import '../rewards/streak_counter.dart';
import '../rewards/streak_rewards_screen.dart';
import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../util/format.dart';
import '../widgets/calm_scaffold.dart';

/// The home screen every game shares: statistics, streak calendar and
/// settings along the top, the game's logo and name, the streak counter,
/// the daily card, and "Continue" / "New game".
///
/// The game says what its saved game looks like and what the buttons do.
class GameHomeScreen extends StatefulWidget {
  const GameHomeScreen({
    super.key,
    required this.clock,
    required this.title,
    required this.tagline,
    required this.logo,
    required this.statsBuilder,
    required this.settingsBuilder,
    required this.dailyInProgressSeconds,
    required this.onOpenDaily,
    required this.savedGameSummary,
    required this.onContinue,
    required this.onNewGame,
    this.dailyTitle = 'Daily puzzle',
    this.dailyDoneText = 'Solved today · come back tomorrow',
    this.heading,
  });

  final DateTime Function() clock;

  /// The game's name, in big letters.
  final String title;

  /// One quiet line under the name.
  final String tagline;

  /// A small picture above the name.
  final Widget logo;

  final WidgetBuilder statsBuilder;
  final WidgetBuilder settingsBuilder;

  /// Seconds already spent on today's unfinished daily game, or null if it
  /// has not been started.
  final int? Function(BuildContext context, DateTime today)
  dailyInProgressSeconds;

  /// Opens today's daily game.
  final Future<void> Function(BuildContext context, DateTime today) onOpenDaily;

  /// A few words about the unfinished game ("Medium  4:12"), or null if
  /// there is none. Shown on the "Continue" button.
  final String? Function(BuildContext context) savedGameSummary;

  final Future<void> Function(BuildContext context) onContinue;

  /// Lets the player pick a difficulty and starts the game (see
  /// [showDifficultySheet] and [confirmReplaceUnfinishedGame]).
  final Future<void> Function(BuildContext context) onNewGame;

  /// "Daily puzzle"
  final String dailyTitle;

  /// What the daily card says once today's game is won.
  final String dailyDoneText;

  /// The game's name in its own lettering. Shown instead of [title] and
  /// [tagline] when given.
  final Widget? heading;

  @override
  State<GameHomeScreen> createState() => _GameHomeScreenState();
}

class _GameHomeScreenState extends State<GameHomeScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      // Coming back from a game: refresh "Continue" and the streak.
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openStreak() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DailyStreakScreen(today: widget.clock()),
      ),
    );
  }

  Future<void> _openRewards() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StreakRewardsScreen(today: widget.clock()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final colors = CalmColors.of(context);
    final theme = Theme.of(context);
    final saved = widget.savedGameSummary(context);
    final today = widget.clock();
    final dailySeconds = widget.dailyInProgressSeconds(context, today);
    Future<void> newGame() => _run(() => widget.onNewGame(context));

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Statistics',
              icon: const Icon(Icons.bar_chart_rounded),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: widget.statsBuilder)),
            ),
            IconButton(
              tooltip: 'Daily streak',
              icon: const Icon(Icons.calendar_month_rounded),
              onPressed: _openStreak,
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: widget.settingsBuilder),
                );
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
        const Spacer(flex: 2),
        Center(child: widget.logo),
        const SizedBox(height: 20),
        if (widget.heading != null)
          widget.heading!
        else ...[
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w300,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.tagline,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted),
          ),
        ],
        const Spacer(flex: 2),
        const SizedBox(height: 20),
        StreakCounter(today: today, onTap: _openRewards),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: services.streak,
          builder: (context, _) {
            final completed = services.streak.isCompleted(today);
            return DailyCard(
              title: widget.dailyTitle,
              completedText: widget.dailyDoneText,
              date: today,
              completed: completed,
              inProgressSeconds: dailySeconds,
              // A finished daily game is not replayed; show the calendar
              // it was added to instead.
              onTap: completed
                  ? _openStreak
                  : () => _run(() => widget.onOpenDaily(context, today)),
            );
          },
        ),
        const SizedBox(height: 16),
        if (saved != null) ...[
          FilledButton(
            onPressed: () => _run(() => widget.onContinue(context)),
            child: Text('Continue  ·  $saved'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: newGame, child: const Text('New game')),
        ] else
          FilledButton(onPressed: newGame, child: const Text('New game')),
        const Spacer(),
        const SizedBox(height: 12),
      ],
    );

    return CalmScaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          // Spreads out on tall screens; scrolls instead of overflowing on
          // short ones or with larger text.
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The home screen's card for today's daily game.
class DailyCard extends StatelessWidget {
  const DailyCard({
    super.key,
    required this.date,
    required this.completed,
    required this.onTap,
    this.title = 'Daily puzzle',
    this.completedText = 'Solved today · come back tomorrow',
    this.inProgressSeconds,
  });

  final String title;
  final String completedText;
  final DateTime date;
  final bool completed;
  final VoidCallback onTap;

  /// Time already spent on today's unfinished game, if it was started.
  final int? inProgressSeconds;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  completed ? Icons.check_rounded : Icons.wb_twilight_rounded,
                  color: colors.accent,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      completed
                          ? completedText
                          : inProgressSeconds != null
                          ? 'In progress · ${formatDuration(inProgressSeconds!)}'
                          : longDate(date),
                      style: TextStyle(color: colors.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(
                completed
                    ? Icons.calendar_month_rounded
                    : Icons.play_arrow_rounded,
                color: colors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of a difficulty sheet.
@immutable
class DifficultyChoice<T> {
  const DifficultyChoice({
    required this.value,
    required this.label,
    required this.blurb,
  });

  final T value;
  final String label;

  /// A few words about what to expect.
  final String blurb;
}

/// Slides up a sheet listing [choices] (easiest first) and returns the one
/// the player picked, or null if they closed it.
Future<T?> showDifficultySheet<T>(
  BuildContext context, {
  required List<DifficultyChoice<T>> choices,
  String title = 'Choose difficulty',
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: CalmColors.of(context).surface,
    showDragHandle: true,
    // As tall as its content needs (larger text makes it taller).
    isScrollControlled: true,
    builder: (_) => _DifficultySheet<T>(title: title, choices: choices),
  );
}

/// Asks before a new game replaces an unfinished one. True means go ahead.
Future<bool> confirmReplaceUnfinishedGame(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Start a new game?'),
      content: const Text('Your unfinished game will be replaced.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep playing'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('New game'),
        ),
      ],
    ),
  );
  return ok == true;
}

class _DifficultySheet<T> extends StatelessWidget {
  const _DifficultySheet({required this.title, required this.choices});

  final String title;
  final List<DifficultyChoice<T>> choices;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final (index, choice) in choices.indexed)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(choice.label),
                subtitle: Text(
                  choice.blurb,
                  style: TextStyle(color: colors.textMuted),
                ),
                // One dot per level, filled up to this one.
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    choices.length,
                    (i) => Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: CircleAvatar(
                        radius: 4,
                        backgroundColor: i <= index
                            ? colors.accent
                            : colors.surfaceHigh,
                      ),
                    ),
                  ),
                ),
                onTap: () => Navigator.pop(context, choice.value),
              ),
          ],
        ),
      ),
    );
  }
}
