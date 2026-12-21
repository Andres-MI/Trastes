import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trastes/main.dart';
import 'package:trastes/services/prefs.dart';

void main() {
  testWidgets('las dos pantallas se pintan sin desbordarse en un móvil pequeño', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();

    await tester.pumpWidget(TrastesApp(prefs: prefs));
    expect(find.text('Mi'), findsWidgets); // cuerdas de guitarra estándar
    await tester.scrollUntilVisible(find.text('Activar micrófono'), 200);
    expect(find.text('Activar micrófono'), findsOneWidget);

    await tester.tap(find.text('Metrónomo'));
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(find.text('101'), findsOneWidget);
    // Ajuste guardado
    expect((await Prefs.load()).metronome.bpm, 101);

    // Paneles desplegados
    await tester.scrollUntilVisible(find.text('Compases en silencio'), 200);
    await tester.tap(find.text('Entrenador de velocidad'));
    await tester.pumpAndSettle();
    expect(find.text('Hasta'), findsOneWidget);
  });
}
