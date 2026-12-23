import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../core/pitch.dart';

/// Lee el micrófono y publica la frecuencia detectada.
class TunerService extends ChangeNotifier {
  static const _micRate = 44100;
  // Se analiza a la mitad de frecuencia (tras el paso bajo no se pierde nada) para que
  // la misma ventana de 4096 muestras cubra 186 ms: más señal frente al ruido, mismo coste.
  static const _sr = _micRate ~/ 2;
  static const _window = 4096;
  static const _rmsGate = 0.0015; // bajo a propósito: YIN ya descarta el ruido sin nota

  AudioRecorder? _rec; // se crea al activar el micrófono
  final _ring = Float64List(_window);
  final _frame = Float64List(_window);
  final _smoother = PitchSmoother();
  // Paso bajo: atenúa armónicos agudos que confunden la detección
  Biquad _lp = Biquad.lowpass(1500, _micRate);
  bool _skip = false; // diezmado 2:1
  int _write = 0;
  int? _oddByte;

  StreamSubscription<Uint8List>? _sub;
  Timer? _timer;

  bool running = false;

  /// Última frecuencia detectada (se mantiene un momento tras dejar de sonar).
  double? freq;
  DateTime _lastPitch = DateTime(0);
  bool _dimmed = false;

  bool get idle => DateTime.now().difference(_lastPitch).inMilliseconds > 1200;

  Future<void> start() async {
    if (running) return;
    final rec = _rec ??= AudioRecorder();
    if (!await rec.hasPermission()) throw Exception('Permiso de micrófono denegado');
    final stream = await rec.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _micRate,
        numChannels: 1,
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
        androidConfig: AndroidRecordConfig(audioSource: AndroidAudioSource.mic),
      ),
    );
    _lp = Biquad.lowpass(1500, _micRate);
    _ring.fillRange(0, _window, 0);
    _oddByte = null;
    _sub = stream.listen(_onData);
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _analyze());
    running = true;
    notifyListeners();
  }

  Future<void> stop() async {
    _timer?.cancel();
    await _sub?.cancel();
    await _rec?.stop();
    _smoother.clear();
    running = false;
    freq = null;
    notifyListeners();
  }

  // PCM 16 bits little-endian → ring buffer de floats filtrados
  @visibleForTesting
  void feed(Uint8List bytes) => _onData(bytes);

  void _onData(Uint8List bytes) {
    var i = 0;
    if (_oddByte != null && bytes.isNotEmpty) {
      _push(_oddByte! | (bytes[0] << 8));
      _oddByte = null;
      i = 1;
    }
    for (; i + 1 < bytes.length; i += 2) {
      _push(bytes[i] | (bytes[i + 1] << 8));
    }
    if (i < bytes.length) _oddByte = bytes[i];
  }

  void _push(int u16) {
    final v = (u16 >= 0x8000 ? u16 - 0x10000 : u16) / 32768.0;
    final y = _lp.process(v);
    _skip = !_skip;
    if (_skip) return; // nos quedamos con una de cada dos muestras
    _ring[_write] = y;
    _write = (_write + 1) % _window;
  }

  @visibleForTesting
  void analyze() => _analyze();

  void _analyze() {
    // Copia ordenada de más antigua a más reciente
    for (var i = 0; i < _window; i++) {
      _frame[i] = _ring[(_write + i) % _window];
    }
    double? f;
    if (rms(_frame) >= _rmsGate) f = yin(_frame, _sr);
    if (f != null) {
      if (idle) _smoother.clear(); // nueva pulsación tras un silencio: empezar de cero
      freq = _smoother.add(f);
      _lastPitch = DateTime.now();
      _dimmed = false;
      notifyListeners();
    } else if (!_dimmed && freq != null && idle) {
      _dimmed = true;
      notifyListeners(); // una vez, para atenuar la pantalla
    }
  }

  @override
  void dispose() {
    // Limpieza síncrona: stop() avisaría a los listeners ya destruidos
    _timer?.cancel();
    _sub?.cancel();
    _rec?.dispose();
    super.dispose();
  }
}
