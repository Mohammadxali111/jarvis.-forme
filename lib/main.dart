import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_theme.dart';
import 'device_manager_screen.dart';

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
        builder: (context, accent, _) => MaterialApp(
          title: 'JARVIS',
          debugShowCheckedModeBanner: false,
          theme: JarvisTheme.build(accent),
          home: const PackageManagerScreen(),
        ),
      );
}
