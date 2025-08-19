import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/roles.dart';
import '../../data/rankings_repository.dart';

class RankingsPage extends ConsumerWidget {
  const RankingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Classements'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Équipe'),
            Tab(text: 'Ville'),
          ]),
        ),
        body: TabBarView(
          children: [
            _RankingTab(asyncList: teamRankingProvider),
            _RankingTab(asyncList: cityRankingProvider),
          ],
        ),
      ),
    );
  }
}

class _RankingTab extends ConsumerWidget {
  const _RankingTab({required this.asyncList});
  final AlwaysAliveProviderBase<AsyncValue<List<RankEntry>>> asyncList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final async = ref.watch(asyncList);
    return RefreshIndicator(
      onRefresh: () => ref.read(rankingsRepoProvider).refreshRandom(),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (list) {
          final myIndex = list.indexWhere((e) => e.userId == uid);
          return ListView.builder(
            itemCount: list.length + (myIndex == -1 ? 0 : 1),
            itemBuilder: (_, i) {
              if (i == list.length && myIndex != -1) {
                // Spacer then my sticky card
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: _MyRankCard(entry: list[myIndex]),
                );
              }
              final e = list[i];
              return ListTile(
                leading: CircleAvatar(
                  child: Text('${e.rank}'),
                ),
                title: Text(e.name),
                subtitle: Text('${e.team} • ${e.city}'),
                trailing: Text('${e.score}'),
              );
            },
          );
        },
      ),
    );
  }
}

class _MyRankCard extends StatelessWidget {
  const _MyRankCard({required this.entry});
  final RankEntry entry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: cs.onPrimaryContainer.withOpacity(.1),
            child: Text('${entry.rank}',
                style: TextStyle(color: cs.onPrimaryContainer)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.name,
                    style: TextStyle(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w800)),
                Text('${entry.team} • ${entry.city}',
                    style: TextStyle(color: cs.onPrimaryContainer)),
              ],
            ),
          ),
          Text('${entry.score}',
              style: TextStyle(
                  color: cs.onPrimaryContainer, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
