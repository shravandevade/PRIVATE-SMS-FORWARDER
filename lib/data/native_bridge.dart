import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import '../domain/models.dart';

abstract class ForwarderRepository {
  Stream<String> get events;
  Future<BootstrapState> getBootstrapState();
  Future<void> saveSettings(AppSettings settings);
  Future<void> setEmergencyStop(bool active);
  Future<Destination> saveDestination(Destination destination);
  Future<void> deleteDestination(String id);
  Future<ForwardingRule> saveRule(ForwardingRule rule);
  Future<void> deleteRule(String id);
  Future<void> reorderRules(List<String> orderedIds);
  Future<ForwardingProfile> saveProfile(ForwardingProfile profile);
  Future<void> deleteProfile(String id);
  Future<SimulationResult> simulateRule({required String sender, required String body});
  Future<bool> retryQueueItem(String id);
  Future<void> retryAllQueue();
  Future<void> deleteQueueItem(String id);
  Future<Map<String, dynamic>> testSmsMessage({required String phoneNumber, required String countryCode, int? subId});
  Future<bool> requestPermission(String permission);
  Future<void> openAppSettings();
  Future<void> openBatteryOptimizationSettings();
  Future<bool> setPin(String pin);
  Future<bool> verifyPin(String pin);
  Future<void> clearPin();
  Future<bool> authenticateBiometric();
  Future<String> exportConfig();
  Future<Map<String, dynamic>> importConfig(String json);
  Future<int> runRetentionCleanup();
  Future<void> clearActivityHistory();
  Future<void> wipeAllData();
}

class MethodChannelForwarderRepository implements ForwarderRepository {
  static const MethodChannel _channel = MethodChannel('com.privatesmsforwarder.app/bridge');
  static const EventChannel _events = EventChannel('com.privatesmsforwarder.app/events');

  @override
  Stream<String> get events => _events.receiveBroadcastStream().map((e) => e?.toString() ?? '');

  @override
  Future<BootstrapState> getBootstrapState() async {
    final raw = await _channel.invokeMethod<String>('getBootstrapState');
    return BootstrapState.fromJson(jsonDecode(raw ?? '{}') as Map<String, dynamic>);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _channel.invokeMethod<String>('saveSettings', {'json': jsonEncode(settings.toJson())});
  }

  @override
  Future<void> setEmergencyStop(bool active) async {
    await _channel.invokeMethod<bool>('setEmergencyStop', {'active': active});
  }

  @override
  Future<Destination> saveDestination(Destination destination) async {
    final raw = await _channel.invokeMethod<String>('saveDestination', {'json': jsonEncode(destination.toJson())});
    return Destination.fromJson(jsonDecode(raw ?? '{}') as Map<String, dynamic>);
  }

  @override
  Future<void> deleteDestination(String id) async {
    await _channel.invokeMethod<bool>('deleteDestination', {'id': id});
  }

  @override
  Future<ForwardingRule> saveRule(ForwardingRule rule) async {
    final raw = await _channel.invokeMethod<String>('saveRule', {'json': jsonEncode(rule.toJson())});
    return ForwardingRule.fromJson(jsonDecode(raw ?? '{}') as Map<String, dynamic>);
  }

  @override
  Future<void> deleteRule(String id) async {
    await _channel.invokeMethod<bool>('deleteRule', {'id': id});
  }

  @override
  Future<void> reorderRules(List<String> orderedIds) async {
    await _channel.invokeMethod<bool>('reorderRules', {'ids': orderedIds});
  }

  @override
  Future<ForwardingProfile> saveProfile(ForwardingProfile profile) async {
    final raw = await _channel.invokeMethod<String>('saveProfile', {'json': jsonEncode(profile.toJson())});
    return ForwardingProfile.fromJson(jsonDecode(raw ?? '{}') as Map<String, dynamic>);
  }

  @override
  Future<void> deleteProfile(String id) async {
    await _channel.invokeMethod<bool>('deleteProfile', {'id': id});
  }

  @override
  Future<SimulationResult> simulateRule({required String sender, required String body}) async {
    final raw = await _channel.invokeMethod<String>('simulateRule', {
      'sender': sender,
      'body': body,
      'timestampMs': DateTime.now().millisecondsSinceEpoch,
    });
    return SimulationResult.fromJson(jsonDecode(raw ?? '{}') as Map<String, dynamic>);
  }

  @override
  Future<bool> retryQueueItem(String id) async =>
      await _channel.invokeMethod<bool>('retryQueueItem', {'id': id}) ?? false;

  @override
  Future<void> retryAllQueue() async {
    await _channel.invokeMethod<bool>('retryAllQueue');
  }

  @override
  Future<void> deleteQueueItem(String id) async {
    await _channel.invokeMethod<bool>('deleteQueueItem', {'id': id});
  }

  @override
  Future<Map<String, dynamic>> testSmsMessage({
    required String phoneNumber,
    required String countryCode,
    int? subId,
  }) async {
    final raw = await _channel.invokeMethod<String>('testSmsMessage', {
      'phoneNumber': phoneNumber,
      'countryCode': countryCode,
      'subId': ?subId,
    });
    return jsonDecode(raw ?? '{}') as Map<String, dynamic>;
  }

  @override
  Future<bool> requestPermission(String permission) async =>
      await _channel.invokeMethod<bool>('requestPermission', {'permission': permission}) ?? false;

  @override
  Future<void> openAppSettings() async {
    await _channel.invokeMethod<bool>('openAppSettings');
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    await _channel.invokeMethod<bool>('openBatteryOptimizationSettings');
  }

  @override
  Future<bool> setPin(String pin) async =>
      await _channel.invokeMethod<bool>('setPin', {'pin': pin}) ?? false;

  @override
  Future<bool> verifyPin(String pin) async =>
      await _channel.invokeMethod<bool>('verifyPin', {'pin': pin}) ?? false;

  @override
  Future<void> clearPin() async {
    await _channel.invokeMethod<bool>('clearPin');
  }

  @override
  Future<bool> authenticateBiometric() async =>
      await _channel.invokeMethod<bool>('authenticateBiometric') ?? false;

  @override
  Future<String> exportConfig() async =>
      await _channel.invokeMethod<String>('exportConfig') ?? '{}';

  @override
  Future<Map<String, dynamic>> importConfig(String json) async {
    final raw = await _channel.invokeMethod<String>('importConfig', {'json': json});
    return jsonDecode(raw ?? '{}') as Map<String, dynamic>;
  }

  @override
  Future<int> runRetentionCleanup() async =>
      await _channel.invokeMethod<int>('runRetentionCleanup') ?? 0;

  @override
  Future<void> clearActivityHistory() async {
    await _channel.invokeMethod<bool>('clearActivityHistory');
  }

  @override
  Future<void> wipeAllData() async {
    await _channel.invokeMethod<bool>('wipeAllData');
  }
}
