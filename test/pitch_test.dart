import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:trastes/core/music.dart';
import 'package:trastes/core/pitch.dart';

/// Nota con fundamental débil y armónicos fuertes (como un bajo real) + ruido.
Float64List tone(double f, int sr, {double noise = 0.02, double gain = 1}) {
  final rnd = math.Random(1);
  return Float64List.fromList(
    List.generate(4096, (i) {
      final t = i / sr;
      return 0.4 * math.sin(2 * math.pi * f * t) +
          0.7 * math.sin(2 * math.pi * 2 * f * t + 1) +
          0.4 * math.sin(2 * math.pi * 3 * f * t + 2) +
          0.02 * (rnd.nextDouble() - .5);
    }),
  );
}

double cents(double a, double b) => 1200 * math.log(a / b) / math.ln2;

void main() {
  group('YIN', () {
    for (final sr in [22050, 44100, 48000]) {
      for (final f in [30.87, 41.2, 82.41, 110.0, 329.63, 1318.5]) {
        test('$f Hz a $sr Hz', () {
          final r = yin(tone(f, sr), sr);
          expect(r, isNotNull);
          expect(cents(r!, f).abs(), lessThan(1.0));
        });
      }
    }
    // Micrófono de móvil a cierta distancia: mucho ruido respecto a la nota
    for (final f in [41.2, 55.0, 82.41, 98.0, 146.83, 329.63]) {
      test('$f Hz con ruido fuerte', () {
        final r = yin(tone(f, 44100, noise: 0.5), 44100);
        expect(r, isNotNull);
        expect(cents(r!, f).abs(), lessThan(5));
      });
    }
    test('ruido sin nota no da lectura', () {
      final rnd = math.Random(3);
      expect(yin(Float64List.fromList(List.generate(4096, (_) => rnd.nextDouble() * 2 - 1)), 44100), isNull);
    });
    test('silencio no da lectura', () {
      expect(yin(Float64List(4096), 44100), isNull);
    });
  });

  test('suavizado con mediana descarta picos y se reinicia al cambiar de nota', () {
    final s = PitchSmoother();
    for (final f in [110.0, 110.2, 109.9, 110.1]) {
      s.add(f);
    }
    expect(s.add(111.0), closeTo(110.1, 0.01)); // pico aislado filtrado
    expect(s.add(165.0), 165.0); // cambio de nota: empieza de cero
  });

  group('lectura de afinación', () {
    final bass5 = tuningById('bass-5');
    test('Si grave afinado', () {
      final r = PitchReading.from(midiToFreq(23), bass5, 440);
      expect(noteLabel(r.nearestNote, Notation.latin), 'Si0');
      expect(r.stringInTune, isTrue);
    });
    test('cuerda baja indica subir', () {
      final r = PitchReading.from(midiToFreq(26), tuningById('gtr-std'), 440); // Re2 en guitarra estándar
      expect(r.targetString, 28 + 12); // Mi2
      expect(r.hint(Notation.latin), contains('Sube'));
      expect(r.hint(Notation.latin), contains('Mi2'));
    });
    test('La4 a 432 Hz', () {
      final r = PitchReading.from(432, tuningById('gtr-std'), 432);
      expect(r.nearestNote, 69);
      expect(r.cents, 0);
    });
  });
}
