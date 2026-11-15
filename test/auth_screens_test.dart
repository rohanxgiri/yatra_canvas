import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_canvas/screens/auth/account_entry_screen.dart';
import 'package:yatra_canvas/screens/auth/sign_in_screen.dart';
import 'package:yatra_canvas/screens/auth/sign_up_screen.dart';
import 'package:yatra_canvas/screens/account/edit_profile_screen.dart';
import 'package:yatra_canvas/screens/onboarding/login_screen.dart';
import 'package:yatra_canvas/theme/app_theme.dart';

import 'support/auth_fakes.dart';

void main() {
  testWidgets('guest account entry opens signup rather than guest Home', (
    tester,
  ) async {
    final auth = testAuth()..enterGuest();
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MaterialApp(home: AccountEntryScreen(auth: auth, signup: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.byKey(const ValueKey('Full name')), findsOneWidget);
  });

  testWidgets('profile form validates and saves account name', (tester) async {
    final auth = testAuth();
    addTearDown(auth.dispose);
    await auth.login('email', 'password');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EditProfileScreen(auth: auth),
              ),
            ),
            child: const Text('Open profile'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.scrollUntilVisible(
      find.text('Save profile'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Asha Rao');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(auth.session!.user.name, 'Asha Rao');
    expect(find.text('Open profile'), findsOneWidget);
    await auth.logout();
  });
  testWidgets(
    'account surfaces remain usable on a narrow phone with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = testAuth();
      addTearDown(auth.dispose);

      for (final screen in <Widget>[
        AccountEntryScreen(auth: auth),
        SignInScreen(auth: auth),
        SignUpScreen(auth: auth),
        EditProfileScreen(auth: auth),
        LoginScreen(auth: auth),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.light,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.6),
                padding: EdgeInsets.only(top: 28, bottom: 24),
              ),
              child: screen,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: screen.runtimeType.toString(),
        );

        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty) {
          await tester.drag(scrollable.first, const Offset(0, -900));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${screen.runtimeType} after scrolling',
          );
        }
      }
    },
  );

  testWidgets('optional account entry offers unrestricted guest planning', (
    tester,
  ) async {
    final auth = testAuth();
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(auth: auth),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Continue as a guest'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Continue as a guest'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
  });
}
