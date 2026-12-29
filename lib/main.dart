import 'package:flutter/material.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/auth_service.dart';
import 'services/backend.dart';
import 'services/local_db_service.dart';
import 'services/location_controller.dart';
import 'services/settings_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SettingsStore.load();
  await Backend.init();
  await AuthService.init();
  await locationController.init();
  final done = await SettingsStore.onboardingDone();
  final guestSkipped = await LocalDbService.isGuestSkipped();
  runApp(InaSafeApp(
    showOnboarding: !done,
    showAuthGate: authNotifier.value == null && !guestSkipped,
  ));
}

class InaSafeApp extends StatelessWidget {
  final bool showOnboarding;
  final bool showAuthGate;
  const InaSafeApp({
    super.key,
    required this.showOnboarding,
    required this.showAuthGate,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) => MaterialApp(
        title: 'InaSafe',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light),
        darkTheme: AppTheme.build(Brightness.dark),
        themeMode: mode,
        builder: (context, child) =>
            ContentWidth(child: child ?? const SizedBox.shrink()),
        home: _Root(
          showOnboarding: showOnboarding,
          showAuthGate: showAuthGate,
        ),
      ),
    );
  }
}

class _Root extends StatefulWidget {
  final bool showOnboarding;
  final bool showAuthGate;
  const _Root({required this.showOnboarding, required this.showAuthGate});

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  late bool _onboarding = widget.showOnboarding;
  late bool _authGate = widget.showAuthGate;

  @override
  Widget build(BuildContext context) {
    if (_onboarding) {
      return OnboardingScreen(onDone: () async {
        await SettingsStore.setOnboardingDone();
        if (mounted) setState(() => _onboarding = false);
      });
    }
    if (_authGate && authNotifier.value == null) {
      return AuthScreen(
        standalone: true,
        onSuccess: () {
          if (mounted) setState(() => _authGate = false);
        },
        onSkipGuest: () async {
          await LocalDbService.setGuestSkipped(true);
          if (mounted) setState(() => _authGate = false);
        },
      );
    }
    return const MainShell();
  }
}
