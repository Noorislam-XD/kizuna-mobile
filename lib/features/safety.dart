import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api/api_client.dart';
import '../core/config/env.dart';
import 'feed/data/feed_repository.dart';
import 'feed/presentation/pages/feed_page.dart';
import 'policies.dart';

const _path = '/api/v1/safety';
typedef _Data = Map<String, dynamic>;

class PolicyLinks extends StatelessWidget {
  const PolicyLinks({super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final policy in {
        'Community rules': rules,
        'Privacy': privacy,
      }.entries)
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(policy.key),
              scrollable: true,
              content: SelectableText(
                '${policy.value}\n\nContact and appeals\n${Env.apiBaseUrl}/privacy#contact',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
          child: Text(policy.key),
        ),
    ],
  );
}

void _message(BuildContext c, String text) {
  if (c.mounted) {
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));
  }
}

Future<String?> promptSafety(
  BuildContext c,
  String title,
  String hint,
  String action, {
  bool secret = false,
}) async {
  var input = '';
  return showDialog<String>(
    context: c,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(hint),
          TextField(
            autofocus: true,
            obscureText: secret,
            enableSuggestions: !secret,
            autocorrect: false,
            maxLength: secret ? 128 : 500,
            onChanged: (v) => input = v,
            decoration: InputDecoration(labelText: secret ? 'Password' : title),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (input.trim().isNotEmpty) {
              Navigator.pop(d, secret ? input : input.trim());
            }
          },
          child: Text(action),
        ),
      ],
    ),
  );
}

Future<bool> _confirm(
  BuildContext c,
  String message,
  String action, {
  bool policy = false,
}) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(action),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(message), if (policy) const PolicyLinks()],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> ensureTerms(BuildContext context, WidgetRef ref) async {
  try {
    final api = ref.read(apiClientProvider);
    final status = await api.get<_Data>('$_path/me');
    if (status.data?['terms'] == true) return true;
    if (!context.mounted ||
        !await _confirm(
          context,
          'Please review the community rules before posting.',
          'I agree',
          policy: true,
        )) {
      return false;
    }
    await api.post<void>('$_path/terms?version=2026-12-19');
    return true;
  } catch (e) {
    if (context.mounted) {
      _message(context, 'Could not check the rules. Please retry.');
    }
    return false;
  }
}

class UserSafetyMenu extends ConsumerWidget {
  const UserSafetyMenu(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
    tooltip: 'User safety',
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'report', child: Text('Report user')),
      PopupMenuItem(value: 'block', child: Text('Block user')),
    ],
    onSelected: (choice) async {
      final api = ref.read(apiClientProvider);
      try {
        if (choice == 'report') {
          final reason = await promptSafety(
            context,
            'Report user',
            'Tell moderators what happened.',
            'Report',
          );
          if (reason == null) return;
          await api.post<void>('$_path/report/$id', data: {'reason': reason});
          if (context.mounted) _message(context, 'Report sent to moderators.');
        } else {
          if (!await _confirm(
            context,
            'You will stop following each other and hide each other’s posts. Unblock later in Safety.',
            'Block user',
          )) {
            return;
          }
          await api.post<void>('$_path/block/$id');
          if (!context.mounted) return;
          refreshCommunity(ref);
          context.go('/community');
        }
      } catch (e) {
        if (context.mounted) _message(context, e.toString());
      }
    },
  );
}

void refreshCommunity(WidgetRef ref) {
  ref.invalidate(homeFeedProvider);
  refreshSocialTabs(ref);
}

class SafetyPage extends ConsumerStatefulWidget {
  const SafetyPage({super.key});
  @override
  ConsumerState<SafetyPage> createState() => _SafetyState();
}

class _SafetyState extends ConsumerState<SafetyPage> {
  late Future<_Data> _state;
  bool busy = false;
  ApiClient get api => ref.read(apiClientProvider);
  @override
  void initState() {
    super.initState();
    _state = _load();
  }

  Future<_Data> _load() async {
    final client = api;
    final data = (await client.get<_Data>('$_path/me')).data!;
    if (data['moderator'] == true) {
      for (final key in ['reports', 'support']) {
        data[key] = (await client.get<List<dynamic>>('$_path/$key')).data;
      }
    }
    return data;
  }

  void _refresh() => setState(() => _state = _load());
  Future<void> _act(
    String action, {
    String? prompt,
    bool remove = false,
    _Data? body,
  }) async {
    if (busy) return;
    if (prompt != null && !await _confirm(context, prompt, 'Confirm')) return;
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      if (remove) {
        await api.delete<void>('$_path/$action');
      } else {
        await api.post<void>('$_path/$action', data: body);
      }
      if (!mounted) return;
      refreshCommunity(ref);
      _message(
        context,
        action == 'invite'
            ? 'Email allowed for 7 days. No email sent.'
            : 'Saved',
      );
      _refresh();
    } catch (e) {
      if (mounted) _message(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Safety'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: busy ? null : _refresh,
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const PolicyLinks(),
          const ListTile(
            title: Text('Contact and appeals'),
            subtitle: SelectableText(
              'Open this address in your browser to contact moderators.\n${Env.apiBaseUrl}/privacy#contact',
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          FutureBuilder<_Data>(
            future: _state,
            builder: (c, s) {
              if (s.hasError) {
                return TextButton(
                  onPressed: _refresh,
                  child: const Text('Could not load safety settings. Retry'),
                );
              }
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = s.data!;
              final blocked = data['blocked'] as List;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(),
                  Text(
                    'Blocked accounts',
                    style: Theme.of(c).textTheme.titleMedium,
                  ),
                  if (blocked.isEmpty)
                    const ListTile(title: Text('No blocked accounts')),
                  for (final u in blocked)
                    ListTile(
                      title: Text('@${u["username"]}'),
                      trailing: TextButton(
                        onPressed: () => _act(
                          'block/${u["id"]}',
                          remove: true,
                          prompt: 'Unblock this account?',
                        ),
                        child: const Text('Unblock'),
                      ),
                    ),
                  if (data['moderator'] == true) ...[
                    const Divider(),
                    Text(
                      'Moderation',
                      style: Theme.of(c).textTheme.titleMedium,
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        final email = await promptSafety(
                          context,
                          'Tester email',
                          'Allow this address for 7 days. Let the tester know separately.',
                          'Allow signup',
                        );
                        if (email != null && mounted) {
                          await _act('invite', body: {'email': email});
                        }
                      },
                      child: const Text('Allow a tester'),
                    ),
                    for (final ticket in data['support'])
                      ListTile(
                        title: SelectableText(ticket['message']),
                        trailing: IconButton(
                          icon: const Icon(Icons.done),
                          onPressed: () => _act(
                            'support/${ticket["id"]}',
                            remove: true,
                            prompt: 'Permanently remove this resolved message?',
                          ),
                        ),
                      ),
                    for (final report in data['reports'])
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@${report["username"]} • ${report["reason"]}',
                              ),
                              if (report['body'] != null) Text(report['body']),
                              Wrap(
                                children: [
                                  for (final a in {
                                    'dismiss': 'Dismiss',
                                    if (report['post_id'] != null)
                                      'hide': 'Delete post',
                                    'suspend': 'Suspend user',
                                  }.entries)
                                    TextButton(
                                      onPressed: () => _act(
                                        'reports/${report["id"]}/${a.key}',
                                        prompt:
                                            '${a.value} and close this report? This action cannot be undone here.',
                                      ),
                                      child: Text(a.value),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
