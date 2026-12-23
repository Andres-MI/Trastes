import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:trastes/services/tuner_service.dart';

/// PCM 16 bits como lo entrega el micrófono a 44,1 kHz.
Uint8List pcm(double f, double seconds, {required double amp, required double noise, int seed = 1}) {
  final rnd = math.Random(seed);
  final n = (seconds * 44100).round();
  final b = ByteData(n * 2);
  for (var i = 0; i < n; i++) {
    final t = i / 44100;
    final x =
        amp *
            (0.4 * math.sin(2 * math.pi * f * t) +
                0.7 * math.sin(2 * math.pi * 2 * f * t + 1) +
                0.4 * math.sin(2 * math.pi * 3 * f * t + 2)) +
        noise * (rnd.nextDouble() * 2 - 1);
    b.setInt16(i * 2, (x.clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

double cents(double a, double b) => 1200 * math.log(a / b) / math.ln2;

/// Alimenta el servicio en trozos como hace el micrófono y analiza cada 50 ms.
double? listen(TunerService s, Uint8List bytes) {
  const chunk = 4410; // 50 ms de bytes (2205 muestras)
  for (var i = 0; i + chunk <= bytes.length; i += chunk) {
    s.feed(Uint8List.sublistView(bytes, i, i + chunk));
    s.analyze();
  }
  return s.freq;
}

void main() {
  // Nota floja (≈ -40 dBFS) con ruido de fondo del mismo orden: el caso que fallaba en el móvil
  for (final (name, f) in [
    ('Mi1 bajo', 41.2),
    ('La1 bajo', 55.0),
    ('Mi2 guitarra', 82.41),
    ('Re3', 146.83),
    ('Mi4', 329.63),
  ]) {
    test('$name floja y con ruido', () {
      final s = TunerService();
      final r = listen(s, pcm(f, 1.0, amp: 0.01, noise: 0.01));
      expect(r, isNotNull);
      expect(cents(r!, f).abs(), lessThan(5));
    });
  }

  test('nota medio tono baja: se detecta igual (la pantalla dirá cuánto subir)', () {
    final f = 82.41 * math.pow(2, -0.5 / 12); // Mi2 a -50 cents
    final r = listen(TunerService(), pcm(f, 1.0, amp: 0.02, noise: 0.01));
    expect(cents(r!, f).abs(), lessThan(5));
  });

  test('ruido de fondo sin nota no da lectura', () {
    expect(listen(TunerService(), pcm(100, 1.0, amp: 0, noise: 0.02)), isNull);
  });

  test('silencio absoluto no da lectura', () {
    expect(listen(TunerService(), pcm(100, 1.0, amp: 0, noise: 0)), isNull);
  });
}
