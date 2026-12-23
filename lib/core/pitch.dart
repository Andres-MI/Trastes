import 'dart:math' as math;
import 'dart:typed_data';

/// Detección de tono con YIN (de Cheveigné & Kawahara, 2002).
/// Rango: del Si0 del bajo de 5 cuerdas (30,9 Hz) al traste 24 de la guitarra (≈1319 Hz).
const double minFreq = 25;
const double maxFreq = 1400;
const double yinThreshold = 0.12;

/// Señales ruidosas (móvil lejos del instrumento) no bajan del umbral: se acepta el mínimo
/// global si es menor que esto. Con ruido puro no da lecturas falsas (ver tool/yin_bench.dart).
const double yinFallbackMax = 0.4;

/// Devuelve la frecuencia fundamental o `null` si no hay tono claro.
/// [buf] debe contener al menos 2 × (sr / minFreq) muestras (p. ej. 4096 a 22050 Hz).
double? yin(Float64List buf, int sr) {
  final w = buf.length >> 1;
  final tauMin = math.max(2, sr ~/ maxFreq);
  final tauMax = math.min(w - 1, sr ~/ minFreq);
  final d = Float64List(tauMax + 2);

  // Función diferencia
  for (var tau = 1; tau <= tauMax + 1; tau++) {
    var s = 0.0;
    for (var j = 0; j < w; j++) {
      final x = buf[j] - buf[j + tau];
      s += x * x;
    }
    d[tau] = s;
  }
  // Diferencia normalizada acumulada
  d[0] = 1;
  var run = 0.0;
  for (var tau = 1; tau <= tauMax + 1; tau++) {
    run += d[tau];
    d[tau] = run == 0 ? 1 : d[tau] * tau / run;
  }
  // Primer mínimo bajo el umbral (evita errores de octava)
  var t = -1;
  for (var tau = tauMin; tau <= tauMax; tau++) {
    if (d[tau] < yinThreshold) {
      while (tau + 1 <= tauMax && d[tau + 1] < d[tau]) {
        tau++;
      }
      t = tau;
      break;
    }
  }
  if (t < 0) {
    // Respaldo: mínimo global, pero preferimos un mínimo local anterior casi igual de bajo
    // (si no, con ruido tiende a elegir el doble del periodo: una octava por debajo)
    var g = tauMin;
    for (var tau = tauMin; tau <= tauMax; tau++) {
      if (d[tau] < d[g]) g = tau;
    }
    if (d[g] >= yinFallbackMax) return null;
    t = g;
    for (var tau = tauMin + 1; tau < g; tau++) {
      if (d[tau] < d[tau - 1] && d[tau] <= d[tau + 1] && d[tau] < d[g] * 1.1 + 0.02) {
        t = tau;
        break;
      }
    }
  }
  if (t < 1) return null;
  // Interpolación parabólica para precisión sub-muestra
  final a = d[t - 1], b = d[t], c = d[t + 1];
  final den = a + c - 2 * b;
  final tf = den == 0 ? t.toDouble() : t + (a - c) / (2 * den);
  return sr / tf;
}

double rms(Float64List buf) {
  var s = 0.0;
  for (final x in buf) {
    s += x * x;
  }
  return math.sqrt(s / buf.length);
}

/// Suavizado adaptativo de lecturas (en cents, escala logarítmica).
/// - Promedia la ventana más larga (hasta [maxWindow] lecturas ≈ 1 s) que no muestre tendencia:
///   con la nota estable promedia mucho; al girar la clavija la ventana se acorta sola.
/// - Dentro de la ventana descarta lecturas atípicas.
/// - Un salto de más de un semitono solo se acepta si lo confirman 2 lecturas seguidas
///   (una lectura suelta a una octava por culpa del ruido se ignora).
class PitchSmoother {
  final int maxWindow;

  /// Lecturas usadas para seguir una tendencia (≈0,6 s).
  static const trendFit = 12;

  /// Sensibilidad para detectar tendencia (en desviaciones típicas del ruido).
  static const trendK = 1.5;
  final _win = <double>[]; // cents absolutos, de más antigua a más reciente
  final _pending = <double>[]; // posible cambio de nota sin confirmar

  PitchSmoother([this.maxWindow = 20]);

  static double _cents(double f) => 1200 * math.log(f) / math.ln2;
  static double _freq(double c) => math.pow(2, c / 1200).toDouble();

  double add(double freq) {
    final c = _cents(freq);
    final est = _estimate();
    if (est != null && (c - est).abs() > 100) {
      _pending.add(c);
      if (_pending.length > 2) _pending.removeAt(0);
      if (_pending.length == 2 && (_pending[0] - _pending[1]).abs() < 50) {
        _win
          ..clear()
          ..addAll(_pending);
        _pending.clear();
      }
    } else {
      _pending.clear();
      _win.add(c);
      if (_win.length > maxWindow) _win.removeAt(0);
    }
    return value!;
  }

  static double _median(List<double> v) {
    final s = [...v]..sort();
    final n = s.length;
    return n.isOdd ? s[n >> 1] : (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
  }

  static double _mad(List<double> v) {
    final m = _median(v);
    return 1.4826 * _median([for (final x in v) (x - m).abs()]);
  }

  static double _mean(List<double> v) => v.reduce((a, b) => a + b) / v.length;

  double? _estimate() {
    final n = _win.length;
    if (n == 0) return null;
    if (n < 4) return _median(_win);
    // Ruido de las lecturas a partir de diferencias sucesivas (no le afecta una tendencia lineal)
    final diffs = [for (var i = 1; i < n; i++) _win[i] - _win[i - 1]];
    final sigma = _mad(diffs) / math.sqrt2;
    // Ventana más larga sin tendencia: la media de su 1ª mitad y la de su 2ª mitad coinciden
    var len = 3;
    for (var k = n; k > 3; k--) {
      final w = _win.sublist(n - k);
      final half = k ~/ 2;
      final drift = (_mean(w.sublist(k - half)) - _mean(w.sublist(0, half))).abs();
      if (drift <= trendK * sigma * math.sqrt(4 / k) + 0.3) {
        len = k;
        break;
      }
    }
    final lim = math.max(1.0, 3 * sigma);
    if (len == n || len >= trendFit) {
      // Sin tendencia: media sin atípicos
      final w = _win.sublist(n - len);
      final m = _median(w);
      final kept = [
        for (final x in w)
          if ((x - m).abs() <= lim) x,
      ];
      return kept.isEmpty ? m : _mean(kept);
    }
    // Con tendencia (clavija girando): recta por mínimos cuadrados sobre las últimas lecturas,
    // evaluada en la más reciente. Sigue el movimiento sin el retraso de una media.
    final w = _win.sublist(n - math.min(n, trendFit));
    final k = w.length;
    final xm = (k - 1) / 2, ym = _mean(w);
    var sxy = 0.0, sxx = 0.0;
    for (var i = 0; i < k; i++) {
      sxy += (i - xm) * (w[i] - ym);
      sxx += (i - xm) * (i - xm);
    }
    final fit = ym + sxy / sxx * (k - 1 - xm);
    // Sin pasarse del rango de las últimas lecturas (evita que se pase de largo al parar la clavija)
    final recent = _win.sublist(n - 3);
    return fit.clamp(recent.reduce(math.min), recent.reduce(math.max));
  }

  double? get value {
    final e = _estimate();
    return e == null ? null : _freq(e);
  }

  void clear() {
    _win.clear();
    _pending.clear();
  }
}

/// Filtro biquad (fórmulas del "Audio EQ Cookbook" de R. Bristow-Johnson).
class Biquad {
  late double _b0, _b1, _b2, _a1, _a2;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  Biquad.lowpass(double freq, int sr, [double q = 0.707]) {
    final w = 2 * math.pi * freq / sr, cw = math.cos(w), alpha = math.sin(w) / (2 * q);
    _set((1 - cw) / 2, 1 - cw, (1 - cw) / 2, 1 + alpha, -2 * cw, 1 - alpha);
  }

  Biquad.bandpass(double freq, int sr, double q) {
    final w = 2 * math.pi * freq / sr, cw = math.cos(w), alpha = math.sin(w) / (2 * q);
    _set(alpha, 0, -alpha, 1 + alpha, -2 * cw, 1 - alpha);
  }

  void _set(double b0, double b1, double b2, double a0, double a1, double a2) {
    _b0 = b0 / a0;
    _b1 = b1 / a0;
    _b2 = b2 / a0;
    _a1 = a1 / a0;
    _a2 = a2 / a0;
  }

  double process(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}
