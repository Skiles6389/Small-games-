import 'package:flutter/foundation.dart';

import '../daily/daily_puzzle.dart';
import '../daily/streak_tracker.dart';
import '../storage/key_value_store.dart';
import 'streak_reward_plan.dart';

/// A reward the player was just given, and the streak day that earned it.
@immutable
class GrantedReward {
  const GrantedReward({required this.day, required this.reward});

  final int day;
  final StreakReward reward;

  @override
  String toString() => 'GrantedReward(day $day: ${reward.title})';
}

/// Hands out the rewards of a [StreakRewardPlan] as the daily streak grows,
/// and keeps what the player owns: free hints, unlocked themes and badges.
/// (Streak freezes are kept by the [StreakTracker], which also uses them.)
///
/// The promises it keeps:
///
/// * A reward is given once. Solving the same day again, or restarting the
///   app, never gives it a second time.
/// * Nothing earned is ever taken away, whatever happens to the streak.
/// * A one-time milestone gives its real reward the first time. Reaching
///   that day again in a later streak gives [StreakRewardPlan.againReward]
///   instead, so starting over is still worth it.
class StreakRewards extends ChangeNotifier {
  StreakRewards(
    this._store, {
    required String gameId,
    required this.streak,
    this.plan = StreakRewardPlan.standard,
  }) : _key = '$gameId.rewards' {
    final data = _store.getJson(_key) ?? const {};
    final hints = data['hints'];
    _hints = hints is int && hints > 0 ? hints : 0;
    _themes.addAll(_strings(data['themes']));
    _badges.addAll(_strings(data['badges']));
    final claimed = data['claimed'];
    if (claimed is List) _claimed.addAll(claimed.whereType<int>());
    final lastKey = data['last'];
    final last = DailyPuzzle.parseKey(lastKey is String ? lastKey : null);
    _lastGranted = last == null ? null : DailyPuzzle.dateKey(last);
  }

  static Iterable<String> _strings(Object? raw) =>
      raw is List ? raw.whereType<String>() : const [];

  final KeyValueStore _store;
  final String _key;

  /// The streak these rewards belong to.
  final StreakTracker streak;
  final StreakRewardPlan plan;

  int _hints = 0;
  final Set<String> _themes = {};
  final Set<String> _badges = {};

  /// Days of the one-time milestones that were already earned.
  final Set<int> _claimed = {};

  /// Date key of the last solved day that was checked for rewards.
  String? _lastGranted;

  /// Free hints waiting to be used.
  int get hints => _hints;

  /// Streak freezes waiting to be used.
  int get freezes => streak.freezes;

  /// Ids of the themes unlocked by rewards.
  Set<String> get unlockedThemeIds => Set.unmodifiable(_themes);

  /// The badges the player has earned.
  List<StreakReward> get earnedBadges => [
    for (final badge in plan.badges)
      if (_badges.contains(badge.id)) badge,
  ];

  /// True once the one-time milestone at [day] was earned.
  bool isEarned(int day) => _claimed.contains(day);

  /// Themes that no milestone unlocks are free for everyone.
  bool isThemeUnlocked(String themeId) =>
      plan.unlockDayForTheme(themeId) == null || _themes.contains(themeId);

  /// What a streak of exactly [day] days would give right now: the
  /// milestone's rewards, or the "again" bonus if it was earned before.
  List<StreakReward> rewardsAt(int day) {
    final milestone = plan.milestoneAt(day);
    if (milestone == null) return const [];
    if (milestone.repeats || !isEarned(day)) return milestone.rewards;
    return [plan.againReward];
  }

  /// Call after a new day was added to the streak on [date], taking it from
  /// [from] to [to] days. Returns the rewards that were just given.
  ///
  /// Each date is only ever looked at once, and dates on or before the last
  /// one are ignored, so setting the clock back cannot earn rewards twice.
  Future<List<GrantedReward>> onStreakAdvanced({
    required DateTime date,
    required int from,
    required int to,
  }) async {
    final key = DailyPuzzle.dateKey(date);
    final last = _lastGranted;
    if (last != null && key.compareTo(last) <= 0) return const [];
    _lastGranted = key;

    final granted = <GrantedReward>[];
    // Normally one day at a time; a broken streak starts again at day 1.
    final first = from < to ? from + 1 : to;
    for (var day = first; day <= to; day++) {
      for (final reward in rewardsAt(day)) {
        await _give(reward);
        granted.add(GrantedReward(day: day, reward: reward));
      }
      if (plan.milestoneAt(day)?.repeats == false) _claimed.add(day);
    }
    await _persist();
    notifyListeners();
    return granted;
  }

  /// Gives any one-time milestone the best streak has already passed but
  /// that was never handed out. This covers players who built a streak
  /// before rewards existed. Safe to call at every start.
  Future<List<GrantedReward>> catchUp() async {
    final granted = <GrantedReward>[];
    for (final milestone in plan.milestones) {
      if (milestone.day > streak.bestStreak || isEarned(milestone.day)) {
        continue;
      }
      for (final reward in milestone.rewards) {
        await _give(reward);
        granted.add(GrantedReward(day: milestone.day, reward: reward));
      }
      _claimed.add(milestone.day);
    }
    if (granted.isNotEmpty) {
      await _persist();
      notifyListeners();
    }
    return granted;
  }

  /// Uses one free hint. Returns false (and changes nothing) if there are
  /// none.
  Future<bool> spendHint() async {
    if (_hints <= 0) return false;
    _hints--;
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> _give(StreakReward reward) async {
    switch (reward.kind) {
      case RewardKind.hint:
        _hints += reward.amount;
      case RewardKind.freeze:
        await streak.addFreezes(reward.amount);
      case RewardKind.theme:
        _themes.add(reward.id!);
      case RewardKind.badge:
        _badges.add(reward.id!);
    }
  }

  Future<void> _persist() => _store.setJson(_key, {
    'hints': _hints,
    'themes': _themes.toList()..sort(),
    'badges': _badges.toList()..sort(),
    'claimed': _claimed.toList()..sort(),
    'last': _lastGranted,
  });
}
