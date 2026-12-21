// Lógica del metrónomo, independiente del motor de audio (testeable).

class RhythmPattern {
  final String id;
  final String name;

  /// Posición de cada golpe dentro del pulso (0 = inicio, 1 = siguiente pulso).
  /// `null` = swing ajustable.
  final List<double>? at;

  const RhythmPattern(this.id, this.name, this.at);
}

const patterns = <RhythmPattern>[
  RhythmPattern('q', 'Negra', [0]),
  RhythmPattern('8', 'Corcheas', [0, 1 / 2]),
  RhythmPattern('3', 'Tresillos', [0, 1 / 3, 2 / 3]),
  RhythmPattern('16', 'Semicorcheas', [0, 1 / 4, 1 / 2, 3 / 4]),
  RhythmPattern('5', 'Quintillos', [0, 1 / 5, 2 / 5, 3 / 5, 4 / 5]),
  RhythmPattern('6', 'Seisillos', [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6]),
  RhythmPattern('dot', 'Corchea con puntillo + semicorchea', [0, 3 / 4]),
  RhythmPattern('gal', 'Corchea + 2 semicorcheas', [0, 1 / 2, 3 / 4]),
  RhythmPattern('galr', '2 semicorcheas + corchea', [0, 1 / 4, 1 / 2]),
  RhythmPattern('syn', 'Semicorchea-corchea-semicorchea', [0, 1 / 4, 3 / 4]),
  RhythmPattern('shuf', 'Shuffle (tresillo 1ª + 3ª)', [0, 2 / 3]),
  RhythmPattern('swing', 'Swing ajustable', null),
];

class TimeSignature {
  final String id;
  final int beats;

  /// Agrupación para acentos secundarios (p. ej. 7/8 = 2+2+3).
  final List<int>? groups;

  const TimeSignature(this.id, this.beats, [this.groups]);

  /// Niveles: 3 acento fuerte, 2 acento, 1 normal, 0 silencio.
  List<int> defaultAccents() {
    final a = List.filled(beats, 1);
    if (groups != null) {
      var i = 0;
      for (final g in groups!) {
        a[i] = 2;
        i += g;
      }
    }
    a[0] = 3;
    return a;
  }
}

const signatures = <TimeSignature>[
  TimeSignature('1/4', 1),
  TimeSignature('2/4', 2),
  TimeSignature('3/4', 3),
  TimeSignature('4/4', 4),
  TimeSignature('5/4', 5, [3, 2]),
  TimeSignature('6/4', 6, [3, 3]),
  TimeSignature('7/4', 7, [4, 3]),
  TimeSignature('2/2', 2),
  TimeSignature('3/8', 3),
  TimeSignature('5/8', 5, [3, 2]),
  TimeSignature('6/8', 6, [3, 3]),
  TimeSignature('7/8', 7, [2, 2, 3]),
  TimeSignature('9/8', 9, [3, 3, 3]),
  TimeSignature('12/8', 12, [3, 3, 3, 3]),
];

TimeSignature signatureById(String id) => signatures.firstWhere((s) => s.id == id, orElse: () => signatures[3]);

enum ClickSound { click, wood, beep }

const clickSoundNames = {ClickSound.click: 'Click', ClickSound.wood: 'Madera', ClickSound.beep: 'Pitido'};

String tempoName(int bpm) {
  if (bpm < 60) return 'Largo';
  if (bpm < 66) return 'Larghetto';
  if (bpm < 76) return 'Adagio';
  if (bpm < 108) return 'Andante';
  if (bpm < 120) return 'Moderato';
  if (bpm < 168) return 'Allegro';
  if (bpm < 200) return 'Presto';
  return 'Prestissimo';
}

const minBpm = 20, maxBpm = 300;

class MetronomeSettings {
  int bpm = 100;
  String signatureId = '4/4';
  List<int> accents = signatureById('4/4').defaultAccents();
  String patternId = 'q';
  double swing = 0.67;
  ClickSound sound = ClickSound.click;
  double volume = 0.8;
  double subVolume = 0.5;
  bool trainerOn = false;
  int trainerStep = 5, trainerBars = 4, trainerMax = 160;
  bool gapOn = false;
  int gapPlay = 3, gapMute = 1;

  int get beats => accents.length;

  List<double> get pattern => patterns.firstWhere((p) => p.id == patternId).at ?? [0, swing];

  void setSignature(String id) {
    final s = signatureById(id);
    signatureId = s.id;
    accents = s.defaultAccents();
  }

  Map<String, dynamic> toJson() => {
    'bpm': bpm,
    'sig': signatureId,
    'accents': accents,
    'pattern': patternId,
    'swing': swing,
    'sound': sound.name,
    'volume': volume,
    'subVolume': subVolume,
    'trainer': [trainerOn, trainerStep, trainerBars, trainerMax],
    'gap': [gapOn, gapPlay, gapMute],
  };

  static MetronomeSettings fromJson(Map<String, dynamic> j) {
    final s = MetronomeSettings();
    try {
      s.bpm = (j['bpm'] as int).clamp(minBpm, maxBpm);
      s.setSignature(j['sig'] as String);
      final acc = (j['accents'] as List).cast<int>();
      if (acc.length == s.beats) s.accents = acc;
      if (patterns.any((p) => p.id == j['pattern'])) s.patternId = j['pattern'] as String;
      s.swing = (j['swing'] as num).toDouble();
      s.sound = ClickSound.values.byName(j['sound'] as String);
      s.volume = (j['volume'] as num).toDouble();
      s.subVolume = (j['subVolume'] as num).toDouble();
      final t = j['trainer'] as List;
      s
        ..trainerOn = t[0] as bool
        ..trainerStep = t[1] as int
        ..trainerBars = t[2] as int
        ..trainerMax = t[3] as int;
      final g = j['gap'] as List;
      s
        ..gapOn = g[0] as bool
        ..gapPlay = g[1] as int
        ..gapMute = g[2] as int;
    } catch (_) {
      /* ajustes antiguos o dañados: se queda lo que se haya podido leer */
    }
    return s;
  }
}

/// Un golpe a sonar. level: 0 subdivisión, 1 normal, 2 acento, 3 acento fuerte.
class ClickEvent {
  final double time;
  final int level;
  final double gain;
  const ClickEvent(this.time, this.level, this.gain);
}

/// Un pulso, para la parte visual.
class BeatEvent {
  final double time;
  final int beat;
  final bool muted;
  const BeatEvent(this.time, this.beat, this.muted);
}

/// Genera los golpes por adelantado sobre una línea de tiempo en segundos.
class RhythmScheduler {
  final MetronomeSettings s;
  void Function(int bpm)? onBpmChanged;

  double nextBeatTime = 0;
  int _beat = 0, _bar = 0;
  bool _barMuted = false;

  RhythmScheduler(this.s);

  void reset(double startTime) {
    nextBeatTime = startTime;
    _beat = 0;
    _bar = 0;
    _barMuted = false;
  }

  /// Programa todos los pulsos que empiezan antes de [until].
  void advance(double until, void Function(ClickEvent) onClick, void Function(BeatEvent) onBeat) {
    while (nextBeatTime < until) {
      if (_beat >= s.beats) _beat = 0;
      if (_beat == 0) _newBar();
      final t = nextBeatTime;
      final d = 60 / s.bpm;
      final level = s.accents[_beat];
      if (!_barMuted) {
        final pat = s.pattern;
        for (var i = 0; i < pat.length; i++) {
          if (i == 0) {
            if (level > 0) onClick(ClickEvent(t, level, s.volume));
          } else if (s.subVolume > 0) {
            onClick(ClickEvent(t + pat[i] * d, 0, s.volume * s.subVolume));
          }
        }
      }
      onBeat(BeatEvent(t, _beat, _barMuted));
      nextBeatTime += d;
      _beat = (_beat + 1) % s.beats;
    }
  }

  void _newBar() {
    if (s.trainerOn && _bar > 0 && _bar % s.trainerBars == 0 && s.bpm < s.trainerMax) {
      s.bpm = (s.bpm + s.trainerStep).clamp(minBpm, s.trainerMax);
      onBpmChanged?.call(s.bpm);
    }
    final cycle = s.gapPlay + s.gapMute;
    _barMuted = s.gapOn && cycle > 0 && _bar % cycle >= s.gapPlay;
    _bar++;
  }
}
