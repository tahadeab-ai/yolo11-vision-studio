import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/cockpit/cockpit_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YoloNcnnCockpitApp());
}

class YoloNcnnCockpitApp extends StatelessWidget {
  const YoloNcnnCockpitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YOLO NCNN Real-Time Detector',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        fontFamily: "Cairo",
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.cyan,
        fontFamily: "Cairo",
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', 'US'), Locale('ar', 'SA')],
      home: const CockpitScreen(),
    );
  }
}
