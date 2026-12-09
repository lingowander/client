// SPDX-License-Identifier: GPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'features/story/cafe_opening_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LingowanderApp());
}

/// Offline cafe opening. No account, no model vendor.
class LingowanderApp extends StatelessWidget {
  const LingowanderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '语遇',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF245C66),
          brightness: Brightness.dark,
        ),
        brightness: Brightness.dark,
        visualDensity: VisualDensity.compact,
      ),
      home: const CafeOpeningPage(),
    );
  }
}
