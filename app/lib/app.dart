import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/providers.dart';
import 'data/settings_providers.dart';
import 'features/first_run/first_run_flow.dart';
import 'features/home/home_screen.dart';
import 'ui/hd_theme.dart';
import 'ui/tv_canvas.dart';

/// The app shell: dark TV theme, the 1080-design-px canvas, and the first-run steps or the home screen.
/// Writes any pending layout and settings changes as soon as HomeDeck leaves the front (the process may
/// be killed while it is in the background).
class HomeDeckApp extends ConsumerStatefulWidget {
  const HomeDeckApp({super.key});

  @override
  ConsumerState<HomeDeckApp> createState() => _HomeDeckAppState();
}

class _HomeDeckAppState extends ConsumerState<HomeDeckApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    unawaited(ref.read(layoutStoreProvider).flush());
    unawaited(ref.read(settingsStoreProvider).flush());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HomeDeck',
      debugShowCheckedModeBanner: false,
      theme: HdTheme.dark(),
      themeMode: ThemeMode.dark,
      builder: (context, child) => TvCanvas(child: child ?? const SizedBox.shrink()),
      home: const StartScreen(),
    );
  }
}

/// The first-run steps until they are done or skipped, then the home screen.
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(settingsProvider.select((s) => s.firstRunDone));
    return done ? const HomeScreen() : const FirstRunFlow();
  }
}
