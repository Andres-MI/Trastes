import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trastes/core/pitch.dart';

double cents(double f) => 1200 * math.log(f / 110) / math.ln2; // respecto a La2

double gauss(math.Random r) => (r.nextDouble() + r.nextDouble() + r.nextDouble() + r.nextDouble() - 2) * 1.732;

/// Error medio (cents) del suavizado frente a la afinación real, en 30 repeticiones.
double meanError(double Function(int) truth, double sd, {int frames = 60, int from = 5, double outlierP = 0}) {
  var sum = 0.0, count = 0;
  for (var seed = 0; seed < 30; seed++) {
    final r = math.Random(seed);
    final s = PitchSmoother();
    for (var i = 0; i < frames; i++) {
      var c = truth(i) + sd * gauss(r);
      if (r.nextDouble() < outlierP) c -= 1200;
      final out = s.add(110 * math.pow(2, c / 1200).toDouble());
      if (i >= from) {
        sum += (cents(out) - truth(i)).abs();
        count++;
      }
    }
  }
  return sum / count;
}

// Límites: valores del suavizado anterior (mediana de 5) medidos en las mismas condiciones;
// el actual debe mejorarlos en todos los casos.
void main() {
  test('nota estable con ruido: promedia', () {
    expect(meanError((_) => 0, 1.5), lessThan(0.69 * 0.6));
    expect(meanError((_) => 0, 4), lessThan(1.83 * 0.6));
  });

  test('clavija girando: sigue sin retraso', () {
    expect(meanError((i) => -60 + 2.0 * i, 0.1), lessThan(0.5)); // antes 4,0
    expect(meanError((i) => -60 + 2.0 * i, 4), lessThan(4.13 * 0.6));
    expect(meanError((i) => -15 + 0.5 * i, 1.5), lessThan(1.11));
  });

  test('clavija que se para: no se pasa de largo', () {
    double stop(int i) => i < 25 ? -50 + 2.0 * i : 0;
    expect(meanError(stop, 0.1, frames: 40, from: 25), lessThan(0.44));
    expect(meanError(stop, 1.5, frames: 40, from: 25), lessThan(1.02));
  });

  test('lecturas sueltas a una octava se ignoran', () {
    expect(meanError((_) => 0, 1.5, outlierP: 0.1), lessThan(122.0 * 0.3));
  });

  test('cambio de nota confirmado en la segunda lectura', () {
    final s = PitchSmoother();
    for (var i = 0; i < 20; i++) {
      s.add(110);
    }
    expect(s.add(146.83), closeTo(110, 0.01)); // una lectura suelta no basta
    expect(s.add(146.83), closeTo(146.83, 0.01)); // la segunda lo confirma
  });
}
