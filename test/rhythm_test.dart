import 'package:flutter_test/flutter_test.dart';
import 'package:trastes/core/rhythm.dart';

(List<ClickEvent>, List<BeatEvent>) run(MetronomeSettings s, double seconds) {
  final clicks = <ClickEvent>[], beats = <BeatEvent>[];
  final sch = RhythmScheduler(s)..reset(0);
  // Avanza en pasos pequeños, como hace el temporizador real
  for (var t = 0.0; t < seconds; t += 0.02) {
    sch.advance(t, clicks.add, beats.add);
  }
  return (clicks, beats);
}

void main() {
  test('120 BPM en 4/4: pulsos cada 0,5 s y acento en el 1', () {
    final s = MetronomeSettings()..bpm = 120;
    final (clicks, beats) = run(s, 3.99);
    expect(beats.length, 8);
    for (var i = 0; i < beats.length; i++) {
      expect(beats[i].time, closeTo(i * 0.5, 1e-9));
      expect(beats[i].beat, i % 4);
    }
    expect(clicks.map((c) => c.level).take(4), [3, 1, 1, 1]);
  });

  test('tresillos: 3 golpes por pulso en posiciones exactas', () {
    final s = MetronomeSettings()
      ..bpm = 60
      ..patternId = '3';
    final (clicks, _) = run(s, 1.01);
    expect(clicks.where((c) => c.time < 1).map((c) => c.time), [0, closeTo(1 / 3, 1e-9), closeTo(2 / 3, 1e-9)]);
    expect(clicks[1].level, 0); // subdivisión
  });

  test('swing ajustable', () {
    final s = MetronomeSettings()
      ..bpm = 60
      ..patternId = 'swing'
      ..swing = 0.6;
    final (clicks, _) = run(s, 0.99);
    expect(clicks[1].time, closeTo(0.6, 1e-9));
  });

  test('7/8 se agrupa 2+2+3', () {
    expect(signatureById('7/8').defaultAccents(), [3, 1, 2, 1, 2, 1, 1]);
  });

  test('pulso en silencio no suena pero se muestra', () {
    final s = MetronomeSettings()
      ..bpm = 60
      ..accents = [3, 0];
    final (clicks, beats) = run(s, 1.99);
    expect(beats.length, 2);
    expect(clicks.length, 1);
  });

  test('entrenador sube el tempo cada N compases sin pasar del máximo', () {
    final s = MetronomeSettings()
      ..bpm = 100
      ..setSignature('1/4')
      ..trainerOn = true
      ..trainerStep = 7
      ..trainerBars = 2
      ..trainerMax = 110;
    final changes = <int>[];
    final sch = RhythmScheduler(s)
      ..onBpmChanged = changes.add
      ..reset(0);
    sch.advance(10, (_) {}, (_) {});
    expect(changes, [107, 110]);
  });

  test('compases en silencio: toca 2, calla 1', () {
    final s = MetronomeSettings()
      ..bpm = 60
      ..setSignature('1/4')
      ..gapOn = true
      ..gapPlay = 2
      ..gapMute = 1;
    final (clicks, beats) = run(s, 5.99);
    expect(beats.map((b) => b.muted), [false, false, true, false, false, true]);
    expect(clicks.length, 4);
  });

  test('los ajustes se guardan y se recuperan', () {
    final s = MetronomeSettings()
      ..bpm = 87
      ..setSignature('7/8')
      ..patternId = 'gal'
      ..sound = ClickSound.wood
      ..gapOn = true;
    final r = MetronomeSettings.fromJson(s.toJson());
    expect(r.toJson(), s.toJson());
  });
}
