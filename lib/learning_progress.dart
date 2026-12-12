import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LearningProgress {
  LearningProgress(this.preferences);

  static const _key = 'learning.progress';
  static const capacity = 5;
  static const _recharge = Duration(minutes: 30);

  final SharedPreferences preferences;

  Map<String, dynamic> get _saved {
    final value = preferences.getString(_key);
    return value == null ? {} : (jsonDecode(value) as Map<String, dynamic>);
  }

  int get xp => _saved['xp'] as int? ?? 0;
  bool get completed => xp > 0;

  int get streak {
    final state = _saved;
    final lastDay = state['day'] as int?;
    return lastDay == null || _dayNumber(DateTime.now()) - lastDay > 1
        ? 0
        : (state['streak'] as int);
  }

  int get coffees => _coffeeState(_saved, DateTime.now()).count;

  Future<bool> useCoffee() async {
    final state = _saved;
    final now = DateTime.now();
    final coffee = _coffeeState(state, now);
    if (coffee.count == 0) return true;
    state['coffees'] = coffee.count - 1;
    state['coffeeClock'] =
        (coffee.count == capacity ? now : coffee.clock).millisecondsSinceEpoch;
    return preferences.setString(_key, jsonEncode(state));
  }

  Future<int?> complete(int award) async {
    final state = _saved;
    final previousXp = state['xp'] as int? ?? 0;
    final earned = previousXp == 0 ? award : 0;
    final today = _dayNumber(DateTime.now());
    final previousDay = state['day'];
    if (previousDay != today) {
      state['streak'] = previousDay == today - 1
          ? (state['streak'] as int) + 1
          : 1;
      state['day'] = today;
    }
    state['xp'] = previousXp + earned;
    return await preferences.setString(_key, jsonEncode(state)) ? earned : null;
  }

  int _dayNumber(DateTime local) =>
      DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  ({int count, DateTime clock}) _coffeeState(
    Map<String, dynamic> state,
    DateTime now,
  ) {
    final count = state['coffees'] as int? ?? capacity;
    final storedClock = state['coffeeClock'] as int?;
    if (storedClock == null || count == capacity) {
      return (count: capacity, clock: now);
    }
    final clock = DateTime.fromMillisecondsSinceEpoch(storedClock);
    final recharges = (now.difference(clock).inMinutes ~/ _recharge.inMinutes)
        .clamp(0, capacity);
    return (
      count: (count + recharges).clamp(0, capacity),
      clock: clock.add(_recharge * recharges),
    );
  }
}
