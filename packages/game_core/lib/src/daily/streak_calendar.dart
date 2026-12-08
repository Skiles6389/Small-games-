import 'package:material_ui/material_ui.dart';

import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../util/format.dart';
import 'daily_puzzle.dart';
import 'streak_tracker.dart';
import '../widgets/calm_scaffold.dart';

/// One month as a grid of days, Monday first. Finished days are filled in,
/// days covered by a streak freeze get a snowflake, and today gets a ring.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.year,
    required this.month,
    required this.completedDays,
    this.frozenDays = const {},
    this.today,
  });

  final int year;
  final int month;

  /// Days of the month (1-31) to mark as finished.
  final Set<int> completedDays;

  /// Missed days that a streak freeze covered.
  final Set<int> frozenDays;

  /// Marks today and greys out the days after it.
  final DateTime? today;

  static const _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final daysInMonth = DateTime.utc(year, month + 1, 0).day;
    // Empty slots before day 1 (Monday = 0).
    final offset = DateTime.utc(year, month, 1).weekday - 1;
    final rows = ((offset + daysInMonth) / 7).ceil();
    final todayDate = today == null ? null : DailyPuzzle.dateOnly(today!);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final letter in _weekdayLetters)
              Expanded(
                child: Center(
                  child: Text(
                    letter,
                    style: TextStyle(color: colors.textMuted, fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var row = 0; row < rows; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: _buildDay(
                    row * 7 + col - offset + 1,
                    daysInMonth,
                    todayDate,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildDay(int day, int daysInMonth, DateTime? todayDate) {
    if (day < 1 || day > daysInMonth) {
      return const AspectRatio(aspectRatio: 1);
    }
    final date = DateTime.utc(year, month, day);
    return _DayCell(
      key: ValueKey('calendar-day-$day'),
      day: day,
      completed: completedDays.contains(day),
      frozen: frozenDays.contains(day),
      isToday: todayDate != null && date == todayDate,
      isFuture: todayDate != null && date.isAfter(todayDate),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.completed,
    required this.frozen,
    required this.isToday,
    required this.isFuture,
  });

  final int day;
  final bool completed;
  final bool frozen;
  final bool isToday;
  final bool isFuture;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final Color textColor;
    if (completed) {
      textColor = colors.background;
    } else if (isFuture) {
      textColor = colors.textMuted.withValues(alpha: 0.45);
    } else {
      textColor = isToday ? colors.text : colors.textMuted;
    }
    return Semantics(
      // Its own node, so a screen reader can step through the days.
      container: true,
      label:
          '$day'
          '${completed ? ', solved' : ''}'
          '${frozen ? ', streak freeze used' : ''}'
          '${isToday ? ', today' : ''}',
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: completed ? colors.accent : null,
              border: isToday
                  ? Border.all(
                      color: completed ? colors.text : colors.accent,
                      width: 2,
                    )
                  : frozen
                  ? Border.all(color: colors.boxLine, width: 1.5)
                  : null,
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: frozen
                      ? Icon(
                          Icons.ac_unit_rounded,
                          size: 16,
                          color: colors.text.withValues(alpha: 0.8),
                        )
                      : Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: completed || isToday
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: textColor,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A full screen with the current and best streak and a month-by-month
/// calendar of finished daily puzzles. Reads the app's [StreakTracker].
class DailyStreakScreen extends StatefulWidget {
  const DailyStreakScreen({super.key, required this.today});

  /// "Now" (passed in so tests and the home screen agree on the date).
  final DateTime today;

  @override
  State<DailyStreakScreen> createState() => _DailyStreakScreenState();
}

class _DailyStreakScreenState extends State<DailyStreakScreen> {
  late int _year = widget.today.year;
  late int _month = widget.today.month;

  /// Months are compared as one number, e.g. November 2026 -> 24322.
  static int _monthNumber(int year, int month) => year * 12 + month - 1;

  void _move(int months) {
    final shifted = DateTime.utc(_year, _month + months);
    setState(() {
      _year = shifted.year;
      _month = shifted.month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final streak = GameServices.of(context).streak;
    final today = widget.today;

    return CalmScaffold(
      appBar: AppBar(title: const Text('Daily streak')),
      body: ListenableBuilder(
        listenable: streak,
        builder: (context, _) {
          final shown = _monthNumber(_year, _month);
          final first = streak.firstCompleted;
          final earliest = first == null
              ? _monthNumber(today.year, today.month)
              : _monthNumber(first.year, first.month);
          final canGoBack = shown > earliest;
          final canGoForward = shown < _monthNumber(today.year, today.month);
          final solvedToday = streak.isCompleted(today);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Row(
                    children: [
                      _Figure(
                        label: 'Current streak',
                        value: '${streak.currentStreak(today)}',
                        accent: true,
                      ),
                      _Figure(
                        label: 'Best streak',
                        value: '${streak.bestStreak}',
                      ),
                      _Figure(
                        label: 'Days solved',
                        value: '${streak.totalCompleted}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Previous month',
                            icon: const Icon(Icons.chevron_left_rounded),
                            onPressed: canGoBack ? () => _move(-1) : null,
                          ),
                          Expanded(
                            child: Text(
                              '${monthName(_month)} $_year',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Next month',
                            icon: const Icon(Icons.chevron_right_rounded),
                            onPressed: canGoForward ? () => _move(1) : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      MonthCalendar(
                        year: _year,
                        month: _month,
                        completedDays: streak.completedDaysIn(_year, _month),
                        frozenDays: streak.frozenDaysIn(_year, _month),
                        today: today,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _LegendDot(color: colors.accent, filled: true),
                  const SizedBox(width: 6),
                  Text('Solved', style: TextStyle(color: colors.textMuted)),
                  const SizedBox(width: 20),
                  _LegendDot(color: colors.accent, filled: false),
                  const SizedBox(width: 6),
                  Text('Today', style: TextStyle(color: colors.textMuted)),
                  if (streak.freezesUsed > 0) ...[
                    const SizedBox(width: 20),
                    Icon(
                      Icons.ac_unit_rounded,
                      size: 15,
                      color: colors.text.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 6),
                    Text('Freeze', style: TextStyle(color: colors.textMuted)),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              Text(
                solvedToday
                    ? "Today's puzzle is solved. See you tomorrow."
                    : "Solve today's puzzle to keep your streak going.",
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w400,
              color: accent ? colors.accent : colors.text,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(color: colors.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.filled});

  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? color : null,
        border: filled ? null : Border.all(color: color, width: 2),
      ),
    );
  }
}
