import 'package:flutter/material.dart';
import 'application/app_controller.dart';
import 'data/native_bridge.dart';
import 'presentation/screens/app_lock_screen.dart';
import 'presentation/screens/home_shell.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController(repository: MethodChannelForwarderRepository());
  controller.init();
  runApp(PrivateSmsForwarderApp(controller: controller));
}

class PrivateSmsForwarderApp extends StatefulWidget {
  const PrivateSmsForwarderApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<PrivateSmsForwarderApp> createState() => _PrivateSmsForwarderAppState();
}

class _PrivateSmsForwarderAppState extends State<PrivateSmsForwarderApp>
    with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final paused = _pausedAt;
      _pausedAt = null;
      if (paused != null && DateTime.now().difference(paused).inSeconds >= 15) {
        widget.controller.lockApp();
      }
      widget.controller.refresh();
    }
  }

  ThemeMode _resolveThemeMode(String raw) => switch (raw) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final s = widget.controller.settings;
        final dyn = widget.controller.state.dynamicColors;

        return MaterialApp(
          title: 'Private SMS Forwarder',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(dyn, useDynamic: s.useDynamicColor),
          darkTheme: AppTheme.dark(dyn, useDynamic: s.useDynamicColor),
          themeMode: _resolveThemeMode(s.themeMode),
          home: widget.controller.isLoading
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : widget.controller.needsLockScreen
                  ? AppLockScreen(controller: widget.controller)
                  : !s.onboardingCompleted
                      ? OnboardingScreen(controller: widget.controller)
                      : HomeShell(controller: widget.controller),
        );
      },
    );
  }
}
