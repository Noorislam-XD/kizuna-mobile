import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../data/auth_repository.dart';
import '../controllers/auth_controller.dart';

class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  late final AppLifecycleListener _listener;
  String? _message;
  bool _busy = false;
  Timer? _cooldown;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: () => _check());
  }

  @override
  void dispose() {
    _listener.dispose();
    _cooldown?.cancel();
    super.dispose();
  }

  Future<void> _check({bool resend = false}) async {
    if (_busy || (resend && _cooldown != null)) return;
    final id = ref.read(authControllerProvider).asData?.value?.id;
    if (id == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final repository = ref.read(authRepositoryProvider);
      final user = await repository.me();
      if (!mounted ||
          user.id != id ||
          ref.read(authControllerProvider).asData?.value?.id != id) {
        return;
      }
      if (user.isVerified) {
        await ref.read(authControllerProvider.notifier).refreshFromUser(user);
        return;
      }
      if (resend) {
        await repository.resendVerification();
        if (!mounted) return;
        _cooldown = Timer(const Duration(minutes: 1), () {
          if (mounted) setState(() => _cooldown = null);
        });
        _message = 'Email sent. Check your inbox and spam folder.';
      } else {
        _message =
            'Still waiting for confirmation. Open the link in your email, then check again.';
      }
    } on ApiException catch (error) {
      _message = error.statusCode == 429
          ? 'Please wait a minute before trying again.'
          : error.userMessage;
    } catch (_) {
      _message = 'Could not check your account. Please try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.mark_email_unread_outlined,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Check your inbox',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Open the link in your Kizuna verification email. Return here to continue.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_message != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(_message!, textAlign: TextAlign.center),
                      ),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : () => _check(),
                    child: Text(_busy ? 'Checking…' : 'Check verification'),
                  ),
                  OutlinedButton(
                    onPressed: _busy || _cooldown != null
                        ? null
                        : () => _check(resend: true),
                    child: const Text('Resend email'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => ref
                              .read(authControllerProvider.notifier)
                              .logout(),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
