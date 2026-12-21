import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch.dart';
import 'rhythm.dart';

/// Sonidos sintetizados en memoria como WAV (no hacen falta ficheros de audio).
const int synthRate = 44100;

Uint8List _wav(Float64List s) {
  final data = ByteData(44 + s.length * 2);
  void str(int o, String v) {
    for (var i = 0; i < v.length; i++) {
      data.setUint8(o + i, v.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + s.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, synthRate, Endian.little)
    ..setUint32(28, synthRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, s.length * 2, Endian.little);
  for (var i = 0; i < s.length; i++) {
    data.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// Golpe de metrónomo. level 0..3 (más agudo cuanto más acento).
Uint8List clickWav(ClickSound sound, int level) {
  const freqs = [700.0, 1000.0, 1400.0, 1900.0];
  final f = freqs[level];
  final dur = switch (sound) {
    ClickSound.beep => 0.08,
    ClickSound.wood => 0.06,
    ClickSound.click => 0.03,
  };
  final n = (dur * synthRate).round();
  final s = Float64List(n);
  final rnd = math.Random(level);
  final bp = Biquad.bandpass(f * 1.2, synthRate, 12);
  for (var i = 0; i < n; i++) {
    final t = i / synthRate;
    final attack = math.min(1.0, t / 0.002);
    final env = attack * math.exp(-t * 7 / dur); // ≈ -60 dB al final
    final double x;
    switch (sound) {
      case ClickSound.wood:
        x = bp.process(rnd.nextDouble() * 2 - 1) * 4; // ruido filtrado
      case ClickSound.beep:
        x = math.sin(2 * math.pi * f * t);
      case ClickSound.click: // triangular
        final p = (f * t) % 1;
        x = 4 * (p < 0.5 ? p : 1 - p) - 1;
    }
    s[i] = x * env * 0.9;
  }
  return _wav(s);
}

/// Tono de referencia tipo cuerda pulsada: armónicos que se apagan antes cuanto más agudos.
/// Los armónicos hacen que las notas graves del bajo se oigan en el altavoz del móvil.
Uint8List pluckWav(double freq, {double seconds = 2.2}) {
  final n = (seconds * synthRate).round();
  final s = Float64List(n);
  final harmonics = math.max(1, math.min(30, (8000 / freq).floor()));
  var peak = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / synthRate;
    var x = 0.0;
    for (var k = 1; k <= harmonics; k++) {
      x += math.sin(2 * math.pi * freq * k * t) / k * math.exp(-t * (0.8 + 0.6 * k));
    }
    x *= math.min(1.0, t / 0.005);
    s[i] = x;
    peak = math.max(peak, x.abs());
  }
  for (var i = 0; i < n; i++) {
    s[i] = s[i] / peak * 0.6;
  }
  return _wav(s);
}
