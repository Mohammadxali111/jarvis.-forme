import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'assistant_overlay_screen.dart';
import 'app_theme.dart';
import 'device_manager_screen.dart';
import 'launcher_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JarvisTheme.load();
  runApp(const ProviderScope(child: JarvisApp()));
}

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
        valueListenable: JarvisTheme.accent,
        builder: (context, accent, _) {
          final initialRoute = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
          return MaterialApp(
            title: 'JARVIS',
            debugShowCheckedModeBanner: false,
            theme: JarvisTheme.build(accent),
            home: Builder(builder: (context) {
              if (initialRoute == '/assistant') return const AssistantOverlayScreen();
              if (initialRoute == '/home') {
                return JarvisLauncherScreen(onOpenManager: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PackageManagerScreen())));
              }
              return const PackageManagerScreen();
            }),
          );
        },
      );
}
