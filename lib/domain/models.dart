import 'package:flutter/foundation.dart';

enum ForwardingStatus {
  queued('queued', 'Queued'),
  submitted('submitted', 'Submitted'),
  sent('sent', 'Sent'),
  delivered('delivered', 'Delivered'),
  failed('failed', 'Failed'),
  suppressed('suppressed', 'Blocked');

  const ForwardingStatus(this.wire, this.label);
  final String wire;
  final String label;

  static ForwardingStatus fromWire(String? raw) => ForwardingStatus.values.firstWhere(
        (s) => s.wire == raw?.toLowerCase(),
        orElse: () => ForwardingStatus.queued,
      );
}

enum SenderCategory {
  any('any', 'Any Message'),
  otp('otp', 'OTP'),
  banking('banking', 'Banking'),
  delivery('delivery', 'Delivery'),
  promotional('promotional', 'Promotional');

  const SenderCategory(this.wire, this.label);
  final String wire;
  final String label;

  static SenderCategory fromWire(String? raw) => SenderCategory.values.firstWhere(
        (c) => c.wire == raw?.toLowerCase(),
        orElse: () => SenderCategory.any,
      );
}

enum RuleActionType {
  forward('forward', 'Forward'),
  block('block', 'Block');

  const RuleActionType(this.wire, this.label);
  final String wire;
  final String label;

  static RuleActionType fromWire(String? raw) =>
      raw?.toLowerCase() == 'block' ? RuleActionType.block : RuleActionType.forward;
}

@immutable
class ForwardingProfile {
  const ForwardingProfile({
    required this.id,
    required this.name,
    this.description = '',
    this.enabled = true,
  });

  final String id;
  final String name;
  final String description;
  final bool enabled;

  factory ForwardingProfile.fromJson(Map<String, dynamic> json) => ForwardingProfile(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Profile',
        description: json['description']?.toString() ?? '',
        enabled: json['enabled'] != false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'enabled': enabled,
      };
}

@immutable
class Destination {
  const Destination({
    required this.id,
    required this.name,
    required this.countryCode,
    required this.phoneNumber,
    this.enabled = true,
    this.profileId = 'personal',
  });

  final String id;
  final String name;
  final String countryCode;
  final String phoneNumber;
  final bool enabled;
  final String profileId;

  String get displayPhone {
    if (phoneNumber.startsWith('+')) return phoneNumber;
    final cc = countryCode.trim();
    return cc.isEmpty ? phoneNumber : '$cc $phoneNumber';
  }

  Destination copyWith({
    String? id,
    String? name,
    String? countryCode,
    String? phoneNumber,
    bool? enabled,
    String? profileId,
  }) =>
      Destination(
        id: id ?? this.id,
        name: name ?? this.name,
        countryCode: countryCode ?? this.countryCode,
        phoneNumber: phoneNumber ?? this.phoneNumber,
        enabled: enabled ?? this.enabled,
        profileId: profileId ?? this.profileId,
      );

  factory Destination.fromJson(Map<String, dynamic> json) => Destination(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        countryCode: json['countryCode']?.toString() ?? '',
        phoneNumber: json['phoneNumber']?.toString() ?? '',
        enabled: json['enabled'] != false,
        profileId: json['profileId']?.toString() ?? 'personal',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'countryCode': countryCode,
        'phoneNumber': phoneNumber,
        'enabled': enabled,
        'profileId': profileId,
      };
}

@immutable
class ForwardingRule {
  const ForwardingRule({
    required this.id,
    required this.name,
    required this.priority,
    this.enabled = true,
    this.profileId = 'all',
    this.senderFilter = '',
    this.senderCategory = SenderCategory.any,
    this.includeKeywords = const [],
    this.excludeKeywords = const [],
    this.caseSensitive = false,
    this.actionType = RuleActionType.forward,
    this.destinationIds = const [],
    this.customFormatTemplate = '',
    this.scheduleEnabled = false,
    this.scheduleStartMinutes = 0,
    this.scheduleEndMinutes = 1439,
    this.scheduleDays = const [1, 2, 3, 4, 5, 6, 7],
  });

  final String id;
  final String name;
  final int priority;
  final bool enabled;
  final String profileId;
  final String senderFilter;
  final SenderCategory senderCategory;
  final List<String> includeKeywords;
  final List<String> excludeKeywords;
  final bool caseSensitive;
  final RuleActionType actionType;
  final List<String> destinationIds;
  final String customFormatTemplate;
  final bool scheduleEnabled;
  final int scheduleStartMinutes;
  final int scheduleEndMinutes;
  final List<int> scheduleDays;

  ForwardingRule copyWith({
    String? id,
    String? name,
    int? priority,
    bool? enabled,
    String? profileId,
    String? senderFilter,
    SenderCategory? senderCategory,
    List<String>? includeKeywords,
    List<String>? excludeKeywords,
    bool? caseSensitive,
    RuleActionType? actionType,
    List<String>? destinationIds,
    String? customFormatTemplate,
    bool? scheduleEnabled,
    int? scheduleStartMinutes,
    int? scheduleEndMinutes,
    List<int>? scheduleDays,
  }) =>
      ForwardingRule(
        id: id ?? this.id,
        name: name ?? this.name,
        priority: priority ?? this.priority,
        enabled: enabled ?? this.enabled,
        profileId: profileId ?? this.profileId,
        senderFilter: senderFilter ?? this.senderFilter,
        senderCategory: senderCategory ?? this.senderCategory,
        includeKeywords: includeKeywords ?? this.includeKeywords,
        excludeKeywords: excludeKeywords ?? this.excludeKeywords,
        caseSensitive: caseSensitive ?? this.caseSensitive,
        actionType: actionType ?? this.actionType,
        destinationIds: destinationIds ?? this.destinationIds,
        customFormatTemplate: customFormatTemplate ?? this.customFormatTemplate,
        scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
        scheduleStartMinutes: scheduleStartMinutes ?? this.scheduleStartMinutes,
        scheduleEndMinutes: scheduleEndMinutes ?? this.scheduleEndMinutes,
        scheduleDays: scheduleDays ?? this.scheduleDays,
      );

  factory ForwardingRule.fromJson(Map<String, dynamic> json) => ForwardingRule(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Rule',
        priority: (json['priority'] as num?)?.toInt() ?? 100,
        enabled: json['enabled'] != false,
        profileId: json['profileId']?.toString() ?? 'all',
        senderFilter: json['senderFilter']?.toString() ?? '',
        senderCategory: SenderCategory.fromWire(json['senderCategory']?.toString()),
        includeKeywords: (json['includeKeywords'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        excludeKeywords: (json['excludeKeywords'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        caseSensitive: json['caseSensitive'] == true,
        actionType: RuleActionType.fromWire(json['actionType']?.toString()),
        destinationIds: (json['destinationIds'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        customFormatTemplate: json['customFormatTemplate']?.toString() ?? '',
        scheduleEnabled: json['scheduleEnabled'] == true,
        scheduleStartMinutes: (json['scheduleStartMinutes'] as num?)?.toInt() ?? 0,
        scheduleEndMinutes: (json['scheduleEndMinutes'] as num?)?.toInt() ?? 1439,
        scheduleDays: (json['scheduleDays'] as List<dynamic>? ?? [1, 2, 3, 4, 5, 6, 7])
            .map((e) => (e as num).toInt())
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'priority': priority,
        'enabled': enabled,
        'profileId': profileId,
        'senderFilter': senderFilter,
        'senderCategory': senderCategory.wire,
        'includeKeywords': includeKeywords,
        'excludeKeywords': excludeKeywords,
        'caseSensitive': caseSensitive,
        'actionType': actionType.wire,
        'destinationIds': destinationIds,
        'customFormatTemplate': customFormatTemplate,
        'scheduleEnabled': scheduleEnabled,
        'scheduleStartMinutes': scheduleStartMinutes,
        'scheduleEndMinutes': scheduleEndMinutes,
        'scheduleDays': scheduleDays,
      };
}

@immutable
class AppSettings {
  const AppSettings({
    this.masterEnabled = false,
    this.emergencyStop = false,
    this.customPrefix = 'PRIVATE SMS FORWARDER',
    this.includeSender = true,
    this.includeDateTime = true,
    this.includeContent = true,
    this.defaultSimMode = 'same_as_received',
    this.defaultSimSubId = -1,
    this.maxRetries = 5,
    this.initialBackoffSeconds = 30,
    this.quietHoursEnabled = false,
    this.quietHoursStartMinutes = 23 * 60,
    this.quietHoursEndMinutes = 7 * 60,
    this.quietHoursAllowOtp = true,
    this.retentionDays = 14,
    this.storeCompletedContent = false,
    this.duplicateWindowSeconds = 120,
    this.notificationsEnabled = true,
    this.notifyOnSuccess = false,
    this.notifyOnFailure = true,
    this.themeMode = 'system',
    this.useDynamicColor = true,
    this.appLockEnabled = false,
    this.biometricEnabled = false,
    this.onboardingCompleted = false,
    this.activeProfileId = 'personal',
  });

  final bool masterEnabled;
  final bool emergencyStop;
  final String customPrefix;
  final bool includeSender;
  final bool includeDateTime;
  final bool includeContent;
  final String defaultSimMode;
  final int defaultSimSubId;
  final int maxRetries;
  final int initialBackoffSeconds;
  final bool quietHoursEnabled;
  final int quietHoursStartMinutes;
  final int quietHoursEndMinutes;
  final bool quietHoursAllowOtp;
  final int retentionDays;
  final bool storeCompletedContent;
  final int duplicateWindowSeconds;
  final bool notificationsEnabled;
  final bool notifyOnSuccess;
  final bool notifyOnFailure;
  final String themeMode;
  final bool useDynamicColor;
  final bool appLockEnabled;
  final bool biometricEnabled;
  final bool onboardingCompleted;
  final String activeProfileId;

  AppSettings copyWith({
    bool? masterEnabled,
    bool? emergencyStop,
    String? customPrefix,
    bool? includeSender,
    bool? includeDateTime,
    bool? includeContent,
    String? defaultSimMode,
    int? defaultSimSubId,
    int? maxRetries,
    int? initialBackoffSeconds,
    bool? quietHoursEnabled,
    int? quietHoursStartMinutes,
    int? quietHoursEndMinutes,
    bool? quietHoursAllowOtp,
    int? retentionDays,
    bool? storeCompletedContent,
    int? duplicateWindowSeconds,
    bool? notificationsEnabled,
    bool? notifyOnSuccess,
    bool? notifyOnFailure,
    String? themeMode,
    bool? useDynamicColor,
    bool? appLockEnabled,
    bool? biometricEnabled,
    bool? onboardingCompleted,
    String? activeProfileId,
  }) =>
      AppSettings(
        masterEnabled: masterEnabled ?? this.masterEnabled,
        emergencyStop: emergencyStop ?? this.emergencyStop,
        customPrefix: customPrefix ?? this.customPrefix,
        includeSender: includeSender ?? this.includeSender,
        includeDateTime: includeDateTime ?? this.includeDateTime,
        includeContent: includeContent ?? this.includeContent,
        defaultSimMode: defaultSimMode ?? this.defaultSimMode,
        defaultSimSubId: defaultSimSubId ?? this.defaultSimSubId,
        maxRetries: maxRetries ?? this.maxRetries,
        initialBackoffSeconds: initialBackoffSeconds ?? this.initialBackoffSeconds,
        quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
        quietHoursStartMinutes: quietHoursStartMinutes ?? this.quietHoursStartMinutes,
        quietHoursEndMinutes: quietHoursEndMinutes ?? this.quietHoursEndMinutes,
        quietHoursAllowOtp: quietHoursAllowOtp ?? this.quietHoursAllowOtp,
        retentionDays: retentionDays ?? this.retentionDays,
        storeCompletedContent: storeCompletedContent ?? this.storeCompletedContent,
        duplicateWindowSeconds: duplicateWindowSeconds ?? this.duplicateWindowSeconds,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        notifyOnSuccess: notifyOnSuccess ?? this.notifyOnSuccess,
        notifyOnFailure: notifyOnFailure ?? this.notifyOnFailure,
        themeMode: themeMode ?? this.themeMode,
        useDynamicColor: useDynamicColor ?? this.useDynamicColor,
        appLockEnabled: appLockEnabled ?? this.appLockEnabled,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
        activeProfileId: activeProfileId ?? this.activeProfileId,
      );

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        masterEnabled: json['masterEnabled'] == true,
        emergencyStop: json['emergencyStop'] == true,
        customPrefix: json['customPrefix']?.toString() ?? 'PRIVATE SMS FORWARDER',
        includeSender: json['includeSender'] != false,
        includeDateTime: json['includeDateTime'] != false,
        includeContent: json['includeContent'] != false,
        defaultSimMode: json['defaultSimMode']?.toString() ?? 'same_as_received',
        defaultSimSubId: (json['defaultSimSubId'] as num?)?.toInt() ?? -1,
        maxRetries: (json['maxRetries'] as num?)?.toInt() ?? 5,
        initialBackoffSeconds: (json['initialBackoffSeconds'] as num?)?.toInt() ?? 30,
        quietHoursEnabled: json['quietHoursEnabled'] == true,
        quietHoursStartMinutes: (json['quietHoursStartMinutes'] as num?)?.toInt() ?? 23 * 60,
        quietHoursEndMinutes: (json['quietHoursEndMinutes'] as num?)?.toInt() ?? 7 * 60,
        quietHoursAllowOtp: json['quietHoursAllowOtp'] != false,
        retentionDays: (json['retentionDays'] as num?)?.toInt() ?? 14,
        storeCompletedContent: json['storeCompletedContent'] == true,
        duplicateWindowSeconds: (json['duplicateWindowSeconds'] as num?)?.toInt() ?? 120,
        notificationsEnabled: json['notificationsEnabled'] != false,
        notifyOnSuccess: json['notifyOnSuccess'] == true,
        notifyOnFailure: json['notifyOnFailure'] != false,
        themeMode: json['themeMode']?.toString() ?? 'system',
        useDynamicColor: json['useDynamicColor'] != false,
        appLockEnabled: json['appLockEnabled'] == true,
        biometricEnabled: json['biometricEnabled'] == true,
        onboardingCompleted: json['onboardingCompleted'] == true,
        activeProfileId: json['activeProfileId']?.toString() ?? 'personal',
      );

  Map<String, dynamic> toJson() => {
        'masterEnabled': masterEnabled,
        'emergencyStop': emergencyStop,
        'customPrefix': customPrefix,
        'includeSender': includeSender,
        'includeDateTime': includeDateTime,
        'includeContent': includeContent,
        'defaultSimMode': defaultSimMode,
        'defaultSimSubId': defaultSimSubId,
        'maxRetries': maxRetries,
        'initialBackoffSeconds': initialBackoffSeconds,
        'quietHoursEnabled': quietHoursEnabled,
        'quietHoursStartMinutes': quietHoursStartMinutes,
        'quietHoursEndMinutes': quietHoursEndMinutes,
        'quietHoursAllowOtp': quietHoursAllowOtp,
        'retentionDays': retentionDays,
        'storeCompletedContent': storeCompletedContent,
        'duplicateWindowSeconds': duplicateWindowSeconds,
        'notificationsEnabled': notificationsEnabled,
        'notifyOnSuccess': notifyOnSuccess,
        'notifyOnFailure': notifyOnFailure,
        'themeMode': themeMode,
        'useDynamicColor': useDynamicColor,
        'appLockEnabled': appLockEnabled,
        'biometricEnabled': biometricEnabled,
        'onboardingCompleted': onboardingCompleted,
        'activeProfileId': activeProfileId,
      };
}

@immutable
class QueueItem {
  const QueueItem({
    required this.id,
    required this.sender,
    required this.receivedAtMs,
    required this.destinationLabel,
    required this.destinationPhone,
    required this.ruleName,
    required this.status,
    required this.retryCount,
    required this.maxRetries,
    required this.lastAttemptMs,
    required this.nextRetryMs,
    required this.failureCode,
    required this.failureReason,
    required this.hasContent,
  });

  final String id;
  final String sender;
  final int receivedAtMs;
  final String destinationLabel;
  final String destinationPhone;
  final String ruleName;
  final ForwardingStatus status;
  final int retryCount;
  final int maxRetries;
  final int lastAttemptMs;
  final int nextRetryMs;
  final String failureCode;
  final String failureReason;
  final bool hasContent;

  factory QueueItem.fromJson(Map<String, dynamic> json) => QueueItem(
        id: json['id']?.toString() ?? '',
        sender: json['sender']?.toString() ?? 'Unknown',
        receivedAtMs: (json['receivedAtMs'] as num?)?.toInt() ?? 0,
        destinationLabel: json['destinationLabel']?.toString() ?? '',
        destinationPhone: json['destinationPhone']?.toString() ?? '',
        ruleName: json['ruleName']?.toString() ?? '',
        status: ForwardingStatus.fromWire(json['status']?.toString()),
        retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
        maxRetries: (json['maxRetries'] as num?)?.toInt() ?? 5,
        lastAttemptMs: (json['lastAttemptMs'] as num?)?.toInt() ?? 0,
        nextRetryMs: (json['nextRetryMs'] as num?)?.toInt() ?? 0,
        failureCode: json['failureCode']?.toString() ?? '',
        failureReason: json['failureReason']?.toString() ?? '',
        hasContent: json['hasContent'] == true,
      );
}

@immutable
class ActivityRecord {
  const ActivityRecord({
    required this.id,
    required this.timestampMs,
    required this.sender,
    required this.destinationLabel,
    required this.destinationPhone,
    required this.ruleName,
    required this.status,
    required this.failureCode,
    required this.failureReason,
    this.contentPreview = '',
  });

  final String id;
  final int timestampMs;
  final String sender;
  final String destinationLabel;
  final String destinationPhone;
  final String ruleName;
  final ForwardingStatus status;
  final String failureCode;
  final String failureReason;
  final String contentPreview;

  factory ActivityRecord.fromJson(Map<String, dynamic> json) => ActivityRecord(
        id: json['id']?.toString() ?? '',
        timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
        sender: json['sender']?.toString() ?? 'Unknown',
        destinationLabel: json['destinationLabel']?.toString() ?? '',
        destinationPhone: json['destinationPhone']?.toString() ?? '',
        ruleName: json['ruleName']?.toString() ?? '',
        status: ForwardingStatus.fromWire(json['status']?.toString()),
        failureCode: json['failureCode']?.toString() ?? '',
        failureReason: json['failureReason']?.toString() ?? '',
        contentPreview: json['contentPreview']?.toString() ?? '',
      );
}

@immutable
class ForwardingStats {
  const ForwardingStats({
    this.queued = 0,
    this.submitted = 0,
    this.sent = 0,
    this.delivered = 0,
    this.failed = 0,
    this.suppressed = 0,
    this.totalAccepted = 0,
    this.pendingQueueCount = 0,
    this.failedQueueCount = 0,
    this.lastActivityMs = 0,
  });

  final int queued;
  final int submitted;
  final int sent;
  final int delivered;
  final int failed;
  final int suppressed;
  final int totalAccepted;
  final int pendingQueueCount;
  final int failedQueueCount;
  final int lastActivityMs;

  factory ForwardingStats.fromJson(Map<String, dynamic> json) => ForwardingStats(
        queued: (json['queued'] as num?)?.toInt() ?? 0,
        submitted: (json['submitted'] as num?)?.toInt() ?? 0,
        sent: (json['sent'] as num?)?.toInt() ?? 0,
        delivered: (json['delivered'] as num?)?.toInt() ?? 0,
        failed: (json['failed'] as num?)?.toInt() ?? 0,
        suppressed: (json['suppressed'] as num?)?.toInt() ?? 0,
        totalAccepted: (json['totalAccepted'] as num?)?.toInt() ?? 0,
        pendingQueueCount: (json['pendingQueueCount'] as num?)?.toInt() ?? 0,
        failedQueueCount: (json['failedQueueCount'] as num?)?.toInt() ?? 0,
        lastActivityMs: (json['lastActivityMs'] as num?)?.toInt() ?? 0,
      );
}

@immutable
class PermissionsSnapshot {
  const PermissionsSnapshot({
    this.receiveSms = false,
    this.sendSms = false,
    this.notifications = false,
    this.biometricAvailable = false,
  });

  final bool receiveSms;
  final bool sendSms;
  final bool notifications;
  final bool biometricAvailable;

  factory PermissionsSnapshot.fromJson(Map<String, dynamic> json) => PermissionsSnapshot(
        receiveSms: json['receiveSms'] == true,
        sendSms: json['sendSms'] == true,
        notifications: json['notifications'] == true,
        biometricAvailable: json['biometricAvailable'] == true,
      );
}

@immutable
class DynamicColorsSnapshot {
  const DynamicColorsSnapshot({this.available = false, this.primary, this.tertiary});

  final bool available;
  final int? primary;
  final int? tertiary;

  factory DynamicColorsSnapshot.fromJson(Map<String, dynamic> json) => DynamicColorsSnapshot(
        available: json['available'] == true,
        primary: (json['primary'] as num?)?.toInt(),
        tertiary: (json['tertiary'] as num?)?.toInt(),
      );
}

@immutable
class SimulationMatch {
  const SimulationMatch({
    required this.ruleName,
    required this.destinationName,
    required this.destinationPhone,
    required this.formattedMessage,
  });

  final String ruleName;
  final String destinationName;
  final String destinationPhone;
  final String formattedMessage;

  factory SimulationMatch.fromJson(Map<String, dynamic> json) => SimulationMatch(
        ruleName: json['ruleName']?.toString() ?? '',
        destinationName: json['destinationName']?.toString() ?? '',
        destinationPhone: json['destinationPhone']?.toString() ?? '',
        formattedMessage: json['formattedMessage']?.toString() ?? '',
      );
}

@immutable
class SimulationResult {
  const SimulationResult({
    this.detectedCategories = const [],
    this.blockedByRuleName,
    this.suppressedReason,
    this.matches = const [],
  });

  final List<String> detectedCategories;
  final String? blockedByRuleName;
  final String? suppressedReason;
  final List<SimulationMatch> matches;

  factory SimulationResult.fromJson(Map<String, dynamic> json) => SimulationResult(
        detectedCategories: (json['detectedCategories'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        blockedByRuleName: json['blockedByRuleName']?.toString(),
        suppressedReason: json['suppressedReason']?.toString(),
        matches: (json['matches'] as List<dynamic>? ?? [])
            .map((e) => SimulationMatch.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

@immutable
class BootstrapState {
  const BootstrapState({
    this.settings = const AppSettings(),
    this.hasPin = false,
    this.profiles = const [],
    this.destinations = const [],
    this.rules = const [],
    this.queue = const [],
    this.activities = const [],
    this.stats = const ForwardingStats(),
    this.observedSims = const [],
    this.permissions = const PermissionsSnapshot(),
    this.dynamicColors = const DynamicColorsSnapshot(),
    this.isIgnoringBatteryOptimizations = false,
    this.deviceManufacturer = 'Android',
    this.databaseSizeBytes = 0,
    this.prefsSizeBytes = 0,
  });

  final AppSettings settings;
  final bool hasPin;
  final List<ForwardingProfile> profiles;
  final List<Destination> destinations;
  final List<ForwardingRule> rules;
  final List<QueueItem> queue;
  final List<ActivityRecord> activities;
  final ForwardingStats stats;
  final List<int> observedSims;
  final PermissionsSnapshot permissions;
  final DynamicColorsSnapshot dynamicColors;
  final bool isIgnoringBatteryOptimizations;
  final String deviceManufacturer;
  final int databaseSizeBytes;
  final int prefsSizeBytes;

  factory BootstrapState.fromJson(Map<String, dynamic> json) => BootstrapState(
        settings: AppSettings.fromJson(Map<String, dynamic>.from(json['settings'] as Map? ?? {})),
        hasPin: json['hasPin'] == true,
        profiles: (json['profiles'] as List<dynamic>? ?? [])
            .map((e) => ForwardingProfile.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        destinations: (json['destinations'] as List<dynamic>? ?? [])
            .map((e) => Destination.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        rules: (json['rules'] as List<dynamic>? ?? [])
            .map((e) => ForwardingRule.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        queue: (json['queue'] as List<dynamic>? ?? [])
            .map((e) => QueueItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        activities: (json['activities'] as List<dynamic>? ?? [])
            .map((e) => ActivityRecord.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        stats: ForwardingStats.fromJson(Map<String, dynamic>.from(json['stats'] as Map? ?? {})),
        observedSims: (json['observedSims'] as List<dynamic>? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        permissions: PermissionsSnapshot.fromJson(
          Map<String, dynamic>.from(json['permissions'] as Map? ?? {}),
        ),
        dynamicColors: DynamicColorsSnapshot.fromJson(
          Map<String, dynamic>.from(json['dynamicColors'] as Map? ?? {}),
        ),
        isIgnoringBatteryOptimizations: json['isIgnoringBatteryOptimizations'] == true,
        deviceManufacturer: json['deviceManufacturer']?.toString() ?? 'Android',
        databaseSizeBytes: (json['databaseSizeBytes'] as num?)?.toInt() ?? 0,
        prefsSizeBytes: (json['prefsSizeBytes'] as num?)?.toInt() ?? 0,
      );
}
