import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/roles.dart';

class RankEntry {
  final int userId;
  final String name;
  final String city;
  final String team;
  final int score; // points / xp / nombre de deals
  final int rank;
  const RankEntry({
    required this.userId,
    required this.name,
    required this.city,
    required this.team,
    required this.score,
    required this.rank,
  });
}

class RankingsRepository {
  final _teamCtrl = StreamController<List<RankEntry>>.broadcast();
  final _cityCtrl = StreamController<List<RankEntry>>.broadcast();

  RankingsRepository() {
    // seed mock
    final team = List.generate(15, (i) {
      return RankEntry(
        userId: i + 1,
        name: 'Membre ${i + 1}',
        city: 'Marseille',
        team: 'Team Alpha',
        score: 1000 - i * 37,
        rank: i + 1,
      );
    });
    final city = List.generate(20, (i) {
      return RankEntry(
        userId: i + 1,
        name: 'User ${i + 1}',
        city: 'Marseille',
        team: i % 2 == 0 ? 'Team Alpha' : 'Team Beta',
        score: 900 - i * 21,
        rank: i + 1,
      );
    });
    _teamCtrl.add(team);
    _cityCtrl.add(city);
  }

  Stream<List<RankEntry>> teamRanking() => _teamCtrl.stream;
  Stream<List<RankEntry>> cityRanking() => _cityCtrl.stream;
  Future<void> refreshRandom() async {
    await Future.delayed(const Duration(milliseconds: 400));
  }

  void dispose() {
    _teamCtrl.close();
    _cityCtrl.close();
  }
}

final rankingsRepoProvider = Provider<RankingsRepository>((ref) {
  final repo = RankingsRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

final teamRankingProvider = StreamProvider<List<RankEntry>>((ref) {
  return ref.watch(rankingsRepoProvider).teamRanking();
});

final cityRankingProvider = StreamProvider<List<RankEntry>>((ref) {
  return ref.watch(rankingsRepoProvider).cityRanking();
});
