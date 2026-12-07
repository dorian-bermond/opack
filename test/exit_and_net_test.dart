import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opack/core/credits.dart';
import 'package:opack/core/net/timeout_client.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/widgets/exit_button.dart';

void main() {
  testWidgets('the system back asks before leaving a game, as the red exit does', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ExitGuard(
                message: 'The draft will be lost.',
                child: Scaffold(
                  appBar: AppBar(actions: const [ExitButton(message: 'The draft will be lost.')]),
                  body: const Text('game'),
                ),
              ),
            )),
            child: const Text('play'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('play'));
    await tester.pumpAndSettle();
    expect(find.text('game'), findsOneWidget);

    // Back: the question, and staying on a "cancel".
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exitConfirm')), findsOneWidget);
    expect(find.text('The draft will be lost.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('game'), findsOneWidget, reason: 'still in the game');

    // Back again, confirmed: out.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exitConfirmed')));
    await tester.pumpAndSettle();
    expect(find.text('game'), findsNothing);
    expect(find.text('play'), findsOneWidget);

    // The red exit asks once, not a second time through the guard.
    await tester.tap(find.text('play'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exitGame')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exitConfirmed')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exitConfirm')), findsNothing);
    expect(find.text('game'), findsNothing);
  });

  test('a request the server never answers is given up on', () async {
    final never = Completer<http.Response>();
    final client = TimeoutClient(
      inner: MockClient((_) => never.future),
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(client.get(Uri.parse('https://example.test/x')), throwsA(isA<TimeoutException>()));

    final quick = TimeoutClient(inner: MockClient((_) async => http.Response('ok', 200)));
    expect((await quick.get(Uri.parse('https://example.test/x'))).body, 'ok');
  });

  test('the credits join the licences, once', () async {
    registerCredits();
    registerCredits();
    final packages = [
      await for (final entry in LicenseRegistry.licenses) ...entry.packages,
    ];
    for (final (title, _) in credits) {
      expect(packages.where((p) => p == title), hasLength(1), reason: title);
    }
  });
}
