import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:private_sms_forwarder/application/app_controller.dart';
import 'package:private_sms_forwarder/data/native_bridge.dart';
import 'package:private_sms_forwarder/domain/models.dart';
import 'package:private_sms_forwarder/domain/validators.dart';
import 'package:private_sms_forwarder/main.dart';
import 'package:private_sms_forwarder/presentation/screens/privacy_center_screen.dart';

class FakeForwarderRepository implements ForwarderRepository {
  FakeForwarderRepository({BootstrapState? initialState})
      : _state = initialState ??
            const BootstrapState(
              settings: AppSettings(onboardingCompleted: false),
              profiles: [
                ForwardingProfile(id: 'personal', name: 'Personal'),
                ForwardingProfile(id: 'banking', name: 'Banking'),
              ],
              permissions: PermissionsSnapshot(receiveSms: true, sendSms: true, notifications: true),
            );

  final StreamController<String> _events = StreamController<String>.broadcast();
  BootstrapState _state;
  String? _pin;

  @override
  Stream<String> get events => _events.stream;

  @override
  Future<BootstrapState> getBootstrapState() async => _state;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _state = _clone(settings: settings);
  }

  @override
  Future<void> setEmergencyStop(bool active) async {
    _state = _clone(
      settings: _state.settings.copyWith(
        emergencyStop: active,
        masterEnabled: active ? false : _state.settings.masterEnabled,
      ),
    );
  }

  @override
  Future<Destination> saveDestination(Destination destination) async {
    final id = destination.id.isEmpty ? 'dst_${_state.destinations.length + 1}' : destination.id;
    final saved = destination.copyWith(id: id);
    final list = List<Destination>.from(_state.destinations);
    final idx = list.indexWhere((d) => d.id == id);
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    _state = _clone(destinations: list);
    return saved;
  }

  @override
  Future<void> deleteDestination(String id) async {
    _state = _clone(destinations: _state.destinations.where((d) => d.id != id).toList());
  }

  @override
  Future<ForwardingRule> saveRule(ForwardingRule rule) async {
    final id = rule.id.isEmpty ? 'rule_${_state.rules.length + 1}' : rule.id;
    final saved = rule.copyWith(id: id);
    final list = List<ForwardingRule>.from(_state.rules);
    final idx = list.indexWhere((r) => r.id == id);
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    _state = _clone(rules: list);
    return saved;
  }

  @override
  Future<void> deleteRule(String id) async {
    _state = _clone(rules: _state.rules.where((r) => r.id != id).toList());
  }

  @override
  Future<void> reorderRules(List<String> orderedIds) async {
    final byId = {for (final r in _state.rules) r.id: r};
    final out = <ForwardingRule>[];
    for (var i = 0; i < orderedIds.length; i++) {
      final r = byId[orderedIds[i]];
      if (r != null) out.add(r.copyWith(priority: (i + 1) * 10));
    }
    _state = _clone(rules: out);
  }

  @override
  Future<ForwardingProfile> saveProfile(ForwardingProfile profile) async => profile;

  @override
  Future<void> deleteProfile(String id) async {}

  @override
  Future<SimulationResult> simulateRule({required String sender, required String body}) async =>
      const SimulationResult(detectedCategories: ['otp', 'banking'], matches: [], suppressedReason: 'No target linked');

  @override
  Future<bool> retryQueueItem(String id) async => true;

  @override
  Future<void> retryAllQueue() async {}

  @override
  Future<void> deleteQueueItem(String id) async {
    _state = _clone(queue: _state.queue.where((q) => q.id != id).toList());
  }

  @override
  Future<Map<String, dynamic>> testSmsMessage({required String phoneNumber, required String countryCode, int? subId}) async =>
      {'ok': true, 'partsCount': 1};

  @override
  Future<bool> requestPermission(String permission) async => true;

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> openBatteryOptimizationSettings() async {}

  @override
  Future<bool> setPin(String pin) async {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) return false;
    _pin = pin;
    _state = _clone(hasPin: true, settings: _state.settings.copyWith(appLockEnabled: true));
    return true;
  }

  @override
  Future<bool> verifyPin(String pin) async => _pin != null && pin == _pin;

  @override
  Future<void> clearPin() async {
    _pin = null;
    _state = _clone(hasPin: false, settings: _state.settings.copyWith(appLockEnabled: false));
  }

  @override
  Future<bool> authenticateBiometric() async => false;

  @override
  Future<String> exportConfig() async => '{"schemaVersion":2}';

  @override
  Future<Map<String, dynamic>> importConfig(String json) async => {'destinationsCount': 1, 'rulesCount': 1};

  @override
  Future<int> runRetentionCleanup() async => 2;

  @override
  Future<void> clearActivityHistory() async {
    _state = _clone(activities: const []);
  }

  @override
  Future<void> wipeAllData() async {
    _pin = null;
    _state = const BootstrapState();
  }

  BootstrapState _clone({
    AppSettings? settings,
    bool? hasPin,
    List<Destination>? destinations,
    List<ForwardingRule>? rules,
    List<QueueItem>? queue,
    List<ActivityRecord>? activities,
  }) =>
      BootstrapState(
        settings: settings ?? _state.settings,
        hasPin: hasPin ?? _state.hasPin,
        profiles: _state.profiles,
        destinations: destinations ?? _state.destinations,
        rules: rules ?? _state.rules,
        queue: queue ?? _state.queue,
        activities: activities ?? _state.activities,
        stats: _state.stats,
        observedSims: _state.observedSims,
        permissions: _state.permissions,
        dynamicColors: _state.dynamicColors,
        isIgnoringBatteryOptimizations: _state.isIgnoringBatteryOptimizations,
        deviceManufacturer: _state.deviceManufacturer,
        databaseSizeBytes: _state.databaseSizeBytes,
        prefsSizeBytes: _state.prefsSizeBytes,
      );
}

void main() {
  group('AppValidators', () {
    test('normalizes valid E.164 phone numbers and prevents double country code', () {
      expect(AppValidators.normalizeE164('+91 98765-43210'), '+919876543210');
      expect(AppValidators.normalizeE164('9876543210', countryCode: '+91'), '+919876543210');
      expect(AppValidators.normalizeE164('919876543210', countryCode: '+91'), '+919876543210');
      expect(AppValidators.normalizeE164('+91919876543210', countryCode: '+91'), '+919876543210');
      expect(AppValidators.normalizeE164('+91919876543210'), '+919876543210');
      expect(AppValidators.normalizeE164('09876543210', countryCode: '+91'), '+919876543210');
      expect(AppValidators.normalizeE164('00447911123456'), '+447911123456');
      expect(AppValidators.normalizeE164('abc'), isNull);
      expect(AppValidators.extractLocalNumber('+919876543210', '+91'), '9876543210');
      expect(AppValidators.extractLocalNumber('+91919876543210', '+91'), '9876543210');
      expect(AppValidators.formatPhoneDisplay('+919876543210', countryCode: '+91'), '+91 98765 43210');
    });

    test('formats SMS preview and honest delivery status labels', () {
      final preview = AppValidators.formatMessagePreview(const AppSettings());
      expect(preview, contains('PRIVATE SMS FORWARDER'));
      expect(preview, contains('From: +91XXXXXXXXXX'));
      expect(AppValidators.statusExplanation(ForwardingStatus.submitted), contains('awaiting SENT report'));
      expect(AppValidators.statusExplanation(ForwardingStatus.delivered), contains('Confirmed delivered'));
    });
  });

  group('AppController', () {
    test('handles master toggle, emergency stop, targets CRUD, reorder, and PIN lock', () async {
      final ctrl = AppController(repository: FakeForwarderRepository());
      await ctrl.init();

      await ctrl.setMasterEnabled(true);
      expect(ctrl.settings.masterEnabled, isTrue);

      await ctrl.toggleEmergencyStop(true);
      expect(ctrl.settings.emergencyStop, isTrue);
      expect(ctrl.settings.masterEnabled, isFalse);

      await ctrl.saveDestination(const Destination(id: '', name: 'Backup SIM', countryCode: '+91', phoneNumber: '+919876543210'));
      expect(ctrl.state.destinations.length, 1);

      await ctrl.saveRule(const ForwardingRule(id: 'a', name: 'Rule A', priority: 10));
      await ctrl.saveRule(const ForwardingRule(id: 'b', name: 'Rule B', priority: 20));
      await ctrl.reorderRules(1, 0);
      expect(ctrl.state.rules.first.id, 'b');

      expect(await ctrl.setPin('1234'), isTrue);
      ctrl.lockApp();
      expect(ctrl.needsLockScreen, isTrue);
      expect(await ctrl.verifyPin('0000'), isFalse);
      expect(await ctrl.verifyPin('1234'), isTrue);
      expect(ctrl.needsLockScreen, isFalse);
    });
  });

  group('Widget tests', () {
    testWidgets('onboarding completes and transitions to Dashboard', (tester) async {
      final ctrl = AppController(repository: FakeForwarderRepository());
      await ctrl.init();
      await tester.pumpWidget(PrivateSmsForwarderApp(controller: ctrl));
      await tester.pumpAndSettle();

      expect(find.text('100% OFFLINE'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.text('Forwarding is paused'), findsOneWidget);
      expect(find.text('100% Offline'), findsOneWidget);
    });

    testWidgets('Privacy Center confirms INTERNET absent and 0 third-party packages', (tester) async {
      final ctrl = AppController(
        repository: FakeForwarderRepository(
          initialState: const BootstrapState(settings: AppSettings(onboardingCompleted: true), databaseSizeBytes: 8192),
        ),
      );
      await ctrl.init();
      await tester.pumpWidget(MaterialApp(home: PrivacyCenterScreen(controller: ctrl)));
      await tester.pumpAndSettle();

      expect(find.text('ABSENT'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Third-Party Dart Runtime Packages: 0'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Third-Party Dart Runtime Packages: 0'), findsOneWidget);
    });

    testWidgets('Activity & Queue screen switches tabs and shows Retry Now', (tester) async {
      final ctrl = AppController(
        repository: FakeForwarderRepository(
          initialState: BootstrapState(
            settings: const AppSettings(onboardingCompleted: true, masterEnabled: true),
            stats: const ForwardingStats(submitted: 1, pendingQueueCount: 1),
            activities: [
              ActivityRecord(
                id: 'a1',
                timestampMs: DateTime.now().millisecondsSinceEpoch,
                sender: 'VM-HDFCBK',
                destinationLabel: 'Backup SIM',
                destinationPhone: '+919876543210',
                ruleName: 'Banking',
                status: ForwardingStatus.submitted,
                failureCode: '',
                failureReason: '',
              ),
            ],
            queue: [
              QueueItem(
                id: 'q1',
                sender: 'VK-AMZN',
                receivedAtMs: DateTime.now().millisecondsSinceEpoch,
                destinationLabel: 'Backup SIM',
                destinationPhone: '+919876543210',
                ruleName: 'Delivery',
                status: ForwardingStatus.queued,
                retryCount: 1,
                maxRetries: 5,
                lastAttemptMs: DateTime.now().millisecondsSinceEpoch,
                nextRetryMs: DateTime.now().millisecondsSinceEpoch + 30000,
                failureCode: 'NO_SERVICE',
                failureReason: 'No cellular service',
                hasContent: true,
              ),
            ],
          ),
        ),
      );
      await ctrl.init();
      await tester.pumpWidget(PrivateSmsForwarderApp(controller: ctrl));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      expect(find.text('VM-HDFCBK'), findsOneWidget);

      await tester.tap(find.text('Queue (1)'));
      await tester.pumpAndSettle();
      expect(find.text('VK-AMZN'), findsOneWidget);
      expect(find.text('Retry Now'), findsOneWidget);
    });
  });
}
