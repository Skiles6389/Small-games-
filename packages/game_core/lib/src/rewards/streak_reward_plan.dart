import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';

enum RewardKind { hint, freeze, theme, badge }

/// One thing a streak milestone gives: free hints, streak freezes, a color
/// theme or a badge. Everything is free and stays inside the game.
@immutable
class StreakReward {
  /// Hints that skip the ad.
  const StreakReward.hints([this.amount = 1])
    : kind = RewardKind.hint,
      id = null,
      name = null;

  /// Each freeze forgives one missed day.
  const StreakReward.freezes([this.amount = 1])
    : kind = RewardKind.freeze,
      id = null,
      name = null;

  /// Unlocks the theme with this id (see `CalmThemes`).
  const StreakReward.theme(String this.id)
    : kind = RewardKind.theme,
      amount = 1,
      name = null;

  /// A badge shown next to the streak.
  const StreakReward.badge(String this.id, {required String this.name})
    : kind = RewardKind.badge,
      amount = 1;

  final RewardKind kind;
  final int amount;

  /// The theme or badge id. Null for hints and freezes.
  final String? id;

  /// The badge's name. Null for everything else.
  final String? name;

  /// "Free hint", "Forest theme", ...
  String get title => switch (kind) {
    RewardKind.hint => amount == 1 ? 'Free hint' : '$amount free hints',
    RewardKind.freeze =>
      amount == 1 ? 'Streak freeze' : '$amount streak freezes',
    RewardKind.theme => '${CalmThemes.byId(id).name} theme',
    RewardKind.badge => '$name badge',
  };

  /// One short line saying what the reward is good for.
  String get description => switch (kind) {
    RewardKind.hint => 'Reveals a cell without watching an ad.',
    RewardKind.freeze => 'Saves your streak if you miss one day.',
    RewardKind.theme => 'A new look. Pick it in Settings.',
    RewardKind.badge => 'Shown next to your streak.',
  };

  IconData get icon => switch (kind) {
    RewardKind.hint => Icons.lightbulb_outline_rounded,
    RewardKind.freeze => Icons.ac_unit_rounded,
    RewardKind.theme => Icons.palette_outlined,
    RewardKind.badge => Icons.workspace_premium_outlined,
  };

  @override
  bool operator ==(Object other) =>
      other is StreakReward &&
      other.kind == kind &&
      other.amount == amount &&
      other.id == id &&
      other.name == name;

  @override
  int get hashCode => Object.hash(kind, amount, id, name);

  @override
  String toString() => 'StreakReward($title)';
}

/// The rewards for reaching one streak length.
@immutable
class StreakMilestone {
  const StreakMilestone(this.day, this.rewards, {this.repeats = false});

  /// The streak length that earns it (3 = a 3-day streak).
  final int day;
  final List<StreakReward> rewards;

  /// True for the "every N days" rewards that carry on forever.
  final bool repeats;

  /// "Ember theme + Steady flame badge"
  String get title => rewards.map((r) => r.title).join(' + ');
}

/// A reward that comes round again and again after the last fixed
/// milestone: every [every] days.
@immutable
class RepeatingReward {
  const RepeatingReward({required this.every, required this.rewards})
    : assert(every > 0);

  final int every;
  final List<StreakReward> rewards;
}

/// Which streak lengths earn which rewards.
///
/// A game can pass its own plan to `GameServices`; [standard] is the one
/// the family shares.
@immutable
class StreakRewardPlan {
  const StreakRewardPlan({
    required this.milestones,
    this.repeating = const [],
    this.againReward = const StreakReward.hints(),
  });

  /// Day 3: a free hint. Day 7: the Forest theme. Day 14: a streak freeze.
  /// Day 21: the Dusk theme. Day 30: the Ember theme and a badge. After
  /// that a free hint every 7 days and a streak freeze every 28.
  static const standard = StreakRewardPlan(
    milestones: [
      StreakMilestone(3, [StreakReward.hints()]),
      StreakMilestone(7, [StreakReward.theme('forest')]),
      StreakMilestone(14, [StreakReward.freezes()]),
      StreakMilestone(21, [StreakReward.theme('dusk')]),
      StreakMilestone(30, [
        StreakReward.theme('ember'),
        StreakReward.badge('streak30', name: 'Steady flame'),
      ]),
    ],
    repeating: [
      RepeatingReward(every: 7, rewards: [StreakReward.hints()]),
      RepeatingReward(every: 28, rewards: [StreakReward.freezes()]),
    ],
  );

  /// One-time milestones, sorted by day.
  final List<StreakMilestone> milestones;

  /// Rewards that repeat after the last one-time milestone.
  final List<RepeatingReward> repeating;

  /// What a one-time milestone gives when it is reached again in a later
  /// streak (its real reward is only given the first time).
  final StreakReward againReward;

  /// The day of the last one-time milestone (0 if there are none).
  int get lastFixedDay => milestones.isEmpty ? 0 : milestones.last.day;

  /// The milestone for a streak of exactly [day] days, or null.
  StreakMilestone? milestoneAt(int day) {
    for (final m in milestones) {
      if (m.day == day) return m;
    }
    final past = day - lastFixedDay;
    if (past <= 0) return null;
    final rewards = [
      for (final r in repeating)
        if (past % r.every == 0) ...r.rewards,
    ];
    return rewards.isEmpty
        ? null
        : StreakMilestone(day, rewards, repeats: true);
  }

  /// The first milestone day after a streak of [streak] days, or null if
  /// the plan has nothing more to give.
  int? nextMilestoneDay(int streak) {
    for (final m in milestones) {
      if (m.day > streak) return m.day;
    }
    if (repeating.isEmpty) return null;
    final past = math.max(streak, lastFixedDay) - lastFixedDay;
    final steps = [for (final r in repeating) (past ~/ r.every + 1) * r.every];
    return lastFixedDay + steps.reduce(math.min);
  }

  /// The last milestone day at or before a streak of [streak] days (0 if
  /// none). Progress bars start here.
  int previousMilestoneDay(int streak) {
    var previous = 0;
    for (final m in milestones) {
      if (m.day <= streak) previous = m.day;
    }
    final past = streak - lastFixedDay;
    if (past > 0 && repeating.isNotEmpty) {
      final steps = [for (final r in repeating) (past ~/ r.every) * r.every];
      previous = lastFixedDay + steps.reduce(math.max);
    }
    return previous;
  }

  /// The streak length that unlocks the theme [themeId], or null if no
  /// milestone does (such a theme is free for everyone).
  int? unlockDayForTheme(String themeId) {
    for (final m in milestones) {
      for (final r in m.rewards) {
        if (r.kind == RewardKind.theme && r.id == themeId) return m.day;
      }
    }
    return null;
  }

  /// The day of the one-time milestone that gives [reward], or null.
  int? dayOf(StreakReward reward) {
    for (final m in milestones) {
      if (m.rewards.contains(reward)) return m.day;
    }
    return null;
  }

  /// Every badge the plan can give.
  List<StreakReward> get badges => [
    for (final m in milestones)
      for (final r in m.rewards)
        if (r.kind == RewardKind.badge) r,
  ];
}
