import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:indexocial/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('IndexocialApp widget tests', () {
    testWidgets('shows disclaimer on first launch and transitions after acceptance', (tester) async {
      SharedPreferences.setMockInitialValues({
        'indexocial_disclaimer_accepted': false,
        'indexocial_low_data_mode': true,
        'indexocial_low_battery_mode': true,
      });

      await tester.pumpWidget(const IndexocialApp());
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(IndexocialApp), findsOneWidget);
      expect(
        find.text('Avis important et conditions d\'utilisation — Indexocial'),
        findsOneWidget,
      );

      final acceptButtonFinder = find.widgetWithText(ElevatedButton, 'Accepter et continuer');
      await tester.ensureVisible(acceptButtonFinder);
      await tester.pump();
      expect(tester.widget<ElevatedButton>(acceptButtonFinder).onPressed, isNull);

      final checkboxFinder = find.byType(Checkbox);
      await tester.ensureVisible(checkboxFinder);
      await tester.tap(checkboxFinder);
      await tester.pump();

      expect(tester.widget<ElevatedButton>(acceptButtonFinder).onPressed, isNotNull);

      await tester.tap(acceptButtonFinder);
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Avis important et conditions d\'utilisation — Indexocial'),
        findsNothing,
      );
      expect(find.text('INDEXOCIAL // QC'), findsOneWidget);
      expect(find.text('Répertoire d’aide sociale Québec'), findsOneWidget);
    });

    testWidgets('switches language between FR and EN on disclaimer screen', (tester) async {
      SharedPreferences.setMockInitialValues({
        'indexocial_disclaimer_accepted': false,
        'indexocial_low_data_mode': true,
        'indexocial_low_battery_mode': true,
      });

      await tester.pumpWidget(const IndexocialApp());
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text('Avis important et conditions d\'utilisation — Indexocial'),
        findsOneWidget,
      );

      await tester.tap(find.text('EN'));
      await tester.pump();

      expect(
        find.text('Important Notice & Terms of Use — Indexocial'),
        findsOneWidget,
      );
    });
  });

  group('Vault dialog widget tests', () {
    testWidgets('PreEncryptHoldDialog resets when released early and confirms after 5s hold', (tester) async {
      bool? dialogResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  dialogResult = await showDialog<bool>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => const PreEncryptHoldDialog(
                      isFr: false,
                      isFirstTimeSetup: true,
                      bg: Colors.black,
                      cardBg: Color(0xFF1A1D24),
                      cardBorder: Colors.white24,
                      cardBorderWidth: 1,
                      textPrimary: Colors.white,
                      textMuted: Colors.grey,
                      accentText: Color(0xFFFFE600),
                      onAccent: Colors.black,
                    ),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      final holdFinder = find.text('HOLD 5s TO CONTINUE');
      expect(holdFinder, findsOneWidget);

      // Press and release early (1 second) — must NOT confirm
      final gesture1 = await tester.startGesture(tester.getCenter(holdFinder));
      await tester.pump(const Duration(seconds: 1));
      await gesture1.up();
      await tester.pumpAndSettle();
      expect(dialogResult, isNull);
      expect(find.text('HOLD 5s TO CONTINUE'), findsOneWidget);

      // Press and hold for full 5 seconds — must confirm true
      final gesture2 = await tester.startGesture(tester.getCenter(holdFinder));
      await tester.pump(const Duration(milliseconds: 5100));
      await tester.pumpAndSettle();
      await gesture2.up();
      expect(dialogResult, isTrue);
    });

    testWidgets('FourDigitPinDialog handles creation mismatch, matching PIN, and forgot PIN', (tester) async {
      PinDialogResult? createResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  createResult = await showDialog<PinDialogResult>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => FourDigitPinDialog(
                      mode: PinDialogMode.create,
                      title: 'CREATE PIN',
                      subtitle: null,
                      isFr: false,
                      bg: Colors.black,
                      cardBg: const Color(0xFF1A1D24),
                      cardBorder: Colors.white24,
                      cardBorderWidth: 1,
                      textPrimary: Colors.white,
                      textMuted: Colors.grey,
                      accentText: const Color(0xFFFFE600),
                      onAccent: Colors.black,
                      initialLockUntilEpochMs: 0,
                      onVerifyPin: (_) async => null,
                      getLockUntilEpochMs: () => 0,
                      getFailedAttempts: () => 0,
                    ),
                  );
                },
                child: const Text('CREATE'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('CREATE'));
      await tester.pumpAndSettle();

      // Enter 1234 then mismatch 1235
      for (final d in ['1', '2', '3', '4', '1', '2', '3', '5']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      expect(find.text('PINs do not match. Please try again.'), findsOneWidget);
      expect(createResult, isNull);

      // Enter matching 2468 twice
      for (final d in ['2', '4', '6', '8', '2', '4', '6', '8']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(createResult?.pin, '2468');
      expect(createResult?.forgotPin, isFalse);

      // Verify mode: test forgot PIN button
      PinDialogResult? verifyResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  verifyResult = await showDialog<PinDialogResult>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => FourDigitPinDialog(
                      mode: PinDialogMode.verify,
                      title: 'VERIFY PIN',
                      subtitle: null,
                      isFr: false,
                      bg: Colors.black,
                      cardBg: const Color(0xFF1A1D24),
                      cardBorder: Colors.white24,
                      cardBorderWidth: 1,
                      textPrimary: Colors.white,
                      textMuted: Colors.grey,
                      accentText: const Color(0xFFFFE600),
                      onAccent: Colors.black,
                      initialLockUntilEpochMs: 0,
                      onVerifyPin: (p) async => p == '2468' ? Uint8List(32) : null,
                      getLockUntilEpochMs: () => 0,
                      getFailedAttempts: () => 1,
                    ),
                  );
                },
                child: const Text('VERIFY'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('VERIFY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forgot PIN? Reset encrypted vault'));
      await tester.pumpAndSettle();
      expect(verifyResult?.forgotPin, isTrue);
    });
  });
}
