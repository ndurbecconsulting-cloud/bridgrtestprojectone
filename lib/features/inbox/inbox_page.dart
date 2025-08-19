import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/app_scaffold.dart';

final _date = DateFormat.yMMMd('fr_FR');
final _time = DateFormat.Hm('fr_FR');

/// Modèle simple d'item dans l'inbox.
class InboxItem {
  final int id;
  final String address;
  final double distanceKm;
  final DateTime assignedAt;
  final DateTime expiresAt;
  final String status; // ASSIGNED | ACCEPTED | DECLINED

  const InboxItem({
    required this.id,
    required this.address,
    required this.distanceKm,
    required this.assignedAt,
    required this.expiresAt,
    required this.status,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  InboxItem copyWith({String? status}) => InboxItem(
        id: id,
        address: address,
        distanceKm: distanceKm,
        assignedAt: assignedAt,
        expiresAt: expiresAt,
        status: status ?? this.status,
      );
}

/// State du controller: Async + message d'erreur optionnel.
class InboxState {
  final AsyncValue<List<InboxItem>> items;
  final String? error;

  const InboxState({required this.items, this.error});

  InboxState copyWith({
    AsyncValue<List<InboxItem>>? items,
    String? error,
  }) =>
      InboxState(items: items ?? this.items, error: error);
}

/// Controller Riverpod (mock data prêt à être branché à ton backend)
class InboxController extends StateNotifier<InboxState> {
  InboxController() : super(const InboxState(items: AsyncValue.loading())) {
    _load();
  }

  Future<void> _load() async {
    try {
      // TODO: remplace par un appel repo → Xano / API.
      await Future.delayed(const Duration(milliseconds: 400));
      final now = DateTime.now();
      final mock = List.generate(6, (i) {
        final assign = now.subtract(Duration(minutes: i * 3));
        final exp = assign.add(const Duration(minutes: 15));
        return InboxItem(
          id: i + 1,
          address: '${12 + i} rue du Port, 33000 Bordeaux',
          distanceKm: (0.8 + i * 0.7),
          assignedAt: assign,
          expiresAt: exp,
          status: 'ASSIGNED',
        );
      });
      state = InboxState(items: AsyncValue.data(mock));
    } catch (e, st) {
      state = InboxState(items: AsyncValue.error(e, st), error: '$e');
    }
  }

  Future<void> refresh() async {
    state = state.copyWith(items: const AsyncValue.loading(), error: null);
    await _load();
  }

  Future<void> accept(int id) async {
    try {
      await Future.delayed(const Duration(milliseconds: 220));
      final current = state.items.valueOrNull ?? [];
      final updated = [
        for (final it in current)
          if (it.id == id) it.copyWith(status: 'ACCEPTED') else it
      ];
      state = state.copyWith(items: AsyncValue.data(updated));
    } catch (e) {
      state = state.copyWith(error: 'Erreur accept: $e');
    }
  }

  Future<void> decline(int id) async {
    try {
      await Future.delayed(const Duration(milliseconds: 220));
      final current = state.items.valueOrNull ?? [];
      final updated = [
        for (final it in current)
          if (it.id == id) it.copyWith(status: 'DECLINED') else it
      ];
      state = state.copyWith(items: AsyncValue.data(updated));
    } catch (e) {
      state = state.copyWith(error: 'Erreur decline: $e');
    }
  }
}

final inboxProvider = StateNotifierProvider<InboxController, InboxState>((ref) {
  return InboxController();
});

enum InboxFilter { all, expiring, accepted, declined }

final inboxFilterProvider = StateProvider<InboxFilter>((_) => InboxFilter.all);

class AgentInboxPage extends ConsumerWidget {
  const AgentInboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(inboxProvider);
    final filter = ref.watch(inboxFilterProvider);

    final body = st.items.when(
      loading: () => const _InboxSkeleton(),
      error: (e, _) => _ErrorBanner(
        message: '$e',
        onRetry: () => ref.read(inboxProvider.notifier).refresh(),
      ),
      data: (items) {
        final filtered = _applyFilter(items, filter);
        return RefreshIndicator(
          onRefresh: () => ref.read(inboxProvider.notifier).refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (st.error != null) ...[
                _ErrorBanner(
                  message: st.error!,
                  onRetry: () => ref.read(inboxProvider.notifier).refresh(),
                ),
                const SizedBox(height: 12),
              ],
              _HeaderChips(
                filter: filter,
                onChanged: (f) =>
                    ref.read(inboxFilterProvider.notifier).state = f,
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const _EmptyInbox()
              else
                ...filtered.map(
                  (it) => _InboxCard(
                    item: it,
                    onAccept: () async {
                      try {
                        await HapticFeedback.mediumImpact();
                      } catch (_) {}
                      await ref.read(inboxProvider.notifier).accept(it.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Lead #${it.id} accepté ✅'),
                          ),
                        );
                      }
                    },
                    onDecline: () async {
                      final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Décliner ce lead ?'),
                              content: const Text(
                                  'Il sera immédiatement réattribué à un autre agent.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(false),
                                  child: const Text('Annuler'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.of(ctx).pop(true),
                                  child: const Text('Décliner'),
                                ),
                              ],
                            ),
                          ) ??
                          false;
                      if (!confirm) return;
                      try {
                        await HapticFeedback.lightImpact();
                      } catch (_) {}
                      await ref.read(inboxProvider.notifier).decline(it.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Lead #${it.id} décliné'),
                          ),
                        );
                      }
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );

    return AppScaffold(
      title: 'Inbox Agent',
      body: body,
    );
  }

  List<InboxItem> _applyFilter(List<InboxItem> items, InboxFilter f) {
    switch (f) {
      case InboxFilter.all:
        return items;
      case InboxFilter.expiring:
        final now = DateTime.now();
        return items.where((it) {
          if (it.status != 'ASSIGNED') return false;
          final remain = it.expiresAt.difference(now);
          return !it.isExpired && remain.inMinutes <= 5;
        }).toList()
          ..sort((a, b) =>
              a.expiresAt.compareTo(b.expiresAt)); // les plus urgents en 1er
      case InboxFilter.accepted:
        return items.where((it) => it.status == 'ACCEPTED').toList();
      case InboxFilter.declined:
        return items.where((it) => it.status == 'DECLINED').toList();
    }
  }
}

/// Bandeau de filtres
class _HeaderChips extends StatelessWidget {
  const _HeaderChips({required this.filter, required this.onChanged});
  final InboxFilter filter;
  final ValueChanged<InboxFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Tous'),
          selected: filter == InboxFilter.all,
          onSelected: (_) => onChanged(InboxFilter.all),
        ),
        ChoiceChip(
          label: const Text('À expirer'),
          selected: filter == InboxFilter.expiring,
          onSelected: (_) => onChanged(InboxFilter.expiring),
        ),
        ChoiceChip(
          label: const Text('Acceptés'),
          selected: filter == InboxFilter.accepted,
          onSelected: (_) => onChanged(InboxFilter.accepted),
        ),
        ChoiceChip(
          label: const Text('Déclinés'),
          selected: filter == InboxFilter.declined,
          onSelected: (_) => onChanged(InboxFilter.declined),
        ),
      ],
    );
  }
}

/// Carte d’un lead assigné + actions swipe
class _InboxCard extends StatelessWidget {
  const _InboxCard({
    required this.item,
    required this.onAccept,
    required this.onDecline,
  });

  final InboxItem item;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Dismissible(
      key: ValueKey('inbox-${item.id}-${item.status}'),
      background: _swipeBg(
        context,
        icon: Icons.check_circle_outline,
        color: Colors.green,
        alignment: Alignment.centerLeft,
        text: 'Accepter',
      ),
      secondaryBackground: _swipeBg(
        context,
        icon: Icons.close_rounded,
        color: cs.error,
        alignment: Alignment.centerRight,
        text: 'Décliner',
      ),
      confirmDismiss: (direction) async {
        if (item.status != 'ASSIGNED') return false;
        if (direction == DismissDirection.startToEnd) {
          onAccept();
          return true;
        } else {
          onDecline();
          return true;
        }
      },
      child: Card(
        child: ListTile(
          leading: _DistanceBadge(km: item.distanceKm),
          title: Text(
            item.address,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            'Assigné le ${_date.format(item.assignedAt)} à ${_time.format(item.assignedAt)}',
          ),
          trailing: _StatusTrailing(item: item),
          onTap: () => _showDetails(context, item),
        ),
      ),
    );
  }

  Widget _swipeBg(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required Alignment alignment,
    required String text,
  }) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: color.withOpacity(0.12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Text(text,
              style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context, InboxItem it) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(it.address,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                _DistanceBadge(km: it.distanceKm),
                const SizedBox(width: 12),
                Icon(
                  Icons.hourglass_bottom_outlined,
                  size: 16,
                  color: Colors.black54,
                ),
                const SizedBox(width: 6),
                _Countdown(expiresAt: it.expiresAt),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Assigné le ${_date.format(it.assignedAt)} à ${_time.format(it.assignedAt)}\n'
              'Expiration SLA: ${_time.format(it.expiresAt)}',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: it.status == 'ASSIGNED'
                        ? () {
                            Navigator.of(context).pop();
                            onAccept();
                          }
                        : null,
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Accepter'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: it.status == 'ASSIGNED'
                        ? () {
                            Navigator.of(context).pop();
                            onDecline();
                          }
                        : null,
                    icon: const Icon(Icons.close),
                    label: const Text('Décliner'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusTrailing extends StatelessWidget {
  const _StatusTrailing({required this.item});
  final InboxItem item;

  @override
  Widget build(BuildContext context) {
    if (item.status == 'ASSIGNED') {
      return _CountdownPill(expiresAt: item.expiresAt);
    }
    final isAccepted = item.status == 'ACCEPTED';
    final cs = Theme.of(context).colorScheme;
    final bg =
        isAccepted ? Colors.green.withOpacity(.12) : cs.error.withOpacity(.12);
    final fg = isAccepted ? Colors.green.shade800 : cs.error;
    final icon = isAccepted ? Icons.check_rounded : Icons.close_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(isAccepted ? 'Accepté' : 'Décliné',
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 12, color: fg)),
        ],
      ),
    );
  }
}

class _DistanceBadge extends StatelessWidget {
  const _DistanceBadge({required this.km});
  final double km;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(
          '${km.toStringAsFixed(1)} km',
          style: TextStyle(
            color: cs.onPrimaryContainer,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Pastille compteur: temps restant avant expiration
class _CountdownPill extends StatelessWidget {
  const _CountdownPill({required this.expiresAt});
  final DateTime expiresAt;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.hourglass_bottom_outlined,
            size: 16, color: Colors.black54),
        const SizedBox(width: 6),
        _Countdown(expiresAt: expiresAt),
      ],
    );
  }
}

/// Texte qui se met à jour chaque seconde (mm:ss) avec couleur d'urgence < 5 min.
class _Countdown extends StatefulWidget {
  const _Countdown({required this.expiresAt});
  final DateTime expiresAt;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late Timer _t;
  Duration _remain = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now();
    setState(() {
      _remain = widget.expiresAt.difference(now);
      if (_remain.isNegative) _remain = Duration.zero;
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalSec = _remain.inSeconds;
    final mm = (totalSec ~/ 60).toString().padLeft(2, '0');
    final ss = (totalSec % 60).toString().padLeft(2, '0');
    final urgent = _remain.inMinutes <= 5 && totalSec > 0;

    final color = totalSec == 0
        ? Colors.grey
        : urgent
            ? Colors.orange
            : Colors.black87;

    return Text(
      totalSec == 0 ? 'expiré' : '$mm:$ss',
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }
}

/// Bannière d’erreur réutilisable
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        dense: true,
        leading: Icon(Icons.error_outline, color: cs.onErrorContainer),
        title: Text(
          'Une erreur est survenue',
          style: TextStyle(
              color: cs.onErrorContainer, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          message,
          style: TextStyle(color: cs.onErrorContainer.withOpacity(0.9)),
        ),
        trailing: TextButton.icon(
          onPressed: onRetry,
          icon: Icon(Icons.refresh, color: cs.onErrorContainer),
          label:
              Text('Réessayer', style: TextStyle(color: cs.onErrorContainer)),
        ),
      ),
    );
  }
}

/// Skeleton pendant le chargement initial
class _InboxSkeleton extends StatelessWidget {
  const _InboxSkeleton();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    Widget bar() => Container(
          height: 12,
          decoration: BoxDecoration(
            color: cs.surfaceVariant.withOpacity(0.6),
            borderRadius: BorderRadius.circular(8),
          ),
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Container(
              width: 80,
              height: 28,
              decoration: BoxDecoration(
                color: cs.surfaceVariant.withOpacity(0.6),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 100,
              height: 28,
              decoration: BoxDecoration(
                color: cs.surfaceVariant.withOpacity(0.6),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < 4; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: cs.surfaceVariant.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(),
                        const SizedBox(height: 8),
                        bar(),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 64,
                    height: 28,
                    decoration: BoxDecoration(
                      color: cs.surfaceVariant.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// État vide quand aucun lead n’est disponible
class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.inbox_outlined, size: 36, color: cs.primary),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aucun lead pour le moment',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Tirez vers le bas pour actualiser.',
                    style: TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
