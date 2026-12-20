import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/native_bridge.dart';
import '../domain/models.dart';

class AppController extends ChangeNotifier {
  AppController({required ForwarderRepository repository}) : _repo = repository;

  final ForwarderRepository _repo;
  StreamSubscription<String>? _eventSub;

  BootstrapState _state = const BootstrapState();
  bool _loading = true;
  bool _unlocked = false;
  bool _busy = false;
  int _selectedTab = 0;

  BootstrapState get state => _state;
  AppSettings get settings => _state.settings;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  int get selectedTab => _selectedTab;
  bool get needsLockScreen => settings.appLockEnabled && _state.hasPin && !_unlocked;

  void setSelectedTab(int index) {
    if (_selectedTab == index) return;
    _selectedTab = index;
    notifyListeners();
  }

  Future<void> init() async {
    _eventSub?.cancel();
    _eventSub = _repo.events.listen((_) => refresh(), onError: (_) {});
    await refresh();
    _loading = false;
    if (!settings.appLockEnabled || !_state.hasPin) _unlocked = true;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      _state = await _repo.getBootstrapState();
    } catch (_) {
      // Keep last known UI state on transient channel error.
    }
    notifyListeners();
  }

  Future<void> saveSettings(AppSettings updated) async {
    await _repo.saveSettings(updated);
    await refresh();
  }

  Future<void> setMasterEnabled(bool enabled) async {
    if (enabled && settings.emergencyStop) await _repo.setEmergencyStop(false);
    await saveSettings(settings.copyWith(masterEnabled: enabled, emergencyStop: false));
  }

  Future<void> toggleEmergencyStop(bool active) async {
    await _repo.setEmergencyStop(active);
    await refresh();
  }

  Future<void> saveDestination(Destination destination) async {
    await _repo.saveDestination(destination);
    await refresh();
  }

  Future<void> deleteDestination(String id) async {
    await _repo.deleteDestination(id);
    await refresh();
  }

  Future<void> saveRule(ForwardingRule rule) async {
    await _repo.saveRule(rule);
    await refresh();
  }

  Future<void> deleteRule(String id) async {
    await _repo.deleteRule(id);
    await refresh();
  }

  Future<void> reorderRules(int oldIndex, int newIndex) async {
    final list = List<ForwardingRule>.from(_state.rules);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    await _repo.reorderRules(list.map((r) => r.id).toList());
    await refresh();
  }

  Future<void> saveProfile(ForwardingProfile profile) async {
    await _repo.saveProfile(profile);
    await refresh();
  }

  Future<void> deleteProfile(String id) async {
    await _repo.deleteProfile(id);
    await refresh();
  }

  Future<SimulationResult> simulateRule({required String sender, required String body}) =>
      _repo.simulateRule(sender: sender, body: body);

  Future<bool> retryQueueItem(String id) async {
    final ok = await _repo.retryQueueItem(id);
    await refresh();
    return ok;
  }

  Future<void> retryAllQueue() async {
    _busy = true;
    notifyListeners();
    try {
      await _repo.retryAllQueue();
    } finally {
      _busy = false;
      await refresh();
    }
  }

  Future<void> deleteQueueItem(String id) async {
    await _repo.deleteQueueItem(id);
    await refresh();
  }

  Future<Map<String, dynamic>> testSmsMessage({
    required String phoneNumber,
    required String countryCode,
    int? subId,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      return await _repo.testSmsMessage(phoneNumber: phoneNumber, countryCode: countryCode, subId: subId);
    } finally {
      _busy = false;
      await refresh();
    }
  }

  Future<bool> requestPermission(String permission) async {
    final granted = await _repo.requestPermission(permission);
    await refresh();
    return granted;
  }

  Future<void> openAppSettings() => _repo.openAppSettings();
  Future<void> openBatteryOptimizationSettings() => _repo.openBatteryOptimizationSettings();

  Future<bool> setPin(String pin) async {
    final ok = await _repo.setPin(pin);
    if (ok) {
      _unlocked = true;
      await refresh();
    }
    return ok;
  }

  Future<bool> verifyPin(String pin) async {
    final ok = await _repo.verifyPin(pin);
    if (ok) {
      _unlocked = true;
      notifyListeners();
    }
    return ok;
  }

  Future<void> clearPin() async {
    await _repo.clearPin();
    _unlocked = true;
    await refresh();
  }

  Future<bool> authenticateBiometric() async {
    final ok = await _repo.authenticateBiometric();
    if (ok) {
      _unlocked = true;
      notifyListeners();
    }
    return ok;
  }

  Future<String> exportConfig() => _repo.exportConfig();

  Future<Map<String, dynamic>> importConfig(String json) async {
    final summary = await _repo.importConfig(json);
    await refresh();
    return summary;
  }

  Future<int> runRetentionCleanup() async {
    final removed = await _repo.runRetentionCleanup();
    await refresh();
    return removed;
  }

  Future<void> clearActivityHistory() async {
    await _repo.clearActivityHistory();
    await refresh();
  }

  Future<void> wipeAllData() async {
    await _repo.wipeAllData();
    _unlocked = true;
    await refresh();
  }

  void lockApp() {
    if (settings.appLockEnabled && _state.hasPin) {
      _unlocked = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }
}
