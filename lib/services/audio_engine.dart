import 'package:flutter_soloud/flutter_soloud.dart';

import '../core/music.dart';
import '../core/rhythm.dart';
import '../core/synth.dart';

/// Envoltorio de SoLoud: carga los sonidos sintetizados y da acceso al reloj del motor.
class AudioEngine {
  AudioEngine._();
  static final instance = AudioEngine._();

  final soloud = SoLoud.instance;
  final _clicks = <String, AudioSource>{};
  final _refs = <String, AudioSource>{};
  Future<void>? _init;

  Future<void> ensureInit() => _init ??= _doInit();

  Future<void> _doInit() async {
    await soloud.init(bufferSize: 1024);
    soloud.setMaxActiveVoiceCount(48);
    for (final sound in ClickSound.values) {
      for (var level = 0; level < 4; level++) {
        _clicks['${sound.name}$level'] = await soloud.loadMem('${sound.name}$level.wav', clickWav(sound, level));
      }
    }
  }

  AudioSource click(ClickSound sound, int level) => _clicks['${sound.name}$level']!;

  /// Reloj del motor en segundos: la base de tiempo de [SoLoud.playScheduled].
  double get engineTime => soloud.getEngineTime().inMicroseconds / 1e6;

  Future<void> playReference(int midi, double a4) async {
    await ensureInit();
    final key = '$midi@$a4';
    final src = _refs[key] ??= await soloud.loadMem('ref$key.wav', pluckWav(midiToFreq(midi, a4)));
    soloud.play(src);
  }
}
