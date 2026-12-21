import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'services/audio_engine.dart';
import 'services/metronome_service.dart';
import 'services/prefs.dart';
import 'services/tuner_service.dart';
import 'ui/metronome_page.dart';
import 'ui/theme.dart';
import 'ui/tuner_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await Prefs.load();
  AudioEngine.instance.ensureInit(); // en segundo plano, para que la primera pulsación sea inmediata
  runApp(TrastesApp(prefs: prefs));
}

class TrastesApp extends StatelessWidget {
  final Prefs prefs;
  const TrastesApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Trastes',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: HomePage(prefs: prefs),
  );
}

class HomePage extends StatefulWidget {
  final Prefs prefs;
  const HomePage({super.key, required this.prefs});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final tuner = TunerService();
  late final MetronomeService metro = MetronomeService(
    widget.prefs.metronome,
    () => widget.prefs.saveMetronome(metro.settings),
  );
  int _tab = 0;
  bool _awake = false;

  @override
  void initState() {
    super.initState();
    tuner.addListener(_updateWakelock);
    metro.addListener(_updateWakelock);
  }

  // Pantalla encendida mientras el afinador o el metrónomo están en marcha
  void _updateWakelock() {
    final on = tuner.running || metro.playing;
    if (on != _awake) {
      _awake = on;
      WakelockPlus.toggle(enable: on);
    }
  }

  @override
  void dispose() {
    tuner.dispose();
    metro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: IndexedStack(
        index: _tab,
        children: [
          TunerPage(tuner: tuner, prefs: widget.prefs),
          MetronomePage(metro: metro),
        ],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (i) => setState(() => _tab = i),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.graphic_eq), label: 'Afinador'),
        NavigationDestination(icon: Icon(Icons.timer_outlined), label: 'Metrónomo'),
      ],
    ),
  );
}
