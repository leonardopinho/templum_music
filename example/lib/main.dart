import 'package:flutter/material.dart';

import 'chords_demo.dart';
import 'fretboard_demo.dart';
import 'sheet_music_demo.dart';
import 'tablature_demo.dart';

void main() {
  runApp(const TemplumMusicExampleApp());
}

class TemplumMusicExampleApp extends StatefulWidget {
  const TemplumMusicExampleApp({super.key});

  @override
  State<TemplumMusicExampleApp> createState() => _TemplumMusicExampleAppState();
}

class _TemplumMusicExampleAppState extends State<TemplumMusicExampleApp> {
  ThemeMode _themeMode = ThemeMode.light;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Templum Music Lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F46E5),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F46E5),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: _themeMode,
      home: ExampleDashboard(
        onToggleTheme: () {
          setState(() {
            _themeMode = _themeMode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark;
          });
        },
      ),
    );
  }
}

class ExampleDashboard extends StatelessWidget {
  final VoidCallback onToggleTheme;

  const ExampleDashboard({super.key, required this.onToggleTheme});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Templum Music Lab Examples'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
              onPressed: onToggleTheme,
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.music_note), text: 'Sheet Music'),
              Tab(icon: Icon(Icons.linear_scale), text: 'Tablature'),
              Tab(icon: Icon(Icons.grid_on), text: 'Fretboard'),
              Tab(icon: Icon(Icons.album), text: 'Chords'),
            ],
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: TabBarView(
            children: const [
              // 1. Sheet Music (clefs, chords, playback)
              SheetMusicDemo(),

              // 2. Tablature (synced with notation, playback + editing)
              TablatureDemo(),

              // 3. Fretboard (exercise playback + tap to play)
              FretboardDemo(),

              // 4. Chords (tap to strum, progression playback)
              ChordsDemo(),
            ],
          ),
        ),
      ),
    );
  }
}
