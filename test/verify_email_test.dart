import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kizuna/app.dart';
import 'package:kizuna/core/api/api_exception.dart';
import 'package:kizuna/core/theme/theme_provider.dart';
import 'package:kizuna/features/auth/data/auth_repository.dart';
import 'package:kizuna/features/auth/domain/models/user.dart';
import 'package:kizuna/features/auth/presentation/controllers/auth_controller.dart';
import 'package:kizuna/features/auth/presentation/pages/verify_email_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pending = User(id: '1', username: 'tester');
const verified = User(id: '1', username: 'tester', isVerified: true);

class FakeAuth extends AuthController {
  @override
  Future<User?> build() async => pending;
  @override
  Future<void> refreshFromUser(User updated) async {
    state = AsyncData(updated);
  }

  @override
  Future<void> logout() async {
    state = const AsyncData(null);
  }
}

class FakeRepository implements AuthRepository {
  bool offline = false;
  User current = pending;
  int sent = 0;
  @override
  Future<User> me() async {
    if (offline) {
      throw ApiException(statusCode: 0, code: 'network_error', message: '');
    }
    return current;
  }

  @override
  Future<void> resendVerification() async {
    sent++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Pending user lands on verification and can sign out', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authControllerProvider.overrideWith(FakeAuth.new),
        ],
        child: const KizunaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Check your inbox'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Resend cooldown, offline retry and automatic resume check', (
    tester,
  ) async {
    final repo = FakeRepository();
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(FakeAuth.new),
        authRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: VerifyEmailPage()),
      ),
    );
    await tester.tap(find.text('Resend email'));
    await tester.pumpAndSettle();
    expect(repo.sent, 1);
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    repo.offline = true;
    await tester.tap(find.text('Check verification'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not connect'), findsOneWidget);
    repo.offline = false;
    await tester.tap(find.text('Check verification'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Still waiting'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    repo.current = verified;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(
      container.read(authControllerProvider).requireValue?.isVerified,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
