import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await widget.controller.saveSettings(
      widget.controller.settings.copyWith(onboardingCompleted: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final perms = widget.controller.state.permissions;

    final pages = [
      _OnboardingPage(
        badge: '100% OFFLINE',
        title: 'Private SMS\nForwarder',
        body:
            'Automatically forward incoming SMS messages to any mobile number in the background — with zero internet permission, zero backend servers, zero ads, and zero tracking.',
        icon: Icons.shield_outlined,
        gradient: const [AppColors.deepIndigo, AppColors.electricBlue],
        extra: const [
          _BulletRow(icon: Icons.wifi_off_rounded, text: 'No INTERNET permission declared anywhere in the APK'),
          _BulletRow(icon: Icons.lock_outline_rounded, text: 'AES-256-GCM encrypted local settings & retry queue'),
          _BulletRow(icon: Icons.rule_rounded, text: 'Smart local OTP, Banking & Delivery rules + spam blocking'),
        ],
      ),
      _OnboardingPage(
        badge: 'MINIMAL PERMISSIONS',
        title: 'Grant SMS\npermissions',
        body:
            'We never ask for contacts, location, camera, microphone, accessibility, overlay, or phone-state permissions. Completed SMS bodies are scrubbed automatically.',
        icon: Icons.admin_panel_settings_outlined,
        gradient: const [AppColors.softViolet, AppColors.deepIndigo],
        extra: [
          _PermissionTile(
            title: 'Receive SMS (Required)',
            subtitle: 'Captures incoming SMS broadcasts locally.',
            granted: perms.receiveSms,
            onRequest: () => widget.controller.requestPermission('smsReceive'),
          ),
          const SizedBox(height: 10),
          _PermissionTile(
            title: 'Send SMS (Required)',
            subtitle: 'Forwards matching SMS directly via your SIM card.',
            granted: perms.sendSms,
            onRequest: () => widget.controller.requestPermission('smsSend'),
          ),
          const SizedBox(height: 10),
          _PermissionTile(
            title: 'Notifications (Optional)',
            subtitle: 'Alerts you when forwarding fails (no SMS body shown).',
            granted: perms.notifications,
            onRequest: () => widget.controller.requestPermission('notifications'),
          ),
        ],
      ),
    ];

    final isLast = _page == pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  Row(
                    children: List.generate(
                      pages.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _page ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? scheme.primary : scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton(onPressed: _finish, child: const Text('Skip')),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  if (_page > 0) ...[
                    OutlinedButton(
                      onPressed: () => _pageController.previousPage(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                      ),
                      child: const Text('Back'),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: isLast
                          ? _finish
                          : () => _pageController.nextPage(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                              ),
                      child: Text(isLast ? 'Open Dashboard' : 'Continue'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.badge,
    required this.title,
    required this.body,
    required this.icon,
    required this.gradient,
    required this.extra,
  });

  final String badge;
  final String title;
  final String body;
  final IconData icon;
  final List<Color> gradient;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      children: [
        Container(
          height: 170,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: [
              BoxShadow(
                color: gradient.last.withValues(alpha: 0.28),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -30,
                top: -30,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
              Positioned(
                right: 26,
                bottom: -44,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.06)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                      ),
                    ),
                    Icon(icon, color: Colors.white, size: 48),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(title, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.08, letterSpacing: -0.9, color: scheme.onSurface)),
        const SizedBox(height: 12),
        Text(body, style: TextStyle(fontSize: 14.5, height: 1.5, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 20),
        ...extra,
      ],
    );
  }
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(text, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onRequest,
  });

  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(
          granted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          color: granted ? AppColors.modernGreen : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: granted
            ? const Text('Granted', style: TextStyle(color: AppColors.modernGreen, fontWeight: FontWeight.w700, fontSize: 12))
            : FilledButton.tonal(onPressed: onRequest, child: const Text('Allow')),
      ),
    );
  }
}
