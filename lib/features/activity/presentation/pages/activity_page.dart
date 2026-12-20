import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/activity_repository.dart';
import '../../domain/models/activity_event.dart';

class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key});

  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Mine'),
            Tab(text: 'Following'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _MyActivityList(),
          _FollowingActivityList(),
        ],
      ),
    );
  }
}

class _MyActivityList extends ConsumerWidget {
  const _MyActivityList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myActivityProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.refresh(myActivityProvider.future),
      child: async.when(
        data: (events) => _EventList(events: events),
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _FollowingActivityList extends ConsumerWidget {
  const _FollowingActivityList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activityFeedProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.refresh(activityFeedProvider.future),
      child: async.when(
        data: (events) => _EventList(events: events),
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _EventList extends StatelessWidget {
  const _EventList({required this.events});

  final List<ActivityEvent> events;

  IconData _icon(ActivityEventType t) => switch (t) {
        ActivityEventType.statusChanged => Icons.swap_horiz,
        ActivityEventType.progressUpdated => Icons.play_circle_outline,
        ActivityEventType.scoreSet => Icons.star_outline,
        ActivityEventType.unknown => Icons.circle_outlined,
      };

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No activity yet.\nStart tracking anime to see your history here.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: events.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final e = events[i];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor:
                Theme.of(context).colorScheme.secondaryContainer,
            child: Icon(
              _icon(e.eventType),
              color: Theme.of(context).colorScheme.onSecondaryContainer,
              size: 20,
            ),
          ),
          title: Text(e.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(e.eventType.label),
          trailing: Text(
            DateFormat.MMMd().format(e.createdAt.toLocal()),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        );
      },
    );
  }
}
