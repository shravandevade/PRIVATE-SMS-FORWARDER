import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:private_sms_forwarder/application/app_controller.dart';
import 'package:private_sms_forwarder/main.dart';
import 'app_test.dart';

void main() {
  testWidgets('full offline SMS journey: onboarding -> targets -> rules -> simulator -> settings -> privacy', (tester) async {
    final ctrl = AppController(repository: FakeForwarderRepository());
    await ctrl.init();

    await tester.pumpWidget(PrivateSmsForwarderApp(controller: ctrl));
    await tester.pumpAndSettle();

    // 1. Complete 2-step offline onboarding
    expect(find.text('100% OFFLINE'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('MINIMAL PERMISSIONS'), findsOneWidget);
    await tester.tap(find.text('Open Dashboard'));
    await tester.pumpAndSettle();
    expect(ctrl.settings.onboardingCompleted, isTrue);

    // 2. Toggle master switch ON on Dashboard
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(ctrl.settings.masterEnabled, isTrue);
    expect(find.text('Listening for incoming SMS'), findsOneWidget);

    // 3. Add target mobile number WITH duplicate country code — verify it deduplicates AND auto-links rule!
    await tester.tap(find.text('Targets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Target').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Label (e.g. Backup Phone)'), 'Second SIM');
    await tester.enterText(find.widgetWithText(TextField, 'Mobile number (local)'), '919876543210');
    await tester.pumpAndSettle();
    expect(find.text('Will forward to: +91 98765 43210'), findsOneWidget);
    await tester.ensureVisible(find.text('Save Target'));
    await tester.tap(find.text('Save Target'));
    await tester.pumpAndSettle();
    expect(find.text('Second SIM'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(ctrl.state.destinations.single.phoneNumber, '+919876543210');
    // Auto-linked "Forward All SMS" rule should be created & enabled automatically!
    expect(ctrl.state.rules.any((r) => r.id == 'rule_forward_all' && r.enabled && r.destinationIds.contains(ctrl.state.destinations.single.id)), isTrue);
    // Editing must show ONLY local digits ("9876543210"), NOT "+919876543210"
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final editMobileField = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Mobile number (local)'),
    );
    expect(editMobileField.controller?.text, '9876543210');
    expect(find.text('+919876543210'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // 4. Auto-created rule is already visible; also add a custom rule and simulate match
    await tester.tap(find.text('Rules'));
    await tester.pumpAndSettle();
    expect(find.text('Forward All SMS'), findsOneWidget);
    await tester.tap(find.text('New Rule'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Rule name'), 'OTP Rule');
    await tester.ensureVisible(find.text('Save Rule'));
    await tester.tap(find.text('Save Rule'));
    await tester.pumpAndSettle();
    expect(find.text('OTP Rule'), findsOneWidget);

    await tester.tap(find.byTooltip('Rule Simulator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test Matching'));
    await tester.pumpAndSettle();
    expect(find.text('Detected: OTP'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // 5. Verify Retry Backoff, Profiles & Dark mode in Settings
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    final settingsScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).last;
    await tester.scrollUntilVisible(find.text('Initial Retry Backoff'), 200, scrollable: settingsScrollable);
    expect(find.text('Initial Retry Backoff'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('FORWARDING PROFILES'), 200, scrollable: settingsScrollable);
    expect(find.text('FORWARDING PROFILES'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Dark'), 200, scrollable: settingsScrollable);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(ctrl.settings.themeMode, 'dark');

    // 6. Open Privacy Center and verify offline guarantee
    await tester.scrollUntilVisible(find.text('Privacy Center'), -400, scrollable: settingsScrollable);
    await tester.tap(find.text('Privacy Center'));
    await tester.pumpAndSettle();
    expect(find.text('100% OFFLINE • ZERO TRACKING'), findsOneWidget);
  });
}
