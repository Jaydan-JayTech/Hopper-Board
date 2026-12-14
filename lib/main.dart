import 'package:flutter/material.dart';

import 'board/kiosk.dart';
import 'board/settings.dart';
import 'screens/board_screen.dart';
import 'theme.dart';
import 'widgets/motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await BoardSettings.load();
  Motion.reduce = settings.reduceMotion;
  await Kiosk.start();
  runApp(HopperBoardApp(settings: settings));
}

class HopperBoardApp extends StatelessWidget {
  const HopperBoardApp({super.key, required this.settings});
  final BoardSettings settings;

  @override
  Widget build(BuildContext context) {
    // The same switch as main Hopper: Pro is always dark and uses Inter.
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        Motion.reduce = settings.reduceMotion;
        final pro = settings.pro;
        HopperType.pro = pro;
        return MaterialApp(
          title: 'Hopper Board',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light, pro: pro),
          darkTheme: buildTheme(Brightness.dark, pro: pro),
          // Classic: each screen picks its own (dark corridor, light door and setup).
          themeMode: pro ? ThemeMode.dark : ThemeMode.light,
          home: BoardScreen(settings: settings),
        );
      },
    );
  }
}
