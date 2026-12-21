import 'dart:math' as math;

/// Utilidades musicales y afinaciones.

enum Notation { latin, english }

const _names = {
  Notation.latin: ['Do', 'Do#', 'Re', 'Re#', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'La#', 'Si'],
  Notation.english: ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'],
};

double midiToFreq(num midi, [double a4 = 440]) => a4 * math.pow(2, (midi - 69) / 12);

double freqToMidi(double freq, [double a4 = 440]) => 69 + 12 * math.log(freq / a4) / math.ln2;

String noteName(int midi, Notation n) => _names[n]![midi % 12];

int noteOctave(int midi) => (midi ~/ 12) - 1;

String noteLabel(int midi, Notation n) => '${noteName(midi, n)}${noteOctave(midi)}';

class Tuning {
  final String id;
  final String group;
  final String name;

  /// Notas MIDI de la cuerda más grave a la más aguda.
  final List<int> notes;

  const Tuning(this.id, this.group, this.name, this.notes);
}

const tunings = <Tuning>[
  Tuning('gtr-std', 'Guitarra', 'Estándar (Mi La Re Sol Si Mi)', [40, 45, 50, 55, 59, 64]),
  Tuning('gtr-dropd', 'Guitarra', 'Drop D', [38, 45, 50, 55, 59, 64]),
  Tuning('gtr-eb', 'Guitarra', 'Medio tono abajo (Mi♭)', [39, 44, 49, 54, 58, 63]),
  Tuning('gtr-d', 'Guitarra', 'Un tono abajo (Re)', [38, 43, 48, 53, 57, 62]),
  Tuning('gtr-dropc', 'Guitarra', 'Drop C', [36, 43, 48, 53, 57, 62]),
  Tuning('gtr-openg', 'Guitarra', 'Open G', [38, 43, 50, 55, 59, 62]),
  Tuning('gtr-opend', 'Guitarra', 'Open D', [38, 45, 50, 54, 57, 62]),
  Tuning('gtr-dadgad', 'Guitarra', 'DADGAD', [38, 45, 50, 55, 57, 62]),
  Tuning('gtr-7', 'Guitarra', '7 cuerdas (Si grave)', [35, 40, 45, 50, 55, 59, 64]),
  Tuning('bass-4', 'Bajo', '4 cuerdas (Mi La Re Sol)', [28, 33, 38, 43]),
  Tuning('bass-4-dropd', 'Bajo', '4 cuerdas Drop D', [26, 33, 38, 43]),
  Tuning('bass-4-eb', 'Bajo', '4 cuerdas medio tono abajo', [27, 32, 37, 42]),
  Tuning('bass-5', 'Bajo', '5 cuerdas (Si Mi La Re Sol)', [23, 28, 33, 38, 43]),
  Tuning('bass-6', 'Bajo', '6 cuerdas (Si … Do)', [23, 28, 33, 38, 43, 48]),
  Tuning('uke', 'Otros', 'Ukelele (Sol Do Mi La)', [67, 60, 64, 69]),
];

Tuning tuningById(String id) => tunings.firstWhere((t) => t.id == id, orElse: () => tunings.first);

/// Resultado de comparar una frecuencia con la afinación elegida.
class PitchReading {
  final double freq;
  final int nearestNote; // nota cromática más cercana
  final int cents; // desviación respecto a esa nota (-50..50)
  final int targetString; // nota MIDI de la cuerda objetivo
  final double semitonesToTarget; // negativo = hay que subir

  const PitchReading(this.freq, this.nearestNote, this.cents, this.targetString, this.semitonesToTarget);

  bool get stringInTune => semitonesToTarget.abs() * 100 <= 4;
  bool get noteInTune => cents.abs() <= 4;

  factory PitchReading.from(double freq, Tuning tuning, double a4) {
    final exact = freqToMidi(freq, a4);
    final nearest = exact.round();
    var target = tuning.notes.first;
    for (final m in tuning.notes) {
      if ((exact - m).abs() < (exact - target).abs()) target = m;
    }
    return PitchReading(freq, nearest, ((exact - nearest) * 100).round(), target, exact - target);
  }

  String hint(Notation n) {
    final d = semitonesToTarget;
    final t = noteLabel(targetString, n);
    if (stringInTune) return '✔ $t afinada';
    if (d.abs() < 0.5) return d < 0 ? 'Sube un poco hacia $t ↑' : 'Baja un poco hacia $t ↓';
    final st = d.abs().round();
    return '${d < 0 ? 'Sube ↑' : 'Baja ↓'} ~$st semitono${st > 1 ? 's' : ''} hasta $t';
  }
}
