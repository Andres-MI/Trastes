import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trastes/services/prefs.dart';
import 'package:trastes/services/tuner_service.dart';
import 'package:trastes/ui/theme.dart';
import 'package:trastes/ui/tuner_page.dart';

import 'tuner_pipeline_test.dart' show pcm;

/// Afinador con una nota ya escuchada (por el flujo real de bytes del micrófono).
Future<Widget> tunerHearing(double freq) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await Prefs.load();
  final tuner = TunerService();
  final bytes = pcm(freq, 0.6, amp: 0.2, noise: 0.002);
  for (var i = 0; i + 4410 <= bytes.length; i += 4410) {
    tuner.feed(Uint8List.sublistView(bytes, i, i + 4410));
    tuner.analyze();
  }
  return MaterialApp(
    theme: buildTheme(),
    home: Scaffold(
      body: TunerPage(tuner: tuner, prefs: prefs),
    ),
  );
}

void main() {
  testWidgets('muestra la nota anterior y la siguiente junto a la aguja', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await tunerHearing(82.41 * math.pow(2, -30 / 1200))); // Mi2 a -30 cents
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Mi'), findsWidgets);
    expect(find.text('Re#2'), findsOneWidget);
    expect(find.text('Fa2'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_left), findsOneWidget);
    expect(find.byIcon(Icons.arrow_right), findsOneWidget);
    expect(find.text('más grave'), findsOneWidget);
    expect(find.text('más aguda'), findsOneWidget);
  });
}
