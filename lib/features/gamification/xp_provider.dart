import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class XpNotifier extends StateNotifier<int> {
  XpNotifier() : super(0) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getInt('xp') ?? 0;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('xp', state);
  }

  Future<void> add(int value) async {
    state = (state + value).clamp(0, 1000000);
    await _save();
  }

  Future<void> reset() async {
    state = 0;
    await _save();
  }
}

final xpProvider =
    StateNotifierProvider<XpNotifier, int>((ref) => XpNotifier());
