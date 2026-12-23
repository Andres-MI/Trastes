// Banco de pruebas de estrategias de detección: dart run tool/yin_bench.dart
// ignore_for_file: avoid_print

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:trastes/core/pitch.dart' show Biquad;

Float64List cmnd(Float64List buf, int tauMax) {
  final w = buf.length >> 1;
  final d = Float64List(tauMax + 2);
  for (var tau = 1; tau <= tauMax + 1; tau++) {
    var s = 0.0;
    for (var j = 0; j < w; j++) {
      final x = buf[j] - buf[j + tau];
      s += x * x;
    }
    d[tau] = s;
  }
  d[0] = 1;
  var run = 0.0;
  for (var tau = 1; tau <= tauMax + 1; tau++) {
    run += d[tau];
    d[tau] = run == 0 ? 1 : d[tau] * tau / run;
  }
  return d;
}

int? firstBelow(Float64List d, int tauMin, int tauMax, double thr) {
  for (var tau = tauMin; tau <= tauMax; tau++) {
    if (d[tau] < thr) {
      while (tau + 1 <= tauMax && d[tau + 1] < d[tau]) {
        tau++;
      }
      return tau;
    }
  }
  return null;
}

// Respaldo: mínimo global; luego el primer mínimo local que esté casi tan bajo (evita octava abajo)
int? robust(Float64List d, int tauMin, int tauMax, double maxD) {
  final t = firstBelow(d, tauMin, tauMax, 0.12);
  if (t != null) return t;
  var g = tauMin;
  for (var tau = tauMin; tau <= tauMax; tau++) {
    if (d[tau] < d[g]) g = tau;
  }
  if (d[g] >= maxD) return null;
  for (var tau = tauMin + 1; tau < g; tau++) {
    if (d[tau] < d[tau - 1] && d[tau] <= d[tau + 1] && d[tau] < d[g] * 1.1 + 0.02) return tau;
  }
  return g;
}

double interp(Float64List d, int t) {
  final a = d[t - 1], b = d[t], c = d[t + 1];
  final den = a + c - 2 * b;
  return den == 0 ? t.toDouble() : t + (a - c) / (2 * den);
}

void main() {
  const sr = 44100;
  final rnd = math.Random(7);
  final freqs = [30.87, 41.2, 55.0, 73.4, 82.41, 110.0, 146.83, 196.0, 246.9, 329.63, 440.0];
  for (final noise in [0.5, 1.0, 2.0, 4.0, 8.0]) {
    final res = <String, List<int>>{};
    for (final f in freqs) {
      for (var k = 0; k < 8; k++) {
        final ph = rnd.nextDouble() * 6;
        // 8192 muestras a 44,1 kHz, filtradas a 1500 Hz como en la app
        final lp = Biquad.lowpass(1500, sr);
        final raw = Float64List.fromList(
          List.generate(8192, (i) {
            final t = i / sr;
            return lp.process(
              0.4 * math.sin(2 * math.pi * f * t + ph) +
                  0.7 * math.sin(2 * math.pi * 2 * f * t + 1) +
                  0.4 * math.sin(2 * math.pi * 3 * f * t + 2) +
                  noise * (rnd.nextDouble() * 2 - 1),
            );
          }),
        );
        void eval(String name, Float64List buf, int rate, bool useRobust, [double maxD = 0.35]) {
          final tauMin = math.max(2, rate ~/ 1400), tauMax = math.min(buf.length ~/ 2 - 1, rate ~/ 25);
          final d = cmnd(buf, tauMax);
          final t = useRobust ? robust(d, tauMin, tauMax, maxD) : firstBelow(d, tauMin, tauMax, 0.12);
          final r = res.putIfAbsent(name, () => [0, 0, 0]);
          if (t == null) {
            r[1]++;
            return;
          }
          final c = (1200 * math.log(rate / interp(d, t) / f) / math.ln2).abs();
          if (c < 10) {
            r[0]++;
          } else {
            r[2]++;
            if (name.startsWith('C') && noise == 2.0) {
              print('  err f=$f -> ${(rate / interp(d, t)).toStringAsFixed(1)}');
            }
          }
        }

        final last4096 = Float64List.sublistView(raw, 4096);
        final dec = Float64List.fromList(List.generate(4096, (i) => raw[i * 2])); // 22050 Hz, 186 ms
        eval('A actual (44k, 93ms)        ', last4096, sr, false);
        eval('B 22k 186ms, umbral fijo    ', dec, sr ~/ 2, false);
        eval('C 22k 186ms + respaldo 0.35 ', dec, sr ~/ 2, true);
        eval('D 22k 186ms + respaldo 0.45 ', dec, sr ~/ 2, true, 0.45);
      }
    }
    print('--- ruido $noise (aciertos / nulos / errores sobre ${freqs.length * 8})');
    res.forEach((k, v) => print('$k ${v[0]} / ${v[1]} / ${v[2]}'));
  }
  // Falsos positivos con ruido puro filtrado
  for (final maxD in [0.35, 0.45]) {
    var fp = 0;
    for (var k = 0; k < 100; k++) {
      final lp = Biquad.lowpass(1500, sr);
      final raw = List.generate(8192, (_) => lp.process(rnd.nextDouble() * 2 - 1));
      final dec = Float64List.fromList(List.generate(4096, (i) => raw[i * 2]));
      if (robust(cmnd(dec, 882), 15, 882, maxD) != null) fp++;
    }
    print('ruido puro, respaldo $maxD: lectura falsa en $fp/100');
  }
}
