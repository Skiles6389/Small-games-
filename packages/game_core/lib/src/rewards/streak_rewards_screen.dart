import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../daily/streak_calendar.dart';
import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../util/format.dart';
import 'streak_counter.dart';
import 'streak_reward_plan.dart';
import '../widgets/calm_scaffold.dart';

/// A full screen about the daily streak and what it earns: the streak with
/// a progress bar to the next reward, what the player owns, every
/// milestone, and the streak rules in plain words.
///
/// Reads the streak and rewards from [GameServices].
class StreakRewardsScreen extends StatelessWidget {
  const StreakRewardsScreen({super.key, required this.today});

  /// "Now" (passed in so tests and the home screen agree on the date).
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final colors = CalmColors.of(context);
    final tracker = services.streak;
    final rewards = services.rewards;
    final plan = rewards.plan;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: colors.textMuted,
          fontSize: 12,
          letterSpacing: 1.2,
        ),
      ),
    );

    return CalmScaffold(
      appBar: AppBar(
        title: const Text('Streak rewards'),
        actions: [
          IconButton(
            tooltip: 'Streak calendar',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DailyStreakScreen(today: today),
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([tracker, rewards]),
        builder: (context, _) {
          final streak = tracker.currentStreak(today);
          final next = plan.nextMilestoneDay(streak);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _Header(
                streak: streak,
                best: tracker.bestStreak,
                next: next,
                previous: plan.previousMilestoneDay(streak),
                nextRewards: next == null ? const [] : rewards.rewardsAt(next),
                freezeReady: tracker.freezeReady(today),
                solvedToday: tracker.isCompleted(today),
              ),
              section('You have'),
              Row(
                children: [
                  Expanded(
                    child: _Owned(
                      key: const ValueKey('owned-hints'),
                      icon: Icons.lightbulb_outline_rounded,
                      count: rewards.hints,
                      label: rewards.hints == 1 ? 'Free hint' : 'Free hints',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Owned(
                      key: const ValueKey('owned-freezes'),
                      icon: Icons.ac_unit_rounded,
                      count: tracker.freezes,
                      label: tracker.freezes == 1
                          ? 'Streak freeze'
                          : 'Streak freezes',
                    ),
                  ),
                ],
              ),
              for (final badge in rewards.earnedBadges) ...[
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.workspace_premium_rounded,
                      color: colors.accent,
                    ),
                    title: Text(badge.title),
                    subtitle: Text(
                      'Earned with a ${plan.dayOf(badge)}-day streak',
                      style: TextStyle(color: colors.textMuted),
                    ),
                  ),
                ),
              ],
              section('Milestones'),
              Card(
                child: Column(
                  children: [
                    for (final m in plan.milestones)
                      _MilestoneRow(
                        key: ValueKey('milestone-${m.day}'),
                        day: '${m.day}',
                        title: m.title,
                        icon: m.rewards.first.icon,
                        earned: rewards.isEarned(m.day),
                        isNext: m.day == next && !rewards.isEarned(m.day),
                        subtitle: _milestoneNote(
                          m,
                          streak: streak,
                          earned: rewards.isEarned(m.day),
                          next: next,
                          again: plan.againReward,
                        ),
                      ),
                    for (final r in plan.repeating)
                      _MilestoneRow(
                        day: '+${r.every}',
                        title: r.rewards.map((x) => x.title).join(' + '),
                        icon: r.rewards.first.icon,
                        earned: false,
                        isNext: false,
                        repeating: true,
                        subtitle:
                            'Every ${r.every} days after day '
                            '${plan.lastFixedDay}',
                      ),
                  ],
                ),
              ),
              section('How streaks work'),
              const Card(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18, 16, 18, 6),
                  child: Column(
                    children: [
                      _Rule(
                        'Solve the daily puzzle to add a day. A day is a '
                        'date on your calendar, and each day counts once.',
                      ),
                      _Rule(
                        'Miss a day and the streak starts again, unless you '
                        'have a streak freeze. A freeze is used by itself to '
                        'cover one missed day.',
                      ),
                      _Rule(
                        'Missing two days in a row always starts the streak '
                        'again.',
                      ),
                      _Rule(
                        'Everything you earn is yours to keep, even if the '
                        'streak starts again.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _milestoneNote(
    StreakMilestone m, {
    required int streak,
    required bool earned,
    required int? next,
    required StreakReward again,
  }) {
    if (earned) {
      return streak >= m.day
          ? 'Day ${m.day} · Earned'
          : 'Day ${m.day} · Earned · reach it again for a '
                '${again.title.toLowerCase()}';
    }
    if (m.day == next) {
      return 'Day ${m.day} · ${dayCount(m.day - streak)} to go';
    }
    return 'Day ${m.day}';
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.streak,
    required this.best,
    required this.next,
    required this.previous,
    required this.nextRewards,
    required this.freezeReady,
    required this.solvedToday,
  });

  final int streak;
  final int best;
  final int? next;
  final int previous;
  final List<StreakReward> nextRewards;
  final bool freezeReady;
  final bool solvedToday;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final next = this.next;
    final String note;
    if (freezeReady) {
      note =
          'You missed yesterday. Solve today and a streak freeze keeps '
          'your streak.';
    } else if (streak == 0) {
      note = "Solve today's puzzle to start a streak.";
    } else if (solvedToday) {
      note = 'Today is done. Come back tomorrow to keep it going.';
    } else {
      note = "Solve today's puzzle to reach day ${streak + 1}.";
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StreakFlame(size: 60, lit: streak > 0),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '$streak',
                              style: TextStyle(
                                fontSize: 34,
                                height: 1,
                                fontWeight: FontWeight.w600,
                                color: streak > 0
                                    ? colors.accent
                                    : colors.textMuted,
                              ),
                            ),
                            const TextSpan(
                              text: '  day streak',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        key: const ValueKey('rewards-streak'),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Best streak: ${dayCount(best)}',
                        style: TextStyle(color: colors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (next != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Next: ${nextRewards.map((r) => r.title).join(' + ')}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${dayCount(next - streak)} to go',
                    key: const ValueKey('rewards-progress'),
                    style: TextStyle(color: colors.textMuted, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ((streak - previous) / math.max(1, next - previous))
                      .clamp(0.0, 1.0),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(note, style: TextStyle(color: colors.textMuted, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class _Owned extends StatelessWidget {
  const _Owned({
    super.key,
    required this.icon,
    required this.count,
    required this.label,
  });

  final IconData icon;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final has = count > 0;
    return Semantics(
      container: true,
      label: '$count $label',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: has ? colors.accent : colors.textMuted),
              const SizedBox(width: 10),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: has ? colors.text : colors.textMuted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: colors.textMuted, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    super.key,
    required this.day,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.earned,
    required this.isNext,
    this.repeating = false,
  });

  final String day;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool earned;
  final bool isNext;
  final bool repeating;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final Widget mark;
    if (earned) {
      mark = Icon(Icons.check_rounded, size: 22, color: colors.background);
    } else if (repeating) {
      mark = Icon(Icons.autorenew_rounded, size: 20, color: colors.textMuted);
    } else {
      mark = MediaQuery.withNoTextScaling(
        child: Text(
          day,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: isNext ? colors.accent : colors.textMuted,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: earned ? colors.accent : colors.surfaceHigh,
              border: isNext
                  ? Border.all(color: colors.accent, width: 2)
                  : null,
            ),
            child: mark,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: earned || isNext ? colors.text : colors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: colors.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            icon,
            size: 20,
            color: earned || isNext ? colors.accent : colors.textMuted,
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7, right: 10),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
