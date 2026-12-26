import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/session.dart';
import 'core/theme.dart';
import 'core/theme_mode.dart';
import 'screens/login_screen.dart';
import 'screens/shell_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/support_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: const SaApp(),
  ));
}

class SaApp extends ConsumerStatefulWidget {
  const SaApp({super.key});

  @override
  ConsumerState<SaApp> createState() => _SaAppState();
}

class _SaAppState extends ConsumerState<SaApp> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final phase = ref.watch(sessionProvider.select((s) => s.phase));
    final isOwner = ref.watch(isOwnerProvider);
    final Widget home = (!_splashDone || phase == Phase.loading)
        ? const SplashScreen()
        : (phase == Phase.signedOut ? const LoginScreen() : (isOwner ? const ShellScreen() : const SupportShell()));
    return MaterialApp(
      title: 'R-SA',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      home: home,
    );
  }
}
