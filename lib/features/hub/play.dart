import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/theme_provider.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import 'home.dart';

typedef Stats = Map<String, dynamic>;
final playOverrideProvider = StateProvider.autoDispose<Stats?>((ref) {
  ref.watch(authControllerProvider.select((a) => a.asData?.value?.id));
  return null;
});
final playProvider = FutureProvider.autoDispose<Stats>((ref) async {
  final user = ref.watch(
    authControllerProvider.select((a) => a.asData?.value?.id),
  );
  if (user == null) throw StateError('Sign in to play');
  return (await ref.read(apiClientProvider).post<Stats>('/api/v1/play/session'))
      .data!;
});

Color rewardColor(String id, BuildContext c) {
  final dark = Theme.of(c).brightness == Brightness.dark;
  return switch (id) {
    'amber' => const Color(0xfff0a428),
    'aqua' => const Color(0xff19c8b4),
    'rose' => dark ? const Color(0xffffa6bd) : const Color(0xffae1747),
    _ => dark ? const Color(0xffb5baff) : const Color(0xff4431af),
  };
}

class ProfileRewards extends ConsumerWidget {
  const ProfileRewards({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data =
        ref.watch(playOverrideProvider) ?? ref.watch(playProvider).valueOrNull;
    final theme = Theme.of(context);
    final chosen = ref.watch(accentProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        children: [
          if (data != null)
            Card(
              color: theme.colorScheme.secondaryContainer,
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.bolt_rounded),
                title: Text('Level ${data["level"]}   ·   ${data["xp"]} XP'),
                subtitle: Text(
                  '${data["coins"]} Kizu Coins   ·   ${data["badges"].length} play badges',
                ),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: () => context.go('/play'),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('App color   '),
              for (final entry in const [
                (0xff7354eb, 'Iris'),
                (0xff047d79, 'Lagoon'),
                (0xffcd3d65, 'Sakura'),
                (0xffbf6117, 'Sunset'),
              ])
                IconButton(
                  tooltip: entry.$2,
                  onPressed: () {
                    ref.read(accentProvider.notifier).state = entry.$1;
                    ref
                        .read(sharedPreferencesProvider)
                        .setInt('accent', entry.$1);
                  },
                  icon: CircleAvatar(
                    radius: 15,
                    backgroundColor: Color(entry.$1),
                    child: chosen == entry.$1
                        ? const Icon(Icons.check, color: Colors.white, size: 19)
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PlayPage extends ConsumerStatefulWidget {
  const PlayPage({super.key});
  @override
  ConsumerState<PlayPage> createState() => _PlayState();
}

class _PlayState extends ConsumerState<PlayPage> {
  bool busy = false;
  Stats? feedback;
  bool started = false;
  int tab = 0;

  Future<void> act(String action, Stats body) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = await ref
          .read(apiClientProvider)
          .post<Stats>('/api/v1/play/$action', data: body);
      if (!mounted) return;
      // Other routes can share the provider while the navigation transition runs.
      ref.read(playOverrideProvider.notifier).state = result.data!;
      setState(() {
        feedback = result.data!['feedback'];
        if (action == 'session') {
          started = false;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
        setState(() {
          feedback = null;
        });
        ref.invalidate(playOverrideProvider);
        ref.invalidate(playProvider);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(playProvider);
    final s = ref.watch(playOverrideProvider) ?? stats.valueOrNull;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Play',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 26),
        ),
        actions: [
          if (s != null)
            Tooltip(
              message: 'Kizu Coins',
              child: Row(
                children: [
                  const Icon(Icons.toll_rounded, color: Color(0xffdf971a)),
                  const SizedBox(width: 6),
                  Text(
                    '${s["coins"]}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: busy ? null : () => act('session', {}),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: s == null
          ? (stats.hasError
                ? Center(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(120, 48),
                      ),
                      onPressed: () => ref.invalidate(playProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reload Play'),
                    ),
                  )
                : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: () => act('session', {}),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  Row(
                    children: [
                      Text(
                        'Level ${s["level"]}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: cs.primary,
                      ),
                      Text('${s["streak"]}-day streak'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 480),
                    tween: Tween(begin: 0, end: (s['xp'] as int) % 100 / 100),
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      borderRadius: BorderRadius.circular(6),
                      minHeight: 7,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${s["xp"]} XP  ·  ${100 - s["xp"] % 100} XP to level ${s["level"] + 1}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Daily')),
                      ButtonSegment(value: 1, label: Text('Ranks')),
                      ButtonSegment(value: 2, label: Text('Style')),
                    ],
                    selected: {tab},
                    onSelectionChanged: (v) => setState(() => tab = v.single),
                  ),
                  const SizedBox(height: 15),
                  if (tab == 0) ...daily(s),
                  if (tab == 1) ...ranks(s),
                  if (tab == 2) ...shop(s),
                ],
              ),
            ),
    );
  }

  Widget heading(String value) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      value,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
  Widget mission(
    String title,
    String rewards,
    bool done, {
    VoidCallback? tap,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      done ? Icons.check_circle_rounded : Icons.circle_outlined,
      color: Theme.of(context).colorScheme.primary,
    ),
    title: Text(title),
    subtitle: Text(rewards),
    trailing: done ? const Text('Earned') : const Icon(Icons.chevron_right),
    onTap: done ? null : tap,
  );
  List<Widget> daily(Stats s) {
    final Stats? q = s['question'];
    final complete = q == null;
    final fb = feedback;
    final cs = Theme.of(context).colorScheme;
    return [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: fb != null
            ? Card(
                key: const ValueKey('answer'),
                color: cs.secondaryContainer,
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        fb['right']
                            ? Icons.check_circle
                            : Icons.lightbulb_outline,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        fb['right']
                            ? 'Correct!  +10 XP  ·  +2 coins'
                            : 'The answer was',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        fb['answer'],
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () => setState(() => feedback = null),
                        child: Text(complete ? 'See results' : 'Next question'),
                      ),
                    ],
                  ),
                ),
              )
            : !started || complete
            ? Panorama(
                key: const ValueKey('festival'),
                asset: 'festival',
                height: 190,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'DAILY TRIVIA',
                      style: TextStyle(
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold,
                        color: Color(0xffffdc88),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      complete
                          ? '${s["correct"]} / 5 correct'
                          : 'Five questions',
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (!complete)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          backgroundColor: const Color(0xffffdc88),
                          foregroundColor: const Color(0xff362507),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          s['answered'] == 0 ? 'Start quiz' : 'Resume quiz',
                        ),
                        onPressed: () => setState(() => started = true),
                      )
                    else
                      const Text('New round at 00:00 UTC'),
                  ],
                ),
              )
            : Card(
                key: ValueKey(q['index']),
                color: cs.surfaceContainer,
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'QUESTION  ${q["index"] + 1} / 5      ·      ${s["correct"]} RIGHT',
                        style: TextStyle(
                          color: cs.primary,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        q['prompt'],
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      for (int i = 0; i < 4; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.symmetric(
                                vertical: 13,
                                horizontal: 14,
                              ),
                            ),
                            onPressed: busy
                                ? null
                                : () => act('answer', {
                                    'index': q['index'],
                                    'choice': i,
                                    'day': s['day'],
                                  }),
                            child: Text('${"ABCD"[i]}    ${q["options"][i]}'),
                          ),
                        ),
                      if (busy) const LinearProgressIndicator(),
                    ],
                  ),
                ),
              ),
      ),
      heading('Daily missions'),
      mission('Open Kizuna', '10 XP  ·  10 coins', true),
      mission(
        'Log an episode or chapter',
        '20 XP  ·  5 coins',
        s['tracked'],
        tap: () => context.go('/tracking'),
      ),
      mission(
        'Finish the quiz',
        '20 XP  ·  10 coins',
        complete,
        tap: () => setState(() => started = true),
      ),
      const Text(
        'Daily rewards reset at 00:00 UTC. Each correct answer also earns 10 XP and 2 coins.',
      ),
      heading('Play badges'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final b in s['badges'])
            Chip(
              avatar: Icon(Icons.workspace_premium, color: cs.primary),
              label: Text(b),
            ),
        ],
      ),
      TextButton(
        onPressed: () => context.push('/profile/achievements'),
        child: const Text('View tracking achievements'),
      ),
    ];
  }

  List<Widget> ranks(Stats s) {
    final List leaders = s['leaders'];
    return [
      heading('Weekly leaderboard'),
      Text(
        'Your score  ·  ${s["weekly"]} correct answers',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 6),
      const Text(
        'Up to 5 points each day. Equal scores share a rank. The week starts on Monday at 00:00 UTC.',
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Join the leaderboard'),
        subtitle: const Text(
          'Show your username and weekly score to verified players.',
        ),
        value: s['ranked'],
        onChanged: busy ? null : (value) => act('ranking', {'enabled': value}),
      ),
      if (leaders.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No scores yet. Answer a question correctly and join to appear here.',
            textAlign: TextAlign.center,
          ),
        ),
      for (final row in leaders)
        ListTile(
          leading: CircleAvatar(
            child: Text(
              '${1 + leaders.indexWhere((v) => v["points"] == row["points"])}',
            ),
          ),
          title: Text(row['username']),
          trailing: Text('${row["points"]} pts'),
        ),
    ];
  }

  Future<void> style(Stats item, bool owned, bool active) async {
    if (!owned && item['cost'] > 0) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Unlock ${item["name"]}?'),
          content: Text(
            'Spend ${item["cost"]} earned Kizu Coins and equip this item on your profile?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Unlock'),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
    }
    await act('style', {
      'item': item['id'],
      'action': active
          ? 'remove'
          : owned
          ? 'equip'
          : 'buy',
    });
  }

  List<Widget> shop(Stats s) => [
    heading('Your style'),
    Text(
      '${s["owned"].length} of ${s["shop"].length} unlocked. Personalize your profile with earned coins.',
    ),
    for (final slot in const {
      'frame': 'Avatar frames',
      'name': 'Name colors',
      'background': 'Backgrounds',
    }.entries) ...[
      heading(slot.value),
      for (final Stats item in (s['shop'] as List).where(
        (i) => i['slot'] == slot.key,
      ))
        styleRow(s, item),
    ],
  ];

  Widget styleRow(Stats s, Stats item) {
    final id = item['id'] as String;
    final owned = (s['owned'] as List).contains(id);
    final active = s['equipped'][item['slot']] == id;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: item['slot'] == 'background'
          ? ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/art/$id.png',
                width: 46,
                height: 46,
                cacheWidth: 180,
                fit: BoxFit.cover,
              ),
            )
          : Icon(
              item['slot'] == 'frame'
                  ? Icons.circle_outlined
                  : Icons.text_fields_rounded,
              size: 40,
              color: rewardColor(id, context),
            ),
      title: Text(item['name']),
      subtitle: Text(
        owned
            ? 'Owned'
            : item['cost'] == 0
            ? 'Free'
            : '${item["cost"]} Kizu Coins',
      ),
      trailing: OutlinedButton(
        onPressed: busy || (!owned && s['coins'] < item['cost'])
            ? null
            : () => style(item, owned, active),
        child: Text(
          active
              ? 'Remove'
              : owned
              ? 'Equip'
              : 'Unlock',
        ),
      ),
    );
  }
}
