import 'models.dart';

class AppValidators {
  static final RegExp _e164 = RegExp(r'^\+[1-9]\d{6,14}$');

  /// Normalizes a phone number + optional country code to strict E.164 (+digits).
  /// Guards against double country codes (e.g. cc="+91" + "919876543210" -> "+919876543210"
  /// and already-doubled "+91919876543210" -> "+919876543210").
  static String? normalizeE164(String rawPhone, {String countryCode = ''}) {
    final cleaned = rawPhone.replaceAll(RegExp(r'[\s\-().]'), '').trim();
    if (cleaned.isEmpty) return null;

    final cc = countryCode.replaceAll(RegExp(r'\D'), '');
    String candidate;
    if (cleaned.startsWith('+')) {
      var digits = cleaned.substring(1).replaceAll(RegExp(r'\D'), '');
      digits = _collapseDoubleCountryCode(digits, cc);
      candidate = '+$digits';
    } else if (cleaned.startsWith('00')) {
      var digits = cleaned.substring(2).replaceAll(RegExp(r'\D'), '');
      digits = _collapseDoubleCountryCode(digits, cc);
      candidate = '+$digits';
    } else if (cc.isNotEmpty) {
      var local = cleaned.replaceFirst(RegExp(r'^0+'), '').replaceAll(RegExp(r'\D'), '');
      if (local.isEmpty) return null;
      // Strip duplicate country code if user pasted/typed it inside the mobile box too.
      if (local.startsWith(cc) && local.length > cc.length + 7 && local.length > 10) {
        local = local.substring(cc.length);
      }
      candidate = '+${_collapseDoubleCountryCode('$cc$local', cc)}';
    } else {
      candidate = '+${_collapseDoubleCountryCode(cleaned.replaceAll(RegExp(r'\D'), ''), '')}';
    }
    return _e164.hasMatch(candidate) ? candidate : null;
  }

  static String _collapseDoubleCountryCode(String digits, String explicitCc) {
    if (explicitCc.isNotEmpty && digits.startsWith('$explicitCc$explicitCc')) {
      final stripped = digits.substring(explicitCc.length);
      if (stripped.length >= explicitCc.length + 8 && stripped.length <= 15) {
        return stripped;
      }
    }
    if (explicitCc.isEmpty && digits.length >= 14) {
      final first2 = digits.substring(0, 2);
      final next2 = digits.substring(2, 4);
      if (first2 == next2 && digits.length - 2 >= 11 && digits.length - 2 <= 13) {
        return digits.substring(2);
      }
    }
    return digits;
  }

  /// Extracts ONLY the national digits for editing inside the Mobile Number field
  /// so the country code never appears twice across the Code & Mobile inputs.
  static String extractLocalNumber(String rawPhone, String countryCode) {
    final normalized = normalizeE164(rawPhone, countryCode: countryCode);
    final cc = countryCode.replaceAll(RegExp(r'\D'), '');
    if (normalized == null) {
      return rawPhone.replaceAll(RegExp(r'[^\d]'), '');
    }
    final digits = normalized.substring(1);
    if (cc.isNotEmpty && digits.startsWith(cc) && digits.length > cc.length) {
      return digits.substring(cc.length);
    }
    return digits;
  }

  /// Formats an E.164 phone number nicely for display (e.g. "+91 98765 43210").
  static String formatPhoneDisplay(String rawPhone, {String countryCode = ''}) {
    final e164 = normalizeE164(rawPhone, countryCode: countryCode);
    if (e164 == null) return rawPhone;
    final digits = e164.substring(1);
    final cc = countryCode.replaceAll(RegExp(r'\D'), '');
    if (cc.isNotEmpty && digits.startsWith(cc)) {
      final local = digits.substring(cc.length);
      if (local.length == 10) {
        return '+$cc ${local.substring(0, 5)} ${local.substring(5)}';
      }
      return '+$cc $local';
    }
    return e164;
  }

  static String formatMessagePreview(AppSettings settings) {
    final prefix = settings.customPrefix.trim().isEmpty
        ? 'PRIVATE SMS FORWARDER'
        : settings.customPrefix.trim();
    final parts = <String>[prefix];
    if (settings.includeSender) parts.add('From: +91XXXXXXXXXX');
    if (settings.includeDateTime) parts.add('20 December 2026, 10:30 AM');
    if (settings.includeContent) parts.add('Your bank transaction alert message.');
    return parts.join('\n\n');
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static String formatTimestamp(int ms) {
    if (ms <= 0) return 'Never';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final sameDay = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (sameDay) return 'Today, $hour:$minute $period';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour:$minute $period';
  }

  static String formatRelativeTime(int ms) {
    if (ms <= 0) return 'No activity yet';
    final diff = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
    if (diff.isNegative) {
      final ahead = diff.abs();
      if (ahead.inSeconds < 60) return 'in ${ahead.inSeconds}s';
      if (ahead.inMinutes < 60) return 'in ${ahead.inMinutes}m';
      return 'in ${ahead.inHours}h';
    }
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  static String formatMinutesOfDay(int totalMinutes) {
    final safe = totalMinutes.clamp(0, 1439);
    final h24 = safe ~/ 60;
    final m = (safe % 60).toString().padLeft(2, '0');
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final period = h24 >= 12 ? 'PM' : 'AM';
    return '$h12:$m $period';
  }

  static String statusExplanation(ForwardingStatus status) => switch (status) {
        ForwardingStatus.queued => 'Encrypted locally; waiting to retry via JobScheduler.',
        ForwardingStatus.submitted => 'Handed to Android carrier radio; awaiting SENT report.',
        ForwardingStatus.sent => 'Carrier accepted SMS; awaiting recipient delivery report.',
        ForwardingStatus.delivered => 'Confirmed delivered by carrier delivery report.',
        ForwardingStatus.failed => 'Transmission failed; see reason below.',
        ForwardingStatus.suppressed => 'Skipped or blocked locally by a rule; never forwarded.',
      };

  static String manufacturerBatteryGuidance(String manufacturer) {
    final m = manufacturer.toLowerCase();
    if (m.contains('xiaomi') || m.contains('redmi') || m.contains('poco')) {
      return 'Xiaomi/MIUI: Enable Autostart, set Battery Saver to "No restrictions", and lock the app in Recents.';
    }
    if (m.contains('samsung')) {
      return 'Samsung One UI: Set Battery to "Unrestricted" and remove from Sleeping / Deep sleeping apps.';
    }
    if (m.contains('oneplus') || m.contains('oppo') || m.contains('realme')) {
      return 'ColorOS/OxygenOS: Allow background activity and Auto-launch under App battery management.';
    }
    if (m.contains('vivo') || m.contains('iqoo')) {
      return 'Funtouch/OriginOS: Allow high background power usage and enable Autostart.';
    }
    if (m.contains('huawei') || m.contains('honor')) {
      return 'EMUI/MagicOS: Switch App launch to Manual and allow Auto-launch and Run in background.';
    }
    return 'Set battery usage to "Unrestricted" so background SMS forwarding and retries are not delayed in Doze mode. Android force-stop halts background execution until reopened.';
  }
}
