import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../core/rhythm.dart';
import 'audio_engine.dart';

/// Programa los golpes con antelación sobre el reloj del motor de audio,
/// así el tempo no depende de la precisión de los timers de Dart.
class MetronomeService extends ChangeNotifier {
  static const _lookahead = 0.2; // segundos programados por delante

  final MetronomeSettings settings;
  final void Function() onSettingsChanged;
  late final RhythmScheduler _scheduler = RhythmScheduler(settings)
    ..onBpmChanged = (_) {
      onSettingsChanged();
      notifyListeners();
    };

  final _engine = AudioEngine.instance;
  final _pending = <(double, SoundHandle)>[];
  final _beats = Queue<BeatEvent>();
  Timer? _scheduleTimer, _visualTimer;

  bool playing = false;
  int? currentBeat;
  bool currentMuted = false;

  // Interpolación del reloj del motor (avanza a saltos, uno por bloque de audio)
  double _lastRaw = -1;
  final _sinceRaw = Stopwatch();

  MetronomeService(this.settings, this.onSettingsChanged);

  Future<void> start() async {
    if (playing) return;
    await _engine.ensureInit();
    // Sin esto SoLoud apaga la salida ~500 ms después del último sonido: en un pulso
    // o compás silenciado el reloj del motor se detenía y el metrónomo se quedaba parado.
    _engine.soloud.setAudioDeviceIdleTimeout(null);
    try {
      await _engine.soloud.startAudioDevice();
    } catch (_) {
      /* ya estaba en marcha */
    }
    _scheduler.reset(_engine.engineTime + 0.1);
    playing = true;
    _schedule();
    _scheduleTimer = Timer.periodic(const Duration(milliseconds: 20), (_) => _schedule());
    _visualTimer = Timer.periodic(const Duration(milliseconds: 16), (_) => _updateVisual());
    notifyListeners();
  }

  Future<void> stop() async {
    if (!playing) return;
    playing = false;
    _scheduleTimer?.cancel();
    _visualTimer?.cancel();
    _engine.soloud.setAudioDeviceIdleTimeout(const Duration(milliseconds: 500)); // ahorro de batería
    final now = _engine.engineTime;
    for (final (t, h) in _pending) {
      if (t > now - 0.1) await _engine.soloud.stop(h);
    }
    _pending.clear();
    _beats.clear();
    currentBeat = null;
    notifyListeners();
  }

  void _schedule() {
    if (!playing) return;
    final now = _engine.engineTime;
    // Vigilante: si el reloj lleva parado más de medio segundo (p. ej. tras una llamada), rearrancar
    if (_sinceRaw.elapsedMilliseconds > 500) {
      _sinceRaw.reset();
      _engine.soloud.startAudioDevice().catchError((_) {});
    }
    _scheduler.advance(now + _lookahead, (e) {
      final h = _engine.soloud.playScheduled(
        _engine.click(settings.sound, e.level),
        Duration(microseconds: (e.time * 1e6).round()),
        volume: e.gain,
      );
      _pending.add((e.time, h));
    }, _beats.add);
    _pending.removeWhere((p) => p.$1 < now - 0.5);
  }

  void _updateVisual() {
    final raw = _engine.engineTime;
    if (raw != _lastRaw) {
      _lastRaw = raw;
      _sinceRaw
        ..reset()
        ..start();
    }
    final now = raw + _sinceRaw.elapsedMicroseconds / 1e6;
    BeatEvent? cur;
    while (_beats.isNotEmpty && _beats.first.time <= now) {
      cur = _beats.removeFirst();
    }
    if (cur != null) {
      currentBeat = cur.beat;
      currentMuted = cur.muted;
      notifyListeners();
    }
  }

  /// Llamar tras cambiar ajustes que afectan a la pantalla.
  void changed() {
    onSettingsChanged();
    notifyListeners();
  }

  @override
  void dispose() {
    playing = false;
    _scheduleTimer?.cancel();
    _visualTimer?.cancel();
    super.dispose();
  }
}
